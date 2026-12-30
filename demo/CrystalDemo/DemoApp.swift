import SwiftUI

@main struct DemoApp: App {
    var body: some Scene {
        WindowGroup { Demo() }
        #if os(macOS)
        .defaultSize(width: 420, height: 880)
        #endif
    }
}

/// Launch arguments, for screenshots: `-held YES` keeps lenses in their held state, `-page 1`, `-light YES`, `-frozen YES`,
/// `-pose 0.4` holds lenses part-way and `-lamp YES` lights the lamps.
struct Demo: View {
    @State private var page = UserDefaults.standard.integer(forKey: "page")
    @State private var isDark = !UserDefaults.standard.bool(forKey: "light")
    private let frozen = UserDefaults.standard.bool(forKey: "frozen")

    var body: some View {
        CrystalStage {
            TimelineView(.animation(paused: frozen)) { time in
                Rectangle().colorEffect(ShaderLibrary.silk(.boundingRect, .float(frozen ? 4 : time.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 5000)),
                                                           .float(isDark ? 1 : 0)))
            }
        } content: {
            VStack(spacing: 0) {
                switch page { case 0: Controls(isDark: $isDark); case 2: Night(isDark: $isDark); default: Pieces() }
                Spacer(minLength: 0)
                CrystalTabBar(selection: $page, tabs: [.init(0, "Controls", symbol: "slider.horizontal.3"), .init(1, "Pieces", symbol: "circle.hexagongrid.fill"),
                                                       .init(2, "Night", symbol: "moon.stars.fill"), .init(3, "Profile", symbol: "person.fill")])
            }
            .padding(20)
        }
        .preferredColorScheme(isDark ? .dark : .light)
        .environment(\.crystalHeld, UserDefaults.standard.bool(forKey: "held"))
        .environment(\.crystalPose, UserDefaults.standard.object(forKey: "pose") == nil ? nil : UserDefaults.standard.double(forKey: "pose"))
        .environment(\.crystalLampPose, UserDefaults.standard.bool(forKey: "lamp") ? CGPoint(x: 0.25, y: 0.3) : nil)
        .task { Snapshot.takeIfAsked() }
    }
}

/// `-snapshot /path.png` draws the page off screen, saves it and quits.
@MainActor private enum Snapshot {
    static func takeIfAsked() {
        #if os(macOS)
        guard let path = UserDefaults.standard.string(forKey: "snapshot") else { return }
        UserDefaults.standard.removeObject(forKey: "snapshot")
        let dark = !UserDefaults.standard.bool(forKey: "light")
        let renderer = ImageRenderer(content: Demo().frame(width: 402, height: 874).environment(\.colorScheme, dark ? .dark : .light))
        renderer.scale = 3
        if let image = renderer.nsImage?.tiffRepresentation, let png = NSBitmapImageRep(data: image)?.representation(using: .png, properties: [:]) {
            try? png.write(to: URL(fileURLWithPath: path))
        }
        exit(0)
        #endif
    }
}

private struct Controls: View {
    @Binding var isDark: Bool
    @State private var mode = 1
    @State private var volume = 0.55
    @State private var wifi = true
    @State private var alarm = false
    @State private var sort = 0

    var body: some View {
        VStack(spacing: 30) {
            CrystalModePicker("Listening mode", selection: $mode, modes: [
                .init(0, "Transparency", symbol: "person.wave.2.fill"), .init(1, "Adaptive", symbol: "person.fill.checkmark"),
                .init(2, "Noise Cancellation", symbol: "person.crop.circle")])
                .padding(.horizontal, 38).padding(.vertical, 20)
                .crystalPane(.clear.with { $0.lift = 0.02 }, radius: 34, tint: .black.opacity(0.35))
                .environment(\.colorScheme, .dark)   // like Control Center
            CrystalSlider("Volume", value: $volume)
            HStack(spacing: 34) {
                CrystalToggle("Wi-Fi", isOn: $wifi).tint(.green)
                CrystalToggle("Alarm", isOn: $alarm).tint(.green)
                CrystalThemeToggle(isDark: $isDark)
            }
            HStack(spacing: 16) {
                Button("Explore now") {}.buttonStyle(.crystal)
                Button("Play") {}.buttonStyle(.crystal(.prism))
                Button { } label: { Image(systemName: "plus") }.buttonStyle(.crystal(.lens.with { $0.zoom = 1 }, circle: true)).accessibilityLabel("Add")
            }
            CrystalMenu("Sort by", selection: $sort, options: [.init(0, "Newest first", symbol: "clock"), .init(1, "Most played", symbol: "play"),
                                                               .init(2, "By artist", symbol: "music.microphone"), .init(3, "By length", symbol: "ruler")])
        }
        .padding(.top, 20)
    }
}

private struct Pieces: View {
    @State private var tab = 0
    @State private var isShown = true
    @State private var split = UserDefaults.standard.double(forKey: "split")
    @State private var level = 0.4

    var body: some View {
        VStack(spacing: 24) {
            CrystalOrb(level: level).frame(width: 150).onTapGesture { level = level > 0.5 ? 0.1 : 0.9 }
            Image(systemName: "music.note").font(.system(size: 64, weight: .bold)).crystalPrism(split)
                .frame(width: 120, height: 120).crystalPane(.prism, radius: 30)
                .onTapGesture { split = 1; withAnimation(.spring(response: 0.9, dampingFraction: 0.6)) { split = 0 } }
            CrystalReveal(isShown: isShown) { Text("Liquid glass").font(.title2.weight(.semibold)).padding(.horizontal, 44).padding(.vertical, 20) }
            Button(isShown ? "Hide" : "Show") { isShown.toggle() }.buttonStyle(.crystal)
            let tabs: [CrystalTabBar<Int>.Tab] = [.init(0, "Home", symbol: "house"), .init(1, "Explore", symbol: "safari"), .init(2, "Likes", symbol: "heart"), .init(3, "Profile", symbol: "person")]
            CrystalTabBar(selection: $tab, tabs: tabs, style: .name)
            CrystalTabBar(selection: $tab, tabs: tabs, style: .bead)
        }
    }
}

/// The eclipse with and without its ring, neon, and light that follows the pointer.
private struct Night: View {
    @Binding var isDark: Bool
    @State private var tab = 0
    private let mint = Color(red: 0.33, green: 0.94, blue: 0.74)

    var body: some View {
        VStack(spacing: 34) {
            HStack(spacing: 28) {
                VStack { CrystalThemeToggle(isDark: $isDark); Text("With the ring") }
                VStack { CrystalThemeToggle(isDark: $isDark, style: .plain); Text("Without") }
            }
            .font(.caption)
            let tabs: [CrystalTabBar<Int>.Tab] = [.init(0, "Home", symbol: "house"), .init(1, "Explore", symbol: "safari"), .init(2, "Likes", symbol: "heart"), .init(3, "Profile", symbol: "person")]
            CrystalTabBar(selection: $tab, tabs: tabs, style: .neon, tint: mint)
            CrystalTabBar(selection: $tab, tabs: tabs, style: .wave, tint: mint)
            Button("Explore") {}.buttonStyle(.crystal).crystalLamp()
            Text("Light pools under the pointer and catches the edges.").font(.callout).padding(24)
                .crystalPane(radius: 28).crystalLamp(radius: 28)
        }
        .padding(.top, 24)
    }
}
