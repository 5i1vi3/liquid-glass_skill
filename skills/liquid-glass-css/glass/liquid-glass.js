/* Liquid Glass for the web: clear, glossy, refracting. No dependencies, no build step.
   Chromium bends the live page (backdrop-filter: url). WebKit accepts that rule and draws nothing, so there the glass
   bends a private copy of what is behind it (filter: url). Both read the same displacement map. See references/webkit.md. */
(() => {
'use strict';
const D = document, root = D.documentElement;
const media = q => matchMedia(q);
const calmQ = media('(prefers-reduced-motion: reduce)'), solidQ = media('(prefers-reduced-transparency: reduce)'), contrastQ = media('(prefers-contrast: more)');
// WebKit does not report reduced transparency. A native host can set the same answers as attributes on <html>.
const calm = () => calmQ.matches || root.dataset.lgMotion === 'reduced';
const solid = () => solidQ.matches || root.dataset.lgTransparency === 'reduced' || media('(forced-colors: active)').matches;
const strong = () => contrastQ.matches || root.dataset.lgContrast === 'more';
const clamp = (v, a, b) => Math.min(Math.max(v, a), b), mix = (a, b, t) => a + (b - a) * t;
const make = (tag, cls, parent) => { const e = D.createElement(tag); if (cls) e.className = cls; parent?.append(e); return e; };
let serial = 0;

const LG = {
  /** 'live' (Chromium), 'copy' (everything else). Set before the first control to force one. */
  engine: /\bChrom(e|ium)\//.test(navigator.userAgent) ? 'live' : 'copy',
  /** Unit vector from the glass towards the light. One for the whole page. */
  light: [-0.6, -0.8],
};

/* ---------- optics: a port of Crystal.metal ---------- */
const IOR = 1.5, SHADE = 26;                       // SHADE: room around the glass for its shadow
// How far light lands from where it entered: Snell's law through a rounded shoulder.
const travel = t => { const u = 1 - t, i = Math.atan(u / Math.sqrt(Math.max(1 - u * u, 1e-4))); return Math.tan(i - Math.asin(Math.sin(i) / IOR)); };
const smooth = (a, b, x) => { const t = clamp((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t); };
const reachOf = (o, w, h) => Math.max(1, Math.min(o.bevel, Math.min(w, h) * .48));

// Calls back for every device pixel with its distance to the edge (negative inside) and the outward normal.
function field(w, h, r, pad, scale, each) {
  const W = Math.round((w + pad * 2) * scale), H = Math.round((h + pad * 2) * scale), hw = w / 2, hh = h / 2;
  r = Math.min(r, hw, hh);
  for (let j = 0, at = 0; j < H; j++) {
    const y = (j + .5) / scale - pad - hh, qy = Math.abs(y) - hh + r, sy = y < 0 ? -1 : 1;
    for (let i = 0; i < W; i++, at += 4) {
      const x = (i + .5) / scale - pad - hw, qx = Math.abs(x) - hw + r, sx = x < 0 ? -1 : 1;
      let nx = 0, ny = 0, d;
      if (qx > 0 && qy > 0) { const l = Math.hypot(qx, qy) || 1; nx = qx / l * sx; ny = qy / l * sy; d = l - r; }
      else if (qx > qy) { nx = sx; d = qx - r; } else { ny = sy; d = qy - r; }
      each(at, d, nx, ny, x, y);
    }
  }
  return [W, H];
}
const sheet = (w, h, pad, scale) => { const c = D.createElement('canvas'); c.width = Math.round((w + pad * 2) * scale); c.height = Math.round((h + pad * 2) * scale); return c; };
const kept = new Map();                            // the last few maps and light sheets, by size and optics
const keep = (key, build) => { let v = kept.get(key); if (v) kept.delete(key); else v = build(); kept.set(key, v); if (kept.size > 80) kept.delete(kept.keys().next().value); return v; };

// Red and green hold where to look, blue holds the shape.
function bendMap(w, h, r, o, scale) {
  const reach = reachOf(o, w, h), amount = reach * o.depth, pull = 1 / Math.max(o.zoom, .1) - 1;
  const most = Math.max(amount * travel(0) + Math.max(w, h) / 2 * Math.abs(pull), 1), pad = Math.ceil(amount * travel(0)) + 3;
  return keep(['m', w, h, r, o.bevel, o.depth, o.zoom, scale].join(), () => {
    const c = sheet(w, h, pad, scale), g = c.getContext('2d'), im = g.createImageData(c.width, c.height), px = im.data;
    field(w, h, r, pad, scale, (at, d, nx, ny, x, y) => {
      const b = d > .5 || d < -reach ? 0 : travel(clamp(-d / reach, 0, 1)) * amount, on = d > .5 ? 0 : pull;
      px[at] = 127.5 + 127.5 * (nx * b + x * on) / most + .5;
      px[at + 1] = 127.5 + 127.5 * (ny * b + y * on) / most + .5;
      px[at + 2] = 255 * smooth(.5, -.5, d); px[at + 3] = 255;
    });
    g.putImageData(im, 0, 0);
    return { url: c.toDataURL(), scale: most * 2, pad };
  });
}

// Everything the glass adds on top of the bent page, in one sheet: shadow, lift, tint, reflections, rim.
function lightSheet(w, h, r, o, scale) {
  const more = strong() ? 1 : 0, [lx, ly] = LG.light, reach = reachOf(o, w, h), { rim, lift, shadow, dispersion, tint: [tr, tg, tb, ta], edge: [er, eg, eb, ea] } = o, dye = (v, c) => v * mix(1, c, ea);
  return keep(['l', w, h, r, o.bevel, rim, lift, shadow, dispersion, o.tint, o.edge, scale, more, lx, ly].join(), () => {
    const c = sheet(w, h, SHADE, scale), g = c.getContext('2d'), im = g.createImageData(c.width, c.height), px = im.data;
    let R, G, B, A;                                // premultiplied, painted from the bottom up
    const veil = (r, g, b, a) => { a = clamp(a, 0, 1); const k = 1 - a; R = R * k + r * a; G = G * k + g * a; B = B * k + b * a; A = A * k + a; };
    field(w, h, r, SHADE, scale, (at, d, nx, ny) => {
      const facing = nx * lx + ny * ly, out = Math.max(d, 0);
      const cast = d < -1 ? 0 : clamp(shadow * (.34 * Math.exp(-out / 9) * (.55 - .45 * facing) + .16 * Math.exp(-out / 1.6)), 0, 1) * smooth(SHADE, SHADE - 8, d);
      const inside = smooth(.5, -.5, d);
      R = G = B = A = 0;
      if (inside > 0) {
        const t = clamp(-d / reach, 0, 1), edge = 1 - t, fresnel = edge ** 4, s = rim * (1 + more);
        veil(1, 1, 1, lift * (.75 + .25 * edge));
        veil(tr, tg, tb, ta * mix(1, .35 + .65 * smooth(0, .8, t), smooth(.4, .7, ta)));   // under a strong tint the shoulder stays clear, so it still shows the page
        veil(1, 1, 1, s * fresnel * (.05 + .26 * Math.max(facing, 0) ** 2));
        veil(1, .985, .95, s * fresnel * .30 * Math.max(-facing, 0) ** 3);
        if (d > -5) {
          veil(0, 0, 0, Math.exp(-(((d + .1) / .55) ** 2)) * .34 * Math.min(rim, 1));
          const line = Math.exp(-(((d + 1.15) / .62) ** 2)), shine = .2 + .8 * Math.abs(facing) ** 1.6 * (facing > 0 ? 1 : .78);
          const film = k => clamp(.92 * (1 + Math.min(dispersion, 1) * .38 * (1 - .75 * ea) * Math.cos(6.283 * (facing * .7 + t + k))), 0, 1);
          if (ea) veil(er, eg, eb, ea * .8 * Math.exp(d / 3.2) * smooth(0, 1.5, -d) * (.35 + .65 * Math.abs(facing)));      // the colour spills a little way into the glass
          veil(dye(film(0), er), dye(film(.33), eg), dye(film(.67), eb), line * clamp(shine * s + more * .4 + ea * .25, 0, 1));
        }
      }
      const a = A * inside + cast * (1 - inside);
      if (a <= 0) return;
      px[at] = 255 * R * inside / a; px[at + 1] = 255 * G * inside / a; px[at + 2] = 255 * B * inside / a; px[at + 3] = 255 * a;
    });
    g.putImageData(im, 0, 0);
    return c;
  });
}

const dot = D.createElement('canvas').getContext('2d', { willReadFrequently: true });
function rgba(css) {                               // any CSS colour, color-mix() included, to 0...1 numbers
  dot.canvas.width = dot.canvas.height = 1; dot.fillStyle = css; dot.fillRect(0, 0, 1, 1);
  const p = dot.getImageData(0, 0, 1, 1).data; return [p[0] / 255, p[1] / 255, p[2] / 255, p[3] / 255];
}

/* ---------- a copy of what is behind the glass (WebKit) ---------- */
const PROPS = ('display visibility width height padding-top padding-right padding-bottom padding-left margin-top margin-right margin-bottom margin-left '
  + 'border-top-width border-right-width border-bottom-width border-left-width border-top-style border-right-style border-bottom-style border-left-style '
  + 'border-top-color border-right-color border-bottom-color border-left-color border-top-left-radius border-top-right-radius border-bottom-left-radius border-bottom-right-radius '
  + 'background-color background-image background-position background-size background-repeat background-clip background-origin box-shadow opacity overflow-x overflow-y '
  + 'position top right bottom left z-index transform transform-origin filter mix-blend-mode clip-path mask-image mask-size mask-position mask-repeat mask-clip mask-composite '
  + 'flex-direction flex-wrap flex-grow flex-shrink flex-basis align-items align-self align-content justify-content justify-items justify-self row-gap column-gap order '
  + 'grid-template-columns grid-template-rows grid-column-start grid-column-end grid-row-start grid-row-end vertical-align object-fit object-position list-style-type '
  + 'color -webkit-text-fill-color -webkit-font-smoothing font-family font-size font-weight font-style font-stretch font-variant-numeric font-variant-caps font-feature-settings font-variation-settings '
  + 'line-height letter-spacing word-spacing text-align text-transform text-indent text-shadow text-overflow text-decoration-line text-decoration-style text-decoration-color text-decoration-thickness text-underline-offset white-space '
  + 'appearance -webkit-appearance accent-color fill fill-opacity stroke stroke-width stroke-opacity stroke-linecap stroke-linejoin stroke-dasharray stroke-dashoffset paint-order text-anchor dominant-baseline stop-color stop-opacity').split(' ');
const IGNORE = /^(SCRIPT|STYLE|TEMPLATE|LINK|IFRAME|OBJECT|EMBED|NOSCRIPT)$/, WHOLE = /^(IMG|CANVAS|VIDEO|INPUT|SELECT|TEXTAREA|PROGRESS|METER|HR)$/;
const styleOf = cs => { let s = ''; for (const p of PROPS) { const v = cs.getPropertyValue(p); if (v) s += p + ':' + v + ';'; } return s + 'box-sizing:border-box;transition:none;animation:none;pointer-events:none;'; };
const hasText = el => { for (const n of el.childNodes) if (n.nodeType === 3 && n.data.trim()) return true; return false; };

const NOLAYER = { position: 'static', overflow: 'visible', opacity: 1, filter: 'none', transform: 'none', clipPath: 'none', maskImage: 'none', mixBlendMode: 'normal', zIndex: 'auto' };
function pseudo(el, which, into, grid) {
  if (el.classList.contains('lg')) return;
  const cs = getComputedStyle(el, which), c = cs.content;
  if (!c || c === 'none' || c === 'normal' || cs.display === 'none') return;
  const loose = /absolute|fixed/.test(cs.position); if (loose && !grid) return;
  const s = make('span'); s.style.cssText = styleOf(cs); if (loose) Object.assign(s.style, NOLAYER, { display: 'block', gridArea: '1/1', margin: `${cs.top} 0 0 ${cs.left}`, opacity: cs.opacity > .5 ? 1 : 0 }); s.textContent = /^"/.test(c) ? c.slice(1, -1) : '';
  which === '::before' ? into.prepend(s) : into.append(s);
}
const FIELD = /^(text|search|email|url|tel|password|number|date|time|month|week|datetime-local)$/;
function shell(el) {
  const tag = el.tagName;
  // A field has clipped boxes of its own inside, and those are layers. Its words in a plain box look the same.
  if (tag === 'TEXTAREA' || (tag === 'INPUT' && FIELD.test(el.type))) { const c = make('div'); c.textContent = el.type === 'password' ? '•'.repeat(el.value.length) : el.value || el.placeholder; return c; }
  if (tag === 'CANVAS' || tag === 'VIDEO') {
    const c = D.createElement('canvas'); c.width = el.width || el.videoWidth || 1; c.height = el.height || el.videoHeight || 1;
    try { c.getContext('2d').drawImage(el, 0, 0, c.width, c.height); } catch {}
    return c;
  }
  if (el instanceof SVGElement) return el.cloneNode(false);
  if (!WHOLE.test(tag)) return make(getComputedStyle(el).display.startsWith('inline') ? 'span' : 'div');
  const c = el.cloneNode(tag === 'SELECT');        // no name: a copied radio would uncheck the real one
  for (const a of ['id', 'name', 'class', 'autofocus', 'form']) c.removeAttribute(a);
  if ('value' in el && tag !== 'IMG' && el.type !== 'file') c.value = el.value;
  if ('checked' in el) c.checked = el.checked;
  c.tabIndex = -1;
  return c;
}
function room(el) {                                // an empty box where a skipped control stood, so the text around it wraps as it did
  const s = make('span'), cs = getComputedStyle(el); if (/absolute|fixed/.test(cs.position) || cs.display === 'none') return '';
  s.style.cssText = `display:${cs.display.startsWith('inline') ? 'inline-block' : 'block'};flex:none;width:${el.offsetWidth}px;height:${el.offsetHeight}px;margin:${cs.margin};vertical-align:middle`; return s;
}
function whole(el, skip, bare) {                         // text and pictures: keep the browser's own layout
  const c = shell(el); c.style.cssText = styleOf(getComputedStyle(el)); if (bare && !(el.ownerSVGElement)) Object.assign(c.style, NOLAYER); else if (c.style.position === 'relative') c.style.position = 'static';
  if (el.tagName === 'INPUT' && c.tagName === 'DIV') Object.assign(c.style, { display: 'grid', alignContent: 'center', whiteSpace: 'pre', appearance: 'none', webkitAppearance: 'none' });
  if (el.tagName === 'TEXTAREA') Object.assign(c.style, { whiteSpace: 'pre-wrap', appearance: 'none', webkitAppearance: 'none' });
  if (el.tagName === 'BUTTON' && !/flex|grid/.test(c.style.display)) { c.style.display = c.style.display.startsWith('inline') ? 'inline-grid' : 'grid'; c.style.placeContent = 'center'; }   // a button centres its text by itself
  if (!WHOLE.test(el.tagName)) {
    for (const n of el.childNodes) if (n.nodeType === 3) c.append(n.data); else if (n.nodeType === 1 && !IGNORE.test(n.tagName) && !n.classList.contains('lg-native')) { if (skip(n)) { if (!n.classList.contains('lg-pane')) c.append(room(n)); continue; } const k = n.classList.contains('lg-pane') ? null : whole(n, skip, bare); if (k) c.append(k); }
    if (!(el instanceof SVGElement)) { pseudo(el, '::before', c); pseudo(el, '::after', c); }
  }
  return c;
}
function photograph(origin, region, skip, neighbours, moves) {
  const out = make('div', 'copy'), live = [], fixed = [];
  let count = 0;
  const hit = r => r.right > region.left && r.left < region.right && r.bottom > region.top && r.top < region.bottom;
  // WebKit measures a filtered element by every positioned, clipped or see-through box inside it, however large, and
  // stretches the map to fit. So the copy is laid out with grid cells and margins, and no large box may form a layer.
  // Under a lens the copy moves, so there no box may form one. Such a box is copied solid, or left out when it is mostly faded.
  const small = r => !moves && r.left >= region.left && r.right <= region.right && r.top >= region.top && r.bottom <= region.bottom;
  const put = (c, r, from) => {
    const s = c.style; s.position = 'static'; s.gridArea = '1/1'; s.placeSelf = 'start'; s.margin = `${r.top - from.top}px 0 0 ${r.left - from.left}px`; s.width = r.width + 'px'; s.height = r.height + 'px'; s.transform = 'none'; s.zIndex = 'auto';
    if (!small(r) || c.tagName === 'svg') s.overflow = 'visible';
    if (!small(r)) Object.assign(s, NOLAYER);
  };
  const ground = [root, D.body].map(e => [e, getComputedStyle(e)]).filter(([, s]) => s.backgroundImage !== 'none' || !/, 0\)$|transparent/.test(s.backgroundColor));
  for (const [e, s] of ground) {
    const g = make('div', '', out); g.style.cssText = `background:${s.backgroundImage} ${s.backgroundPosition}/${s.backgroundSize} ${s.backgroundRepeat};`;
    if (s.backgroundImage !== 'none') { count++; const r = s.backgroundAttachment === 'fixed' ? { left: 0, top: 0, width: innerWidth, height: innerHeight } : root.getBoundingClientRect(); put(g, { left: r.left, top: r.top, width: r.width, height: Math.max(r.height, innerHeight) }, origin); }
    else { put(g, { left: region.left, top: region.top, width: region.right - region.left, height: region.bottom - region.top }, origin); }
    g.style.backgroundColor = s.backgroundColor;
  }
  // A canvas is a layer of its own, which a filter cannot reach. It goes in as a picture, cut to the part behind the glass.
  const crop = (src, into, from, opacity) => {
    const r = src.getBoundingClientRect(), a = { left: Math.max(r.left, region.left), top: Math.max(r.top, region.top), right: Math.min(r.right, region.right), bottom: Math.min(r.bottom, region.bottom) };
    a.width = a.right - a.left; a.height = a.bottom - a.top; if (a.width < 1 || a.height < 1) return;
    const kx = (src.videoWidth || src.width) / r.width, ky = (src.videoHeight || src.height) / r.height, c = D.createElement('canvas'); c.width = Math.ceil(a.width * kx); c.height = Math.ceil(a.height * ky);
    try { c.getContext('2d').drawImage(src, (a.left - r.left) * kx, (a.top - r.top) * ky, a.width * kx, a.height * ky, 0, 0, c.width, c.height); } catch {}
    const b = make('div', '', into); try { b.style.cssText = `background:url(${c.toDataURL()}) 0 0/100% 100% no-repeat;opacity:${opacity}`; } catch {} put(b, a, from);
  };
  const layer = k => { const c = getComputedStyle(k); return c.position === 'static' ? 0 : parseInt(c.zIndex) || .5; };
  const wide = r => r.width * r.height > innerWidth * innerHeight / 2;
  const walk = (el, into, from, still) => {          // still: inside a backdrop fixed to the window, kept whole because scrolling brings its other parts behind the glass
    for (const k of [...el.children].filter(k => !IGNORE.test(k.tagName)).map(k => [layer(k), k]).sort((a, b) => a[0] - b[0]).map(p => p[1])) {
      if (k.classList.contains('lg-native') || (moves && k.classList.contains('lg-pill')) || k.classList.contains('lg-fx') || k.hasAttribute('data-lg-skip') || skip(k)) continue;
      const r = k.getBoundingClientRect();
      if (k.classList.contains('lg-pane')) {
        const lit = neighbours && k.glass?.light; if (!lit || !hit(r)) continue;
        crop(lit, into, from, lit.style.opacity || 1); count++; continue;
      }
      const cs = getComputedStyle(k);
      if (cs.display === 'none' || cs.opacity < (small(r) ? .03 : .5) || cs.visibility === 'hidden') continue;
      if (cs.display === 'contents') { walk(k, into, from, still); continue; }
      const stays = still || (cs.position === 'fixed' && wide(r));
      if (r.width && r.height && !stays && !hit(r)) continue;
      if (/^(CANVAS|VIDEO)$/.test(k.tagName)) { crop(k, into, from, cs.opacity); count++; continue; }
      const leaf = k instanceof SVGElement || WHOLE.test(k.tagName) || hasText(k);
      let c;
      if (leaf) { c = whole(k, skip, !small(r)); if (hasText(k)) r.width += .5; }
      else { c = make('div'); c.style.cssText = styleOf(cs); c.style.display = 'grid'; c.style.gridTemplate = '0/0'; c.style.placeContent = 'start'; c.style.padding = c.style.gap = 0; pseudo(k, '::before', c, true); }
      if (c.style.display === 'inline') c.style.display = 'block';
      put(c, r, from); into.append(c);
      if (leaf || cs.backgroundImage !== 'none' || cs.boxShadow !== 'none' || parseFloat(cs.borderTopWidth) || !/, 0\)$|transparent/.test(cs.backgroundColor)) count++;
      if (cs.position === 'fixed') fixed.push([c, r.left, r.top, into === out]);
      if (k.classList.contains('lg-live')) live.push([k, c]);
      if (!leaf) { walk(k, c, { left: r.left + parseFloat(cs.borderLeftWidth), top: r.top + parseFloat(cs.borderTopWidth) }, stays); pseudo(k, '::after', c, true); }
    }
  };
  walk(D.body, out, origin);
  return { out, live, fixed, plain: !count };             // plain: nothing but one flat colour, so nothing to bend
}

// Fades part of a copy without `opacity`: that would form a layer, and WebKit would shift the whole lens.
function faint(e, by) {
  if (e.faint === by) return; e.faint = by; if (!(e instanceof SVGElement)) { e.style.visibility = by < .35 ? 'hidden' : ''; return; }
  for (const k of e.querySelectorAll('*')) k.style.strokeOpacity = k.style.fillOpacity = by;
}

/* ---------- one piece of glass ---------- */
const panes = new Set();
const SKIN = `:host{all:initial;position:absolute;left:0;top:0;pointer-events:none}
.bend,.light,.copy,.fill{position:absolute;pointer-events:none}.copy{display:grid;grid-template:0/0;position:static}.clip{position:absolute;inset:0;overflow:hidden;contain:paint}.fill{inset:0;border-radius:inherit;overflow:hidden}
.bend.through{opacity:0!important}
.spot{position:absolute;left:0;top:0;width:150px;height:150px;margin:-75px;opacity:0;background:radial-gradient(closest-side,var(--lg-light),transparent)}
.edge{position:absolute;inset:0;opacity:0;border-radius:inherit;padding:1.5px;-webkit-mask:linear-gradient(#000 0 0) content-box,linear-gradient(#000 0 0);-webkit-mask-composite:xor;mask:linear-gradient(#000 0 0) content-box exclude,linear-gradient(#000 0 0)}
.streak{position:absolute;inset:-20% auto -20% 0;width:46%;opacity:0;background:linear-gradient(105deg,transparent,rgba(255,255,255,.34) 50%,transparent)}
.flash{position:absolute;inset:0;opacity:0;border-radius:inherit;background:radial-gradient(closest-side,#fff,rgba(214,241,255,.35))}`;
const NUMBERS = ['depth', 'bevel', 'dispersion', 'rim', 'zoom', 'lift', 'shadow', 'frost'];

class Glass {
  /** @param host an element with position and isolation (the .lg classes have both)
      @param over true for a lens lying on top of the host's content, false for a pane beneath it */
  constructor(host, { over = false, cls = '' } = {}) {
    this.host = host; this.over = over; this.id = 'lg' + ++serial;
    this.el = make('span', 'lg-pane ' + (over ? 'lg-lens ' : '') + cls); this.el.setAttribute('aria-hidden', 'true'); this.el.glass = this;
    this.shade = this.el.attachShadow({ mode: 'open' });
    this.shade.innerHTML = `<style>${SKIN}</style><svg width="0" height="0" style="position:absolute"></svg><div class="bend"><div class="clip" inert></div></div><canvas class="light"></canvas><div class="fill"><div class="spot"></div><div class="edge"></div><div class="flash"></div><div class="streak"></div></div>`;
    [this.svg, this.bend, this.clip, this.light, this.fill] = this.shade.querySelectorAll('svg,.bend,.clip,.light,.fill');
    this.x = this.y = 0; this.sx = this.sy = 1; this.shown = 1;
    host.append(this.el); panes.add(this);
  }
  optics() {
    const s = getComputedStyle(this.el), o = { tint: rgba(s.color), edge: rgba(s.outlineColor) };
    for (const k of NUMBERS) o[k] = parseFloat(s.getPropertyValue('--lg-' + k)) || 0;
    return o;
  }
  shape(w, h, r) {
    if (!(w >= 2 && h >= 2)) return;                 // hidden, or not laid out yet
    w = Math.round(w * 2) / 2; h = Math.round(h * 2) / 2; r = Math.min(r, w / 2, h / 2);
    const o = this.optics(), dpr = clamp(devicePixelRatio || 1, 1, 2), dull = solid(), key = [w, h, r, NUMBERS.map(k => o[k]), o.tint, o.edge, dpr, dull, strong()].join();
    if (key === this.key) return; this.key = key;
    this.w = w; this.h = h; this.o = o;
    this.el.style.width = w + 'px'; this.el.style.height = h + 'px'; this.el.style.borderRadius = this.fill.style.borderRadius = r + 'px';
    const L = lightSheet(w, h, r, o, dpr), c = this.light;
    c.width = L.width; c.height = L.height; c.getContext('2d').drawImage(L, 0, 0);
    c.style.cssText = `left:${-SHADE}px;top:${-SHADE}px;width:${w + SHADE * 2}px;height:${h + SHADE * 2}px;opacity:${this.shown}`;
    this.flat = dull || (o.depth <= 0 && o.zoom === 1);
    if (this.flat) { this.bend.style.display = 'none'; return; }
    const m = bendMap(w, h, r, o, dpr), pad = this.pad = m.pad, k = .26 * o.dispersion, src = o.frost > 0 ? 'f' : 'SourceGraphic';
    // Red bends least, blue most. The three are added back together, so white stays white.
    const band = (n, by) => `<feDisplacementMap in="${src}" in2="m" scale="${(m.scale * by).toFixed(2)}" xChannelSelector="R" yChannelSelector="G"/><feColorMatrix values="${[0, 1, 2].map(c => c === n ? [0, 1, 2].map(i => +(i === n)).join(' ') + ' 0 0' : '0 0 0 0 0').join(' ')} 0 0 0 1 0" result="b${n}"/>`;
    // The region is given as a share of the box: WebKit reads userSpaceOnUse from the page's corner, not the element's.
    this.svg.innerHTML = `<filter id="${this.id}" x="0" y="0" width="1" height="1" color-interpolation-filters="sRGB"><feImage href="${m.url}" preserveAspectRatio="none" result="m"/>`
      + (o.frost > 0 ? `<feGaussianBlur in="SourceGraphic" stdDeviation="${o.frost / 2}" result="f"/>` : '')
      + (k > .02 ? band(0, 1 - k) + band(1, 1) + band(2, 1 + k) + '<feBlend in="b0" in2="b1" mode="screen" result="a"/><feBlend in="a" in2="b2" mode="screen" result="c"/>'
        : `<feDisplacementMap in="${src}" in2="m" scale="${m.scale}" xChannelSelector="R" yChannelSelector="G" result="c"/>`)
      + `<feColorMatrix in="m" values="0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 1 0 0" result="s"/><feComposite in="c" in2="s" operator="in"/></filter>`;
    this.bend.style.cssText = `inset:${-pad}px;opacity:${this.shown}`;
    if (LG.engine === 'live') this.bend.style.backdropFilter = `url(#${this.id})`;
    else {
      // WebKit keeps the first drawing of a filter, made before its map has loaded. Draw it only once the map is ready.
      const now = this.key; this.bend.style.visibility = 'hidden'; this.ready = false; this.look();
      const img = new Image(); img.src = m.url; img.decode().catch(() => {}).then(() => requestAnimationFrame(() => { if (now !== this.key) return; this.ready = true; this.bend.style.filter = `url(#${this.id})`; this.bend.style.visibility = this.shown < .01 ? 'hidden' : ''; }));
    }
  }
  /** Takes a new copy of the page behind the glass. Does nothing where the glass is live. */
  look() {
    if (LG.engine === 'live' || this.flat || !this.key) return;
    if (!this.over && performance.now() < follow) { this.stale = true; return; }      // the page is changing colour: the copy is taken when it is done
    const at = this.host.getBoundingClientRect(), pad = this.pad + (this.over ? 30 : 0);
    if (!at.width || (!this.over && (at.bottom < -200 || at.top > innerHeight + 200))) { this.stale = true; return; }
    if (Math.abs(at.width / this.host.offsetWidth - 1) > .005) { this.stale = true; return; }          // mid-swell or opening: wait until it is still
    const skip = this.over ? k => k === this.el : k => k === this.host || k.classList.contains('lg-menu');
    const p = photograph(at, { left: at.left - pad, right: at.right + pad, top: at.top - pad, bottom: at.bottom + pad }, skip, this.over || this.host.classList.contains('lg-menu'), this.over);
    this.stale = false; this.seen = at.top; this.live = p.live; this.fixed = p.fixed; this.bend.style.display = p.plain ? 'none' : ''; this.plain = p.plain;
    this.clip.replaceChildren(p.plain ? '' : p.out); this.copy = p.out; this.register();
  }
  /** The page scrolled: the copy moves along with the glass, only what is fixed to the window has to slide under it. */
  slide(at = this.host.getBoundingClientRect()) {
    if (LG.engine === 'live' || this.flat || !this.key) return 0;      // returns what it cost: 1 for a slide, 3 for a new copy
    if (at.bottom < -60 || at.top > innerHeight + 60) { this.stale = true; return 0; }
    if (this.stale || !this.fixed || this.fixed.some(f => !f[3]) || Math.abs(at.top - this.seen) < .5) { this.look(); return 3; }   // the last case: glass that is itself fixed, the page runs under it
    for (const [c, x, y] of this.fixed) c.style.margin = `${y - at.top}px 0 0 ${x - at.left}px`;
    return this.fixed.length ? 1 : 0;
  }
  register() {                                     // keeps the copy still while the lens moves and stretches over it
    if (!this.copy || this.plain) return;
    // Lined up at the lens's middle: a stretched lens stretches what it shows, and at rest the two agree everywhere.
    const over = this.over ? [this.x + (this.sx - 1) * this.w / 2, this.y + (this.sy - 1) * this.h / 2] : [0, 0];
    this.copy.style.margin = `${this.pad - over[1]}px 0 0 ${this.pad - over[0]}px`;
    for (const [from, to] of this.live || []) { const s = getComputedStyle(from); to.style.width = from.getBoundingClientRect().width + 'px'; to.style.backgroundColor = s.backgroundColor; faint(to, +s.opacity); }
  }
  /** Moves a lens: its box in the host, stretched to w by h without redrawing the optics. */
  place(x, y, w, h) {
    this.x = x; this.y = y; this.sx = w / this.w; this.sy = h / this.h;
    this.el.style.transform = `translate(${x}px,${y}px) scale(${this.sx},${this.sy})`; this.el.style.transformOrigin = '0 0';
    if (this.shown > .01 && LG.engine === 'copy') this.register();
  }
  show(p) {                                        // opacity goes on the leaves: on the pane itself it would cut Chromium's glass off from the page
    p = clamp(p, 0, 1); if (p === this.shown) return; this.shown = p;
    this.bend.style.opacity = this.light.style.opacity = p; this.light.style.visibility = p < .01 ? 'hidden' : ''; this.bend.style.visibility = p < .01 || this.ready === false ? 'hidden' : '';
  }
  /** Light from a lamp at x, y (in the pane), 0...1 bright. It pools under the lamp, lights the nearest edge, and leaves through the far one. */
  shine(x, y, on) {
    const [spot, edge] = this.lamp ||= this.shade.querySelectorAll('.spot,.edge'); spot.style.opacity = .42 * on; edge.style.opacity = on; if (on < .004) return;
    spot.style.transform = `translate(${x}px,${y}px)`;
    edge.style.background = `radial-gradient(circle 95px at ${x}px ${y}px,var(--lg-light),transparent),radial-gradient(circle 60px at ${this.w - x}px ${this.h - y}px,var(--lg-light),transparent)`;
  }
  flash() { if (!calm()) this.shade.querySelector('.flash').animate({ opacity: [.8, .5, 0] }, { duration: 480, easing: 'ease-in' }); }
  sheen() { if (!calm()) this.shade.querySelector('.streak').animate([{ opacity: 1, transform: 'translateX(-110%)' }, { opacity: 1, transform: 'translateX(330%)' }], { duration: 760, easing: 'cubic-bezier(.3,.1,.3,1)' }); }
  remove() { this.el.remove(); panes.delete(this); }
}

// Copies go stale when the page moves or changes colour. Retaking twenty of them, or even sliding them, takes longer than
// a frame, so the glass takes turns: each frame redraws only what fits, the longest waiting first, and the rest follows.
const turn = new Set(); let rolling = 0, share = 4, before = 0, follow = 0;
function roll(now) {
  rolling = 0;
  if (before && now - before > 21) share = Math.max(3, share - 1); else if (before) share = Math.min(6, share + .03); before = now;
  const queue = [...turn], seen = queue.map(p => p.host.getBoundingClientRect()); let spent = 0;          // read everything first, then write
  queue.forEach((p, i) => {
    const cost = LG.engine === 'live' ? .3 : p.dirty || p.stale ? 3 : 1; if (spent && spent + cost > share && !p.host.lgTrack?.held) return;
    turn.delete(p);
    if (!p.el.isConnected && !p.host.isConnected) panes.delete(p);
    else if (p.dirty) { p.dirty = false; p.fit ? p.fit(true) : p.look(); if (now >= follow) p.bend.classList.remove('through'); spent += seen[i].bottom < -200 || seen[i].top > innerHeight + 200 ? .3 : cost; }
    else spent += p.slide(seen[i]);
  });
  if (turn.size) rolling ||= requestAnimationFrame(roll); else before = 0;
}
const wake = () => { rolling ||= requestAnimationFrame(roll); };
function scrolled() { for (const p of panes) if (p.over && !p.host.lgTrack?.held) p.stale = true; else turn.add(p); wake(); }
function refresh() { for (const p of panes) { p.dirty = true; turn.add(p); } wake(); }
// While the page fades to another colour, a copy would be wrong a frame later, and twenty copies a frame are too many.
// So the panes let the page itself show through, straight, and bend again one by one when it is over. A lens in use keeps up.
// No opacity transition here: in WebKit its start and end each cost two or three frames.
const fading = () => {
  if (performance.now() >= follow) return refresh();
  for (const p of panes) if (p.over) if (p.shown > .01) { p.dirty = true; turn.add(p); } else p.stale = true;
  if (turn.size) wake(); requestAnimationFrame(fading);
};
function repaint(ms = 0) {
  if (LG.engine === 'live') return refresh();
  const idle = performance.now() >= follow; follow = performance.now() + ms;
  if (!ms) { if (idle) refresh(); return; }            // else the loop is running and ends the fade by itself
  if (ms > 100) for (const p of panes) if (!p.over) { p.bend.classList.add('through'); p.dirty = true; turn.add(p); } if (idle) fading();
}

/* ---------- motion ---------- */
// Same springs as CrystalMotion: response in seconds, damping ratio.
const SPRING = { lead: [.26, .78], trail: [.40, .76], press: [.30, .62], release: [.42, .74], open: [.38, .76], calm: [.16, 1], dawn: [.62, .9], dusk: [.74, .9], lamp: [.2, 1] };   // dawn, dusk: slow enough to see an eclipse
const moving = new Set(); let clock = 0;
function tick(now) {
  const dt = clamp((now - clock) / 1000, 0, .25), steps = Math.ceil(dt / .004) || 1, h = dt / steps; clock = now;   // slow frames skip ahead, they don't slow the glass down
  for (const m of [...moving]) {
    let busy = false;
    for (const s of m.springs) {
      const [resp, ratio] = SPRING[calm() ? 'calm' : s.kind], w = 6.283 / resp;
      for (let i = 0; i < steps; i++) { s.v += (w * w * (s.to - s.at) - 2 * ratio * w * s.v) * h; s.at += s.v * h; }
      if (Math.abs(s.to - s.at) < s.eps && Math.abs(s.v) < s.eps * 20) { s.at = s.to; s.v = 0; } else busy = true;
    }
    m.draw(); if (!busy) { moving.delete(m); m.rest?.(); }
  }
  if (moving.size) requestAnimationFrame(tick);
}
const run = m => { if (!moving.size) { clock = performance.now(); requestAnimationFrame(tick); } moving.add(m); };
const spring = (at, eps, kind) => ({ at, to: at, v: 0, eps, kind });
/** How much a lens thins as it is pulled longer than its resting width. 0 at rest, 1 when twice as long. */
LG.squash = stretch => 1 - .22 * clamp(stretch, 0, 1);

/* ---------- panes and buttons ---------- */
const sizes = new ResizeObserver(list => { for (const e of list) e.target.lgFit?.(); });
const radiusOf = el => parseFloat(getComputedStyle(el).borderTopLeftRadius) || 0;
function pane(host) {
  if (host.lgPane) return host.lgPane;
  host.classList.add('lg');
  const g = host.lgPane = new Glass(host);
  g.fit = again => { const k = g.key; g.shape(host.offsetWidth, host.offsetHeight, radiusOf(host)); if (again && k === g.key) g.look(); };
  host.lgFit = () => g.fit(); sizes.observe(host); g.fit();
  // Apps write textContent and innerHTML into their buttons. Put the glass back before the next frame.
  new MutationObserver(() => { if (g.el.parentNode !== host) host.append(g.el); }).observe(host, { childList: true });
  return g;
}
function button(el) {
  if (el.lgButton) return el.lgPane; el.lgButton = true; el.classList.add('lg-press');
  const g = pane(el), s = spring(0, .002, 'press');
  const m = { springs: [s], draw() { el.style.scale = s.at ? 1 + s.at * Math.min(.07, 7 / Math.max(el.offsetWidth, 1)) : ''; }, rest() { if (!s.to && g.stale) g.look(); } };
  const go = (to, kind) => { if (calm()) return; s.to = to; s.kind = kind; run(m); };
  let down = false;
  const press = () => { if (el.disabled || down) return; down = true; go(1, 'press'); }, lift = done => { if (!down) return; down = false; go(0, 'release'); if (done) g.sheen(); };
  el.addEventListener('pointerdown', e => { if (!e.button) press(); });
  addEventListener('pointerup', e => lift(el.contains(e.target))); addEventListener('pointercancel', () => lift()); el.addEventListener('dragstart', () => lift());
  el.addEventListener('keydown', e => { if ((e.key === 'Enter' || e.key === ' ') && !e.repeat) press(); }); el.addEventListener('keyup', () => lift(true)); el.addEventListener('blur', () => lift());
  return g;
}

/* ---------- light that follows the pointer ---------- */
const NEAR = 110;                                    // px at which an edge starts to notice the pointer
/** data-lg-light on a control, or on anything around controls: their glass reacts to the pointer as if it carried a lamp. */
function lamps() {
  let e = null, asked = 0;
  const lamp = p => p.beam ||= { x: spring(0, .1, 'lamp'), y: spring(0, .1, 'lamp'), a: spring(0, .003, 'lamp'), get springs() { return [this.x, this.y, this.a]; }, draw() { p.shine(this.x.at, this.y.at, clamp(this.a.at, 0, 1)); } };
  const look = () => {
    asked = 0; const lit = []; for (const p of panes) if (!p.over && p.w && (p.beam || p.host.closest('[data-lg-light]'))) lit.push([p, p.host.getBoundingClientRect()]);
    for (const [p, r] of lit) {
      const off = !e || p.host.disabled || solid(), away = off ? NEAR : Math.hypot(Math.max(r.left - e.clientX, 0, e.clientX - r.right), Math.max(r.top - e.clientY, 0, e.clientY - r.bottom)), to = (1 - Math.min(away / NEAR, 1)) ** 2;
      if (!to && !p.beam?.a.to) continue;
      const b = lamp(p); b.a.to = to;
      if (to) { b.x.to = e.clientX - r.left; b.y.to = e.clientY - r.top; if (b.a.at < .01) for (const s of [b.x, b.y]) { s.at = s.to; s.v = 0; } }     // a lamp that was out comes on where the pointer is
      run(b);
    }
  };
  const at = (ev, on) => { e = on ? ev : null; asked ||= requestAnimationFrame(look); }, o = { capture: true, passive: true };
  addEventListener('pointermove', ev => at(ev, ev.pointerType !== 'touch' || ev.buttons), o); addEventListener('pointerdown', ev => at(ev, true), o);
  for (const t of ['pointerup', 'pointercancel']) addEventListener(t, ev => { if (ev.pointerType === 'touch') at(ev, false); }, o);
  root.addEventListener('pointerleave', ev => at(ev, false)); addEventListener('blur', ev => { if (ev.target === window) at(ev, false); });
}

/* ---------- a lens that travels: segmented controls, tab bars, sliders, toggles ---------- */
const lenses = new Set();
const between = (a, b, v) => { const t = clamp((v - a) / (b - a), 0, 1); return t * t * (3 - 2 * t); };
class Lens {
  constructor(host, { grow = [14, 10], round } = {}) {
    this.host = host; this.grow = grow; this.round = round;
    this.pill = make('span', 'lg-pill', host); this.pill.setAttribute('aria-hidden', 'true');
    this.glass = new Glass(host, { over: true }); this.glass.show(0); this.glass.fit = () => { if (this.box?.w) { this.glass.shape(this.box.w + this.grow[0], this.box.h + this.grow[1], 999); if (this.p.at > .01) this.glass.look(); else this.glass.stale = true; this.draw(); } };
    this.l = spring(0, .05, 'lead'); this.r = spring(0, .05, 'trail'); this.p = spring(0, .004, 'press');
    this.springs = [this.l, this.r, this.p]; this.followers = []; lenses.add(this);
  }
  /** Where the lens should be, in the host: x, y, w, h. */
  to(box, { jump = false } = {}) {
    const was = this.box; this.box = box; this.host.classList.toggle('lg-empty', !box.w); if (!box.w) return;
    const ahead = !was || box.x + box.w / 2 >= was.x + was.w / 2;
    const [first, second] = this.slow && !this.dragged ? ['dawn', 'dusk'] : ['lead', 'trail']; this.l.kind = ahead ? second : first; this.r.kind = ahead ? first : second;
    this.l.to = box.x; this.r.to = box.x + box.w;
    if (!was || was.w !== box.w || was.h !== box.h) this.glass.shape(box.w + this.grow[0], box.h + this.grow[1], 999);
    if (!was || jump) { for (const s of [this.l, this.r]) { s.at = s.to; s.v = 0; } this.draw(); } else run(this);
  }
  hold(on) {
    on = on || root.hasAttribute('data-lg-held'); if (on === !!this.held) return; this.held = on;
    this.p.to = on ? 1 : 0; this.p.kind = on ? 'press' : 'release';
    if (on && !this.lensless) { this.glass.look(); this.glass.flash(); } run(this);
  }
  draw() {
    const b = this.box; if (!b?.w || !this.glass.w) return;
    const p = this.lensless ? 0 : this.p.at, w = Math.max(this.r.at - this.l.at, 1), thin = calm() ? 1 : LG.squash(w / b.w - 1), h = (b.h + this.grow[1] * p) * thin, wide = w + this.grow[0] * p, x = this.l.at - this.grow[0] * p / 2, y = b.y + (b.h - h) / 2;
    this.pill.style.cssText = `width:${wide}px;height:${h}px;transform:translate(${x}px,${y}px);opacity:${clamp(1 - p, 0, 1)}`;
    this.glass.show(p * 1.15); if (p > .005) this.glass.place(x, y, wide, h);
    const now = { mid: this.l.at + w / 2, x, y, w: wide, h, stretch: w / b.w - 1 }; for (const f of this.followers) f(now);
  }
}
/* ---------- the eclipse: a glowing metal ring that a theme switch passes through ---------- */
/** Draws one moment of it. t: 0 at the stop on the left, 1 at the one on the right. size in px, R the radius of the disc. */
LG.eclipse = (g, size, R, t, { metal = '#ffd9a0', disc = '#060403' } = {}) => {
  const on = Math.min(between(.1, .28, t), 1 - between(.74, .9, t)); g.clearRect(0, 0, size, size); if (on <= 0) return 0;
  const [mr, mg, mb] = rgba(metal), tone = (k, a = 1) => `rgba(${[mr, mg, mb].map(c => Math.round(255 * (k > 1 ? mix(c, 1, k - 1) : c * k)))},${a})`;   // k: 1 the metal, 2 white, .4 its dark side
  const open = between(.5, .8, t), r = R * (.86 + .14 * on), turn = -.9 + 2.2 * t;
  g.save(); g.translate(size / 2, size / 2); g.globalAlpha = on;
  const halo = g.createRadialGradient(0, 0, r * .9, 0, 0, r * 1.95); halo.addColorStop(0, tone(1.1, .85)); halo.addColorStop(.3, tone(1, .34)); halo.addColorStop(1, tone(1, 0));
  g.fillStyle = halo; g.fillRect(-size / 2, -size / 2, size, size);
  g.beginPath(); g.arc(0, 0, r, 0, 7); g.fillStyle = disc; g.fill();
  // The far side of the disc catches the light first: a crescent that thickens on its way to becoming the moon.
  if (open > 0) { g.save(); g.clip(); g.fillStyle = tone(1.85); g.fillRect(-r, -r, 2 * r, 2 * r); g.beginPath(); g.arc(r * .62 * open, -r * .62 * open, r * (1 - .04 * open), 0, 7); g.fillStyle = disc; g.shadowColor = disc; g.shadowBlur = 2; g.fill(); g.restore(); }
  // Metal: light and dark bands around the ring, turning as it travels.
  const band = g.createConicGradient ? g.createConicGradient(turn, 0, 0) : null;
  if (band) for (const [at, k] of [[0, 1.95], [.1, 1.2], [.24, .5], [.38, 1.1], [.5, 1.75], [.62, 1.05], [.78, .42], [.9, 1.2], [1, 1.95]]) band.addColorStop(at, tone(k));
  g.beginPath(); g.arc(0, 0, r, 0, 7); g.lineWidth = Math.max(R * .22, 1.2); g.strokeStyle = band || tone(1.3); g.stroke();
  g.lineWidth = .5; g.strokeStyle = tone(1.9, .55); g.beginPath(); g.arc(0, 0, r + R * .07, 0, 7); g.stroke();
  // The diamond: the last point of sun, at the upper right.
  const spark = Math.exp(-(((t - .42) / .13) ** 2)), x = r * .707, y = -r * .707, q = R * 1.05;
  const star = g.createRadialGradient(x, y, 0, x, y, q); star.addColorStop(0, `rgba(255,255,255,${spark})`); star.addColorStop(.18, tone(1.8, .75 * spark)); star.addColorStop(1, tone(1, 0));
  g.globalCompositeOperation = 'lighter'; g.fillStyle = star; g.fillRect(x - q, y - q, 2 * q, 2 * q); g.restore();
  return on;
};
function ring(host, lens, items) {
  const c = make('canvas', 'lg-fx lg-ring', host), g = c.getContext('2d'), k = clamp(devicePixelRatio || 1, 1, 3), size = 52, R = 9; c.setAttribute('aria-hidden', 'true');
  c.width = c.height = size * k; c.style.width = c.style.height = size + 'px'; g.scale(k, k); lens.slow = true; let last = 0;
  lens.followers.push(({ mid }) => {
    const all = items(), at = b => b.offsetLeft + b.offsetWidth / 2, i = all.findIndex(b => at(b) > mid), a = all[i - 1], b = all[i];
    const t = a && b && !calm() ? (mid - at(a)) / (at(b) - at(a)) : 0, s = getComputedStyle(c), on = t || last ? LG.eclipse(g, size, R, t, { metal: s.color, disc: s.backgroundColor }) : 0;
    if (on || last) { c.style.transform = `translate(${mid - size / 2}px,${host.clientHeight / 2 - size / 2}px)`; c.style.opacity = on ? 1 : 0; }
    // A symbol gives way while the eclipse is over it, and comes back as it passes.
    for (const b of all) { const near = 1 - between(b.offsetWidth * .4, b.offsetWidth * .8, Math.abs(at(b) - mid)), f = b.firstElementChild; if (f) { if (!f.classList.contains('lg-live')) f.classList.add('lg-live'); f.style.opacity = on ? Math.max(1 - on * near, .04) : ''; } }
    last = on;
  });
}

/* ---------- night glow: neon on dark glass ---------- */
/** data-lg-neon: a lit tube around the chosen button. It stretches with the lens. */
function tube(host, lens) {
  const e = make('span', 'lg-fx lg-neon', host); e.setAttribute('aria-hidden', 'true');
  lens.followers.push(n => { e.style.cssText = `width:${n.w}px;height:${n.h}px;transform:translate(${n.x}px,${n.y}px)`; });
}
/** The outline of a capsule w by h whose upper edge swells by `rise` around `mid`. */
LG.swell = (w, h, mid, rise, wide) => {
  const r = Math.min(h, w) / 2, pts = [], bell = x => { const u = clamp(Math.abs(x - mid) / wide, 0, 1); return (1 + Math.cos(Math.PI * u)) / 2; };
  const put = (x, y, up) => pts.push((x).toFixed(2) + ' ' + (y - rise * bell(x) * up).toFixed(2));       // up: 0 where the end caps turn downwards, so the line never breaks
  for (let i = 0; i <= 12; i++) { const a = Math.PI / 2 * i / 12; put(r - r * Math.cos(a), r - r * Math.sin(a), Math.sin(a)); }
  for (let x = r + 3; x < w - r; x += 3) put(x, 0, 1);
  for (let i = 12; i >= 0; i--) { const a = Math.PI / 2 * i / 12; put(w - r + r * Math.cos(a), r - r * Math.sin(a), Math.sin(a)); }
  return `M${pts.join('L')}A${r} ${r} 0 0 1 ${w - r} ${h}L${r} ${h}A${r} ${r} 0 0 1 0 ${r}Z`;
};
/** data-lg-neon="wave": the whole outline is lit and swells over the chosen button, which rides up with it. */
function wave(host, lens, items) {
  lens.lensless = true;                              // the wave is the selection
  const s = D.createElementNS('http://www.w3.org/2000/svg', 'svg'); s.setAttribute('class', 'lg-fx lg-wave'); s.setAttribute('aria-hidden', 'true');
  s.innerHTML = '<path class="lg-wash"/>' + [[19, .025], [16, .035], [13, .045], [10.5, .06], [8, .08], [6, .12], [4.2, .22], [2.6, .7]].map(([w, o]) => `<path stroke-width="${w}" stroke-opacity="${o}"/>`).join('') + '<path class="lg-core" stroke-width="1.3"/>';   // stacked strokes: a blur here would be redrawn every frame
  host.append(s); const lines = [...s.children];
  lens.followers.push(({ mid, stretch }) => {
    const w = host.clientWidth, h = host.clientHeight, all = items(), near = all.reduce((a, b) => Math.abs(b.offsetLeft + b.offsetWidth / 2 - mid) < Math.abs(a.offsetLeft + a.offsetWidth / 2 - mid) ? b : a), wide = clamp(near.offsetWidth * .72, 26, 64);
    const rise = Math.min(h * .3, 17) * (1 - .55 * clamp(stretch * 1.6, 0, 1)), d = LG.swell(w, h, mid, rise, wide * (1 + .35 * clamp(stretch, 0, 1)));
    for (const l of lines) l.setAttribute('d', d);
    for (const b of all) b.style.translate = `0 ${(-rise * .5 * (1 - between(0, wide, Math.abs(b.offsetLeft + b.offsetWidth / 2 - mid)))).toFixed(2)}px`;
  });
}

const CHOSEN = '[aria-pressed=true],[aria-selected=true],[aria-checked=true],[aria-current]:not([aria-current=false])';
/** A row of buttons with one chosen. The app keeps its own click handlers and aria state; the lens follows them. */
function track(host, opts = {}) {
  if (host.lgTrack) return host.lgTrack;
  pane(host); host.classList.add('lg-track');
  const lens = host.lgTrack = new Lens(host, opts), items = () => [...host.querySelectorAll('button,[role=tab],[role=radio],a[href]')].filter(b => b.offsetWidth);
  const boxOf = b => ({ x: b.offsetLeft, y: b.offsetTop, w: b.offsetWidth, h: b.offsetHeight }), chosen = () => host.querySelector(CHOSEN);
  const settle = jump => { const on = chosen(); lens.to(on && on.offsetWidth ? boxOf(on) : { w: 0 }, { jump }); };
  const nearest = x => items().reduce((a, b) => Math.abs(b.offsetLeft + b.offsetWidth / 2 - x) < Math.abs(a.offsetLeft + a.offsetWidth / 2 - x) ? b : a);
  new MutationObserver(list => { if (list.some(m => m.type === 'attributes' || [...m.addedNodes, ...m.removedNodes].some(n => !n.classList?.contains('lg-pane') && !n.classList?.contains('lg-pill') && !n.classList?.contains('lg-fx')))) { for (const e of [lens.pill, lens.glass.el]) if (!e.isConnected) host.append(e); if (!grab) settle(); } })
    .observe(host, { subtree: true, childList: true, attributes: true, attributeFilter: ['aria-pressed', 'aria-selected', 'aria-checked', 'aria-current', 'hidden'] });
  const fit = host.lgFit; host.lgFit = () => { fit(); settle(true); }; if (host.hasAttribute('data-lg-ring')) ring(host, lens, items); if (host.hasAttribute('data-lg-neon')) (host.dataset.lgNeon === 'wave' ? wave : tube)(host, lens, items); settle(true);
  let grab = null, timer = 0;
  const at = e => { const r = host.getBoundingClientRect(); return (e.clientX - r.left) * host.offsetWidth / r.width - host.clientLeft; };
  host.addEventListener('pointerdown', e => {
    host.classList.remove('lg-keys');
    const b = e.target.closest('button,[role=tab],[role=radio],a[href]'); if (e.button || !b || b.disabled || !lens.box?.w) return;
    clearTimeout(timer); grab = { x: at(e), from: chosen(), drag: false, id: e.pointerId }; lens.hold(true); lens.to(boxOf(b));
  });
  addEventListener('pointermove', e => {
    if (!grab || e.pointerId !== grab.id) return; const x = at(e);
    if (!grab.drag && Math.abs(x - grab.x) < 4) return;
    grab.drag = lens.dragged = true; const n = nearest(x), all = items(), a = all[0], z = all[all.length - 1], mid = clamp(x, a.offsetLeft + a.offsetWidth / 2, z.offsetLeft + z.offsetWidth / 2);
    lens.to({ ...boxOf(n), x: mid - n.offsetWidth / 2 });
  });
  const drop = e => {
    if (!grab || e.pointerId !== grab.id) return; const was = grab; grab = null;
    if (was.drag && e.type === 'pointerup') {      // a drag ends on a stop: click it, and swallow the browser's own click
      const stop = c => { if (c.isTrusted) { c.stopPropagation(); c.preventDefault(); } }; addEventListener('click', stop, true); setTimeout(() => removeEventListener('click', stop, true), 60);
      const n = nearest(at(e)); if (n !== was.from) n.click();
    }
    lens.dragged = false; setTimeout(settle, 30); timer = setTimeout(() => lens.hold(false), was.drag ? 140 : lens.slow ? 620 : 240);
  };
  addEventListener('pointerup', drop); addEventListener('pointercancel', drop);
  const role = host.getAttribute('role'), acts = role === 'tablist' || role === 'radiogroup';
  const rove = () => { if (!acts) return; const on = chosen() || items()[0]; for (const b of items()) b.tabIndex = b === on ? 0 : -1; };
  rove(); if (acts) new MutationObserver(rove).observe(host, { subtree: true, attributes: true, attributeFilter: ['aria-selected', 'aria-checked'] });
  host.addEventListener('keydown', e => {
    const all = items(), i = all.indexOf(D.activeElement), step = { ArrowRight: 1, ArrowDown: 1, ArrowLeft: -1, ArrowUp: -1 }[e.key]; if (i < 0) return;
    const next = step ? all[(i + step + all.length) % all.length] : e.key === 'Home' ? all[0] : e.key === 'End' ? all[all.length - 1] : null;
    if (!next) return; e.preventDefault(); host.classList.add('lg-keys'); next.focus(); if (acts) next.click();
  });
  return lens;
}

const wrap = (input, cls) => { const w = make('span', cls); input.before(w); w.append(input); const sync = () => { w.hidden = input.hidden; w.classList.toggle('lg-off', input.matches(':disabled')); }; sync(); new MutationObserver(sync).observe(input, { attributes: true, attributeFilter: ['hidden', 'disabled'] }); return w; };
// `el.value = x` from the app fires no event. Listen on the element itself.
function onSet(el, prop, then) { const d = Object.getOwnPropertyDescriptor(Object.getPrototypeOf(el), prop); Object.defineProperty(el, prop, { configurable: true, enumerable: true, get() { return d.get.call(this); }, set(v) { d.set.call(this, v); then(); } }); }

/** Dresses an <input type=range>. The real input stays on top, invisible, and keeps keyboard, events and accessibility. */
function slider(input) {
  if (input.lgDone) return; input.lgDone = true;
  const w = wrap(input, 'lg-range'), rail = make('span', 'lg-rail lg-live', w), fill = make('span', 'lg-rail lg-done lg-live', w), lens = new Lens(w, { grow: [22, 16] });
  const K = 38, T = 24, box = () => { const lo = +(input.min || 0), hi = +(input.max || 100), p = hi > lo ? (input.value - lo) / (hi - lo) : 0; return { x: (w.offsetWidth - K) * p, y: (w.offsetHeight - T) / 2, w: w.offsetWidth ? K : 0, h: T }; };
  lens.followers.push(({ mid }) => { fill.style.width = mid + 'px'; });
  const sync = jump => lens.to(box(), { jump: jump === true });
  input.addEventListener('input', sync); input.addEventListener('change', sync); onSet(input, 'value', sync); input.form?.addEventListener('reset', () => setTimeout(sync));
  input.addEventListener('pointerdown', () => { if (!input.disabled) lens.hold(true); }); for (const t of ['pointerup', 'pointercancel']) addEventListener(t, () => lens.hold(false));
  w.lgFit = () => sync(true); sizes.observe(w); sync(true); return lens;
}
/** Dresses an <input type=checkbox> or a button[role=switch]. */
function toggle(input) {
  if (input.lgDone) return; input.lgDone = true;
  const w = wrap(input, 'lg-switch'), rail = make('span', 'lg-rail lg-live', w), lens = new Lens(w, { grow: [12, 10] }), K = 32, T = 24, G = 3;
  const isOn = () => 'checked' in input ? input.checked : input.getAttribute('aria-checked') === 'true';
  const at = f => ({ x: G + (w.offsetWidth - K - G * 2) * f, y: (w.offsetHeight - T) / 2, w: w.offsetWidth ? K : 0, h: T });
  const sync = jump => { w.classList.toggle('lg-on', isOn()); lens.to(at(+isOn()), { jump: jump === true }); };
  input.addEventListener('change', sync); if ('checked' in input) onSet(input, 'checked', sync); else new MutationObserver(sync).observe(input, { attributes: true, attributeFilter: ['aria-checked'] });
  input.form?.addEventListener('reset', () => setTimeout(sync));
  let grab = null;
  input.addEventListener('pointerdown', e => { if (e.button || input.disabled) return; grab = { x: e.clientX, on: +isOn(), id: e.pointerId }; lens.hold(true); });
  addEventListener('pointermove', e => { if (!grab || e.pointerId !== grab.id) return; const d = e.clientX - grab.x; if (Math.abs(d) > 4) grab.drag = true; if (grab.drag) { grab.f = clamp(grab.on + d / (w.offsetWidth - K - G * 2), 0, 1); lens.to(at(grab.f)); } });
  const drop = e => {
    if (!grab || e.pointerId !== grab.id) return; const g = grab; grab = null;
    if (g.drag) { const stop = c => { if (c.isTrusted) { c.stopPropagation(); c.preventDefault(); } }; addEventListener('click', stop, true); setTimeout(() => removeEventListener('click', stop, true), 60); if (e.type === 'pointerup' && (g.f > .5) !== isOn()) input.click(); else sync(); }
    setTimeout(() => lens.hold(false), g.drag ? 120 : 260);
  };
  addEventListener('pointerup', drop); addEventListener('pointercancel', drop);
  w.lgFit = () => sync(true); sizes.observe(w); sync(true); return lens;
}

/* ---------- drop-down menus ---------- */
let open = null;                                   // one menu at a time
// A menu opened from the keyboard under a resting pointer gets a pointermove although nothing moved. Only a real move may take the highlight.
let px, py, moved = false;
for (const t of ['pointermove', 'pointerdown']) addEventListener(t, e => { moved = px !== undefined && (e.clientX !== px || e.clientY !== py); px = e.clientX; py = e.clientY; }, { capture: true, passive: true });
class Menu {
  /** @param trigger a button
      @param o.items () => [{ label, value, chosen, disabled, group, separator, icon }]
      @param o.pick (item, index) => void
      @param o.list true for a list of values (combobox + listbox), false for actions (menu) */
  constructor(trigger, o) {
    this.t = trigger; this.o = o; this.id = 'lgm' + ++serial; this.i = -1; this.typed = '';
    trigger.setAttribute('aria-haspopup', o.list ? 'listbox' : 'menu'); trigger.setAttribute('aria-expanded', 'false'); if (o.list) trigger.setAttribute('role', 'combobox');
    trigger.addEventListener('pointerdown', e => { if (e.button || trigger.disabled) return; if (open === this) { this.shut = true; this.close(); return; } this.shut = false; e.preventDefault(); trigger.classList.add('lg-quiet'); trigger.focus({ preventScroll: true }); this.open(); this.pressed = [e.clientX, e.clientY, performance.now()]; });
    trigger.addEventListener('click', e => { if (e.detail === 0 && open !== this && !this.shut) this.open(true); this.shut = false; });   // assistive technology clicks without a pointer
    trigger.addEventListener('keydown', e => { trigger.classList.remove('lg-quiet'); this.key(e); }); trigger.addEventListener('blur', () => { trigger.classList.remove('lg-quiet'); if (open === this) this.close(); });
  }
  fill() {
    const items = this.items = this.o.items(); let group;
    this.list.querySelectorAll('.lg-row,.lg-group,.lg-line').forEach(e => e.remove());
    this.rows = items.map((it, n) => {
      if (it.group && it.group !== group) { const g = make('div', 'lg-group', this.list); g.textContent = group = it.group; g.setAttribute('role', 'presentation'); }
      if (it.separator) make('div', 'lg-line', this.list).setAttribute('role', 'separator');
      const r = make('div', 'lg-row', this.list); r.id = this.id + '-' + n; if (it.icon) { const i = make('span', 'lg-icon', r); i.innerHTML = it.icon; i.setAttribute('aria-hidden', 'true'); } make('span', '', r).textContent = it.label;
      r.setAttribute('role', this.o.list ? 'option' : 'menuitem'); if (this.o.list) r.setAttribute('aria-selected', !!it.chosen); if (it.disabled) r.setAttribute('aria-disabled', 'true');
      r.addEventListener('pointermove', () => { if (moved && !it.disabled && this.i !== n) this.aim(n, { quiet: true }); });
      return r;
    });
  }
  open(keys, end) {
    if (open === this) return; open?.close(); open = this;
    const p = this.panel = make('div', 'lg-menu'); for (const c of this.o.cls?.split(' ') || []) p.classList.add(c);
    (this.t.closest('dialog[open]') || D.body).append(p);
    const list = this.list = make('div', 'lg-list', p); list.id = this.id; list.setAttribute('role', this.o.list ? 'listbox' : 'menu'); list.setAttribute('aria-label', this.o.label?.() || this.t.getAttribute('aria-label') || this.t.textContent.trim());
    this.mark = make('span', 'lg-mark', list); this.fill();
    this.t.setAttribute('aria-expanded', 'true'); this.t.setAttribute('aria-controls', this.id);
    this.sit(); this.glass = pane(p);
    const chosen = this.items.findIndex(i => i.chosen && !i.disabled);
    if (chosen >= 0) this.aim(chosen, { jump: true }); else if (keys) this.aim(end ? this.items.length - 1 : 0, { jump: true, way: end ? -1 : 1 });
    // A bead at the button grows into the pane; the words come into focus last.
    const s = this.s = spring(0, .002, 'open'), box = this.box, from = this.t.getBoundingClientRect(), k = Math.min(from.width / box.width, 1), kh = Math.min(from.height / box.height, 1);
    p.style.transformOrigin = `${clamp(from.left + from.width / 2 - box.left, 0, box.width)}px ${this.up ? '100%' : '0'}`;
    this.anim = { springs: [s], draw: () => { p.style.transform = s.at === 1 ? '' : `scale(${mix(k, 1, s.at)},${mix(kh * .7, 1, s.at)})`; list.style.opacity = clamp((s.at - .45) / .5, 0, 1); if (!s.to && s.at < .04) { p.remove(); this.glass.remove(); moving.delete(this.anim); } } };
    if (calm()) { s.at = s.to = 1; this.anim.draw(); } else { s.to = 1; this.anim.draw(); run(this.anim); }
    this.anim.rest = () => { if (s.to && this.glass.stale) this.glass.look(); };
    this.off = new AbortController(); const on = (t, f, c = true) => addEventListener(t, f, { capture: c, signal: this.off.signal });
    on('pointerdown', e => { if (!p.contains(e.target) && !this.t.contains(e.target)) this.close(); });
    p.addEventListener('pointerdown', e => e.preventDefault());                                       // keep focus on the trigger
    on('pointermove', e => { const r = this.pressed && this.rowAt(e); if (r >= 0 && this.i !== r) this.aim(r, { quiet: true }); });
    on('pointerup', e => {                         // press, drag to a row and let go works too, as in a Mac menu
      const n = this.rowAt(e), q = this.pressed; this.pressed = null;
      if (n >= 0 && !(q && performance.now() - q[2] < 350 && Math.hypot(e.clientX - q[0], e.clientY - q[1]) < 5)) this.choose(n);
    });
    on('scroll', e => { if (!p.contains(e.target)) this.close(); }); on('resize', () => this.close()); on('blur', e => { if (e.target === window) this.close(); });
  }
  rowAt(e) { const r = this.panel.getBoundingClientRect(); if (e.clientX < r.left || e.clientX > r.right || e.clientY < r.top || e.clientY > r.bottom) return -1; return this.rows.findIndex((x, n) => { const b = x.getBoundingClientRect(); return !this.items[n].disabled && e.clientY >= b.top && e.clientY < b.bottom; }); }
  sit() {                                          // under the button, or above it when there is more room there
    const p = this.panel, t = this.t.getBoundingClientRect(), gap = 6, edge = 8; p.style.minWidth = Math.ceil(t.width) + 'px';
    const below = innerHeight - t.bottom - gap - edge, above = t.top - gap - edge, need = p.offsetHeight; this.up = need > below && above > below;
    p.style.maxHeight = Math.max(this.up ? above : below, 90) + 'px'; const w = p.offsetWidth, h = p.offsetHeight;
    p.style.left = clamp(this.o.align === 'end' ? t.right - w : t.left, edge, Math.max(innerWidth - w - edge, edge)) + 'px'; p.style.top = (this.up ? t.top - gap - h : t.bottom + gap) + 'px';
    this.box = p.getBoundingClientRect();
  }
  aim(n, { jump, quiet, way = 1 } = {}) {
    const N = this.items.length; for (let k = 0; k < N && this.items[n]?.disabled; k++) n = (n + way + N) % N; if (!this.items[n] || this.items[n].disabled) return;
    this.rows[this.i]?.classList.remove('lg-aim'); this.i = n; const r = this.rows[n]; r.classList.add('lg-aim'); this.t.setAttribute('aria-activedescendant', r.id);
    if (!quiet) r.scrollIntoView({ block: 'nearest' });
    // The highlight is a drop as well: its two edges travel on their own springs.
    const top = r.offsetTop, bottom = top + r.offsetHeight, m = this.hl ||= { springs: [spring(top, .05, 'lead'), spring(bottom, .05, 'trail'), spring(0, .01, 'press')], draw: () => { const [a, b, o] = m.springs; this.mark.style.cssText = `transform:translateY(${a.at}px);height:${Math.max(b.at - a.at, 4)}px;opacity:${clamp(o.at, 0, 1)}`; } };
    const [a, b, o] = m.springs, down = top >= a.to; if (jump || !o.to) { a.at = top; b.at = bottom; a.v = b.v = 0; } a.kind = down ? 'trail' : 'lead'; b.kind = down ? 'lead' : 'trail'; a.to = top; b.to = bottom; o.to = 1; if (jump) o.at = 1; m.draw(); run(m);
  }
  choose(n) { const it = this.items[n]; if (!it || it.disabled) return; this.close(); this.o.pick(it, n); }
  close() {
    if (open !== this) return; open = null; this.off.abort(); this.pressed = null; this.i = -1; this.hl = null; this.t.setAttribute('aria-expanded', 'false'); this.t.removeAttribute('aria-activedescendant'); this.t.removeAttribute('aria-controls');
    const p = this.panel; p.classList.add('lg-leaving'); if (calm()) { p.remove(); this.glass.remove(); return; } this.s.to = 0; this.s.kind = 'lead'; run(this.anim);
  }
  key(e) {
    const on = open === this, k = e.key, N = on ? this.items.length : 0; if (e.ctrlKey || e.metaKey) return; let used = true;
    if (k.length === 1 && k !== ' ' || k === ' ' && this.typed) {                                       // type-ahead; the same letter again steps through
      if (!on) this.open(); clearTimeout(this.timer); this.timer = setTimeout(() => this.typed = '', 700); this.typed += k.toLowerCase();
      const same = [...this.typed].every(c => c === this.typed[0]), q = same ? this.typed[0] : this.typed, from = same ? this.i + 1 : Math.max(this.i, 0), M = this.items.length;
      for (let j = 0; j < M; j++) { const n = (from + j) % M; if (!this.items[n].disabled && this.items[n].label.trim().toLowerCase().startsWith(q)) { this.aim(n); break; } }
    }
    else if (!on) { if (k === 'ArrowDown' || k === 'Enter' || k === ' ') this.open(true); else if (k === 'ArrowUp') this.open(true, true); else used = false; }
    else if (k === 'ArrowUp' && e.altKey) this.choose(this.i);
    else if (k === 'ArrowDown') this.aim(this.o.list ? Math.min(this.i + 1, N - 1) : (this.i + 1) % N); else if (k === 'ArrowUp') this.aim(this.o.list ? Math.max(this.i - 1, 0) : (Math.max(this.i, 0) - 1 + N) % N, { way: -1 });
    else if (k === 'Home' || k === 'PageUp') this.aim(0); else if (k === 'End' || k === 'PageDown') this.aim(N - 1, { way: -1 });
    else if (k === 'Enter' || k === ' ') this.i >= 0 ? this.choose(this.i) : this.close();
    else if (k === 'Escape') this.close(); else if (k === 'Tab') { used = false; this.o.list && this.i >= 0 ? this.choose(this.i) : this.close(); } else used = false;
    if (used) { e.preventDefault(); e.stopPropagation(); }
  }
}
/** Gives a button a menu of actions: items = [{ label, action, icon, disabled, separator }] or a function returning them. */
function menu(trigger, items, o = {}) { button(trigger); return trigger.lgMenu ||= new Menu(trigger, { ...o, items: () => (typeof items === 'function' ? items() : items), pick: it => it.action?.(it) }); }

/** Dresses a <select>. It stays in the document with its id, value, options and events; a glass button stands in for it. */
function select(sel) {
  if (sel.lgMenu) return sel.lgMenu;
  const b = make('button', 'lg-select'); b.type = 'button'; const text = make('span', 'lg-value', b); b.insertAdjacentHTML('beforeend', '<svg class="lg-chevron" viewBox="0 0 10 14" aria-hidden="true"><path d="M2 5l3-3 3 3M2 9l3 3 3-3"/></svg>');
  sel.after(b); sel.classList.add('lg-native'); sel.tabIndex = -1; sel.setAttribute('aria-hidden', 'true');
  const label = () => sel.getAttribute('aria-label') || [...sel.labels || []].map(l => l.textContent.trim()).join(' ') || sel.title || '';
  const m = sel.lgMenu = b.lgMenu = new Menu(b, { list: true, label,
    items: () => [...sel.options].filter(o => !o.hidden).map(o => ({ label: o.label, chosen: o.selected, disabled: o.disabled || o.parentNode.disabled, group: o.parentNode.label, option: o })),
    pick: it => { if (sel.selectedOptions[0] === it.option) return; it.option.selected = true; sync(); for (const t of ['input', 'change']) sel.dispatchEvent(new Event(t, { bubbles: true })); } });
  const sync = () => { const now = sel.selectedOptions[0]?.label ?? ''; if (text.textContent !== now) text.textContent = now; if (label()) b.setAttribute('aria-label', label()); b.disabled = sel.matches(':disabled'); b.hidden = sel.hidden; };
  onSet(sel, 'value', sync); onSet(sel, 'selectedIndex', sync); sel.addEventListener('change', sync); sel.addEventListener('focus', () => b.focus()); sel.form?.addEventListener('reset', () => setTimeout(sync));
  new MutationObserver(() => { sync(); if (open === m) { const at = m.i; m.fill(); if (at >= 0) m.aim(Math.min(at, m.items.length - 1), { quiet: true }); } }).observe(sel, { childList: true, subtree: true, characterData: true, attributes: true, attributeFilter: ['disabled', 'hidden', 'label', 'selected', 'aria-label'] });
  sync(); button(b); return m;
}

/* ---------- start ---------- */
const KINDS = { pane, button, track, slider, toggle, select };
/** Dresses everything under `scope` that carries data-lg="pane|button|track|slider|toggle|select". Safe to call again. */
function start(scope = D) { for (const el of scope.querySelectorAll('[data-lg]')) KINDS[el.dataset.lg]?.(el); watch(); }
let watching = false;
function watch() {
  if (watching) return; watching = true; lamps();
  addEventListener('resize', refresh); addEventListener('scroll', e => { if (LG.engine !== 'copy') return; if (e.target !== D) return e.target.closest?.('.lg-menu') ? 0 : refresh(); scrolled(); }, { capture: true, passive: true });
  for (const q of [solidQ, contrastQ]) q.addEventListener('change', refresh);
  const all = () => { for (const l of lenses) l.host.isConnected ? l.hold(false) : lenses.delete(l); }; if (root.hasAttribute('data-lg-held')) all();
  new MutationObserver(list => { if (list.some(m => m.attributeName === 'data-lg-held')) all(); repaint(50); }).observe(root, { attributes: true });
  root.addEventListener('transitionrun', e => { if (e.target === root || e.target === D.body) repaint(1500); }); root.addEventListener('transitionend', e => { if (e.target === root || e.target === D.body) repaint(); });
  D.fonts?.ready.then(refresh);
  const ours = n => n.nodeType === 1 && (n.classList.contains('lg-pane') || n.classList.contains('lg-pill') || n.classList.contains('lg-fx') || n.classList.contains('lg-menu') || n.closest?.('.lg-menu,[data-lg-skip]'));
  let last = 0, timer = 0;
  new MutationObserver(list => {
    // A select that the app moves takes its glass along.
    for (const m of list) for (const n of m.addedNodes) if (n.nodeType === 1) for (const s of n.matches('select.lg-native') ? [n] : n.querySelectorAll?.('select.lg-native') || []) if (s.lgMenu && s.nextSibling !== s.lgMenu.t) s.after(s.lgMenu.t);
    if (LG.engine !== 'copy' || list.every(m => ours(m.target) || m.type === 'childList' && [...m.addedNodes, ...m.removedNodes].every(ours) && m.addedNodes.length + m.removedNodes.length)) return;
    clearTimeout(timer); timer = setTimeout(() => { last = performance.now(); refresh(); }, Math.max(0, 120 - (performance.now() - last)));
  }).observe(D.body, { childList: true, subtree: true, attributes: true, attributeFilter: ['hidden', 'class', 'open'] });
}
Object.assign(LG, { start, refresh, pane, button, track, slider, toggle, select, menu, Glass, Menu });
globalThis.LiquidGlass = LG;
})();
