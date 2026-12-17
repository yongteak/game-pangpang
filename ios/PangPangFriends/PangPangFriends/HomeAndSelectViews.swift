import AVKit
import SwiftUI

// MARK: - Native AirPlay Picker Button (AVRoutePickerView)
struct AirPlayButton: UIViewRepresentable {
    var onWillBeginPresenting: (() -> Void)? = nil

    func makeCoordinator() -> Coordinator {
        Coordinator(onWillBeginPresenting: onWillBeginPresenting)
    }

    func makeUIView(context: Context) -> AVRoutePickerView {
        let picker = AVRoutePickerView()
        picker.prioritizesVideoDevices = true
        picker.backgroundColor = .clear
        picker.tintColor = .clear
        picker.activeTintColor = .clear
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIView(_ uiView: AVRoutePickerView, context: Context) {
        context.coordinator.onWillBeginPresenting = onWillBeginPresenting
        uiView.delegate = context.coordinator
        uiView.tintColor = .clear
        uiView.activeTintColor = .clear
    }

    final class Coordinator: NSObject, AVRoutePickerViewDelegate {
        var onWillBeginPresenting: (() -> Void)?

        init(onWillBeginPresenting: (() -> Void)?) {
            self.onWillBeginPresenting = onWillBeginPresenting
        }

        func routePickerViewWillBeginPresentingRoutes(_ routePickerView: AVRoutePickerView) {
            onWillBeginPresenting?()
        }
    }
}

// MARK: - 1. Home Screen (1:1 Mockup + Smooth 1P/2P Slide + Rising Soap Bubbles)
struct HomeScreenView: View {
    @ObservedObject var settings: AppSettings
    let onStart: () -> Void
    let onOpenSettings: () -> Void

    @State private var floatUp = false
    @State private var momoBounce = false
    @State private var popoBounce = false

    var body: some View {
        GeometryReader { geo in
            let isCompactH = geo.size.height < 500
            let isCompactW = geo.size.width < 780

            ZStack {
                // Rich pastel cream-to-sky background matching mockup_01_home
                ZStack {
                    LinearGradient(
                        colors: [
                            Color(red: 1.0, green: 0.945, blue: 0.812),
                            Color(red: 1.0, green: 0.976, blue: 0.922),
                            Color(red: 0.780, green: 0.933, blue: 1.0),
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                    RadialGradient(
                        colors: [
                            Color(red: 0.60, green: 0.875, blue: 1.0).opacity(0.88),
                            Color(red: 0.60, green: 0.875, blue: 1.0).opacity(0.0),
                        ],
                        center: UnitPoint(x: 0.86, y: 0.14),
                        startRadius: 12,
                        endRadius: isCompactH ? 390 : 540
                    )
                }
                .ignoresSafeArea()

                // Soft iridescent floating soap bubbles and sparkles
                RisingBubblesView()

                // Hero stack centered cleanly without being pushed down by the top-right buttons
                VStack(spacing: isCompactH ? -8 : 0) {
                    Spacer(minLength: isCompactH ? 4 : 18)

                    // HD 3D Puffy Logo
                    BundleImage.swiftUIImage(named: "logo_pangpang")
                        .resizable()
                        .scaledToFit()
                        .frame(maxWidth: isCompactH ? 386 : 490, maxHeight: isCompactH ? 104 : 138)
                        .shadow(color: Color(red: 0.35, green: 0.22, blue: 0.10).opacity(0.18), radius: 10, y: 5)
                        .offset(y: floatUp ? -4 : 0)
                        .animation(.easeInOut(duration: 2.4).repeatForever(autoreverses: true), value: floatUp)

                    // Characters stage with silky 1P <-> 2P glide
                    let momoH: CGFloat = isCompactH ? (settings.players == 1 ? 236 : 222) : (settings.players == 1 ? 330 : 306)
                    let popoH: CGFloat = isCompactH ? 210 : 288
                    let spreadX: CGFloat = isCompactW ? 156 : (isCompactH ? 172 : 220)
                    ZStack(alignment: .bottom) {
                        // Soft contact shadows under both mascots
                        Ellipse()
                            .fill(
                                RadialGradient(
                                    colors: [Color(red: 0.22, green: 0.30, blue: 0.40).opacity(0.18), .clear],
                                    center: .center,
                                    startRadius: 2,
                                    endRadius: isCompactH ? 58 : 80
                                )
                            )
                            .frame(width: isCompactH ? 116 : 160, height: 18)
                            .offset(x: settings.players == 1 ? 0 : -spreadX, y: 4)
                            .animation(.easeOut(duration: 0.5), value: settings.players)

                        Ellipse()
                            .fill(
                                RadialGradient(
                                    colors: [Color(red: 0.22, green: 0.30, blue: 0.40).opacity(0.18), .clear],
                                    center: .center,
                                    startRadius: 2,
                                    endRadius: isCompactH ? 52 : 72
                                )
                            )
                            .frame(width: isCompactH ? 104 : 144, height: 16)
                            .offset(x: settings.players == 1 ? spreadX + 55 : spreadX, y: 4)
                            .opacity(settings.players == 1 ? 0 : 1)
                            .animation(.easeOut(duration: 0.45), value: settings.players)

                        // Momo (P1)
                        BundleImage.swiftUIImage(named: "momo")
                            .resizable()
                            .scaledToFit()
                            .frame(height: momoH)
                            .shadow(color: .black.opacity(0.13), radius: 12, y: 6)
                            .offset(
                                x: settings.players == 1 ? 0 : -spreadX,
                                y: (floatUp ? -5 : 0) + (momoBounce ? -14 : 0)
                            )
                            .animation(.easeOut(duration: 0.5), value: settings.players)
                            .animation(.easeInOut(duration: 2.0).repeatForever(autoreverses: true), value: floatUp)
                            .onTapGesture {
                                SoundEngine.shared.playPop(combo: 1)
                                withAnimation(.spring(response: 0.3, dampingFraction: 0.55)) { momoBounce = true }
                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.22) {
                                    withAnimation(.spring()) { momoBounce = false }
                                }
                            }

                        // Popo (P2)
                        BundleImage.swiftUIImage(named: "popo")
                            .resizable()
                            .scaledToFit()
                            .frame(height: popoH)
                            .shadow(color: .black.opacity(0.13), radius: 12, y: 6)
                            .offset(
                                x: settings.players == 1 ? spreadX + 55 : spreadX,
                                y: (floatUp ? 0 : -5) + (popoBounce ? -14 : 0)
                            )
                            .opacity(settings.players == 1 ? 0 : 1)
                            .scaleEffect(settings.players == 1 ? 0.85 : 1)
                            .animation(.easeOut(duration: 0.45), value: settings.players)
                            .animation(.easeInOut(duration: 2.2).repeatForever(autoreverses: true), value: floatUp)
                            .onTapGesture {
                                SoundEngine.shared.playPop(combo: 3)
                                withAnimation(.spring(response: 0.3, dampingFraction: 0.55)) { popoBounce = true }
                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.22) {
                                    withAnimation(.spring()) { popoBounce = false }
                                }
                            }

                        // Centered Floating 1P/2P Toggle & Tactile 3D Gold Start Button
                        VStack(spacing: 11) {
                            PlayerSegmentPill(players: $settings.players)
                                .scaleEffect(isCompactH ? 1.04 : 1.12)

                            Button(action: {
                                SoundEngine.shared.playClick()
                                onStart()
                            }) {
                                HStack(spacing: 9) {
                                    BundleImage.swiftUIImage(named: "ui_play")
                                        .resizable()
                                        .scaledToFit()
                                        .frame(width: 28, height: 28)
                                        .shadow(color: Color(red: 0.65, green: 0.32, blue: 0.0).opacity(0.45), radius: 2, y: 1)
                                    Text("시작!")
                                        .font(AppFont.swiftUIFont(size: isCompactH ? 28 : 31))
                                }
                                .foregroundStyle(.white)
                                .shadow(color: Color(red: 0.68, green: 0.35, blue: 0.0).opacity(0.72), radius: 0, y: 2)
                                .frame(minWidth: isCompactH ? 196 : 226, minHeight: isCompactH ? 54 : 62)
                                .background(
                                    ZStack {
                                        Capsule()
                                            .fill(Color(red: 0.835, green: 0.478, blue: 0.0))
                                            .offset(y: 5)
                                        Capsule()
                                            .fill(
                                                LinearGradient(
                                                    colors: [
                                                        Color(red: 1.0, green: 0.894, blue: 0.302),
                                                        Color(red: 1.0, green: 0.765, blue: 0.0),
                                                        Color(red: 1.0, green: 0.620, blue: 0.0),
                                                    ],
                                                    startPoint: .top,
                                                    endPoint: .bottom
                                                )
                                            )
                                    }
                                )
                                .overlay(
                                    Capsule()
                                        .stroke(
                                            LinearGradient(
                                                colors: [.white.opacity(0.92), .white.opacity(0.28)],
                                                startPoint: .top,
                                                endPoint: .bottom
                                            ),
                                            lineWidth: 2.2
                                        )
                                )
                                .shadow(color: Color(red: 0.90, green: 0.56, blue: 0.0).opacity(0.42), radius: 14, y: 9)
                            }
                            .buttonStyle(.plain)
                        }
                        .offset(y: isCompactH ? 8 : 12)
                    }
                    .frame(height: isCompactH ? 240 : 340)

                    Spacer(minLength: isCompactH ? 14 : 28)
                }

                // Top-right AirPlay and Settings frosted glass buttons overlaid independently
                HStack(spacing: 12) {
                    ZStack {
                        // Keep full opacity so SwiftUI's UIKitPlatformViewHost does not skip hit-testing;
                        // clear tints hide the default glyph while ui_tv draws above with hit-testing disabled.
                        AirPlayButton(onWillBeginPresenting: { SoundEngine.shared.playClick() })
                            .frame(width: 50, height: 50)
                        BundleImage.swiftUIImage(named: "ui_tv")
                            .resizable()
                            .scaledToFit()
                            .frame(width: 30, height: 30)
                            .allowsHitTesting(false)
                    }
                    .frame(width: 50, height: 50)
                    .background(.white.opacity(0.58), in: Circle())
                    .background(.ultraThinMaterial, in: Circle())
                    .overlay(Circle().stroke(.white.opacity(0.92), lineWidth: 1.8).allowsHitTesting(false))
                    .shadow(color: Color(red: 0.16, green: 0.30, blue: 0.48).opacity(0.14), radius: 10, y: 4)
                    .accessibilityLabel("TV 미러링")

                    Button(action: {
                        SoundEngine.shared.playClick()
                        onOpenSettings()
                    }) {
                        BundleImage.swiftUIImage(named: "ui_gear")
                            .resizable()
                            .scaledToFit()
                            .frame(width: 30, height: 30)
                            .frame(width: 50, height: 50)
                            .background(.white.opacity(0.58), in: Circle())
                            .background(.ultraThinMaterial, in: Circle())
                            .overlay(Circle().stroke(.white.opacity(0.92), lineWidth: 1.8))
                            .shadow(color: Color(red: 0.16, green: 0.30, blue: 0.48).opacity(0.14), radius: 10, y: 4)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.top, 12)
                .padding(.trailing, 20)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
            }
        }
        .onAppear { floatUp = true }
    }
}

private struct FourPointSparkle: Shape {
    func path(in rect: CGRect) -> Path {
        let cx = rect.midX, cy = rect.midY
        let rx = rect.width * 0.5, ry = rect.height * 0.5
        let irx = rx * 0.24, iry = ry * 0.24
        var p = Path()
        p.move(to: CGPoint(x: cx, y: cy - ry))
        p.addQuadCurve(to: CGPoint(x: cx + rx, y: cy), control: CGPoint(x: cx + irx, y: cy - iry))
        p.addQuadCurve(to: CGPoint(x: cx, y: cy + ry), control: CGPoint(x: cx + irx, y: cy + iry))
        p.addQuadCurve(to: CGPoint(x: cx - rx, y: cy), control: CGPoint(x: cx - irx, y: cy + iry))
        p.addQuadCurve(to: CGPoint(x: cx, y: cy - ry), control: CGPoint(x: cx - irx, y: cy - iry))
        p.closeSubpath()
        return p
    }
}

struct RisingBubblesView: View {
    @State private var animate = false
    @State private var twinkle = false
    // (size, xFrac, baseYFrac, driftY, duration) so luminous bubbles flank the mascots immediately on appear
    private let specs: [(CGFloat, CGFloat, CGFloat, CGFloat, Double)] = [
        (58, 0.14, 0.34, -22, 5.2),
        (34, 0.21, 0.64, 18, 4.4),
        (24, 0.25, 0.22, -16, 4.8),
        (46, 0.86, 0.42, -20, 5.6),
        (30, 0.78, 0.66, 16, 4.2),
        (22, 0.75, 0.26, -14, 4.6),
        (42, 0.10, 0.78, -18, 5.0),
    ]
    private let sparkles: [(CGFloat, CGFloat, CGFloat, Double)] = [
        (18, 0.24, 0.38, 0.0), (15, 0.76, 0.35, 0.9), (13, 0.17, 0.56, 1.5), (16, 0.83, 0.58, 0.5), (14, 0.72, 0.19, 1.8),
    ]

    var body: some View {
        GeometryReader { geo in
            ForEach(0..<specs.count, id: \.self) { i in
                let (sz, xFrac, yFrac, driftY, dur) = specs[i]
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [
                                .white.opacity(0.92),
                                Color(red: 0.62, green: 0.90, blue: 1.0).opacity(0.28),
                                Color(red: 1.0, green: 0.76, blue: 0.88).opacity(0.26),
                            ],
                            center: .topLeading,
                            startRadius: 2,
                            endRadius: sz
                        )
                    )
                    .overlay(Circle().stroke(.white.opacity(0.88), lineWidth: 1.5))
                    .shadow(color: Color(red: 0.45, green: 0.74, blue: 0.92).opacity(0.16), radius: 8, y: 3)
                    .frame(width: sz, height: sz)
                    .position(
                        x: geo.size.width * xFrac,
                        y: geo.size.height * yFrac + (animate ? driftY : -driftY * 0.5)
                    )
                    .animation(.easeInOut(duration: dur).repeatForever(autoreverses: true), value: animate)
            }
            ForEach(0..<sparkles.count, id: \.self) { i in
                let (sz, xFrac, yFrac, delay) = sparkles[i]
                FourPointSparkle()
                    .fill(Color.white)
                    .frame(width: sz, height: sz)
                    .shadow(color: Color(red: 0.95, green: 0.82, blue: 0.45).opacity(0.55), radius: 4)
                    .scaleEffect(twinkle ? 1.22 : 0.76)
                    .opacity(twinkle ? 0.98 : 0.45)
                    .position(x: geo.size.width * xFrac, y: geo.size.height * yFrac)
                    .animation(.easeInOut(duration: 2.6).repeatForever(autoreverses: true).delay(delay), value: twinkle)
            }
        }
        .allowsHitTesting(false)
        .onAppear {
            animate = true
            twinkle = true
        }
    }
}

// MARK: - Global Hand-Target Coordinate Preference (Enables Single-Hand Air Cursor across ALL buttons & modals!)
struct HandTargetBoundsKey: PreferenceKey {
    static var defaultValue: [String: CGRect] = [:]
    static func reduce(value: inout [String: CGRect], nextValue: () -> [String: CGRect]) {
        value.merge(nextValue(), uniquingKeysWith: { _, new in new })
    }
}

extension View {
    func handTarget(_ id: String, hovered: String?) -> some View {
        let isHovered = (hovered == id)
        return self
            .scaleEffect(isHovered ? 1.09 : 1.0)
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .stroke(Color(red: 0.13, green: 1.0, blue: 0.53), lineWidth: isHovered ? 4 : 0)
                    .shadow(color: isHovered ? Color.green.opacity(0.6) : .clear, radius: 10)
            )
            .animation(.easeOut(duration: 0.15), value: isHovered)
            .background(
                GeometryReader { g in
                    Color.clear.preference(key: HandTargetBoundsKey.self, value: [id: g.frame(in: .named("appRoot"))])
                }
            )
    }
}

struct PlayerSegmentPill: View {
    @Binding var players: Int
    var prefix: String = ""
    var hoveredTarget: String? = nil

    var body: some View {
        HStack(spacing: 4) {
            Button(action: {
                SoundEngine.shared.playClick()
                withAnimation(.easeOut(duration: 0.25)) { players = 1 }
            }) {
                HStack(spacing: 4) {
                    BundleImage.swiftUIImage(named: "momo_head")
                        .resizable().scaledToFit().frame(width: 18, height: 18)
                    Text("1인")
                }
                .font(AppFont.swiftUIFont(size: 16))
                .foregroundStyle(players == 1 ? .white : Color(red: 0.36, green: 0.41, blue: 0.49))
                .padding(.horizontal, 14)
                .padding(.vertical, 7)
                .background(
                    players == 1
                        ? AnyShapeStyle(LinearGradient(colors: [Color(red: 0.31, green: 0.84, blue: 0.79), Color(red: 0.23, green: 0.75, blue: 0.71)], startPoint: .topLeading, endPoint: .bottomTrailing))
                        : AnyShapeStyle(Color.clear),
                    in: Capsule()
                )
            }
            .handTarget(prefix.isEmpty ? "pill_1p" : "\(prefix)_1p", hovered: hoveredTarget)

            Button(action: {
                SoundEngine.shared.playClick()
                withAnimation(.easeOut(duration: 0.25)) { players = 2 }
            }) {
                HStack(spacing: 4) {
                    HStack(spacing: -5) {
                        BundleImage.swiftUIImage(named: "momo_head").resizable().scaledToFit().frame(width: 18, height: 18)
                        BundleImage.swiftUIImage(named: "popo_head").resizable().scaledToFit().frame(width: 18, height: 18)
                    }
                    Text("2인")
                }
                .font(AppFont.swiftUIFont(size: 16))
                .foregroundStyle(players == 2 ? .white : Color(red: 0.36, green: 0.41, blue: 0.49))
                .padding(.horizontal, 14)
                .padding(.vertical, 7)
                .background(
                    players == 2
                        ? AnyShapeStyle(LinearGradient(colors: [Color(red: 0.31, green: 0.84, blue: 0.79), Color(red: 0.23, green: 0.75, blue: 0.71)], startPoint: .topLeading, endPoint: .bottomTrailing))
                        : AnyShapeStyle(Color.clear),
                    in: Capsule()
                )
            }
            .handTarget(prefix.isEmpty ? "pill_2p" : "\(prefix)_2p", hovered: hoveredTarget)
        }
        .padding(4)
        .background(.white.opacity(0.95), in: Capsule())
        .shadow(color: .black.opacity(0.1), radius: 10, y: 4)
    }
}

// MARK: - Stage Select Local Target Bounds (Exact card & arrow geometry for 1:1 Air Cursor hit-testing!)
private struct SelectTargetBoundsKey: PreferenceKey {
    static var defaultValue: [String: CGRect] = [:]
    static func reduce(value: inout [String: CGRect], nextValue: () -> [String: CGRect]) {
        value.merge(nextValue(), uniquingKeysWith: { _, new in new })
    }
}

// MARK: - 2. Stage Select Screen (8-Game Horizontal 4-Card Carousel + Live Camera + Air Cursor!)
struct StageSelectView: View {
    @ObservedObject var settings: AppSettings
    @ObservedObject var camera: VisionCameraManager
    var hoveredGlobalTarget: String? = nil
    var modalActive: Bool = false
    let onBack: () -> Void
    let onSelectGame: (GameType) -> Void
    let onOpenSettings: () -> Void

    private let allGames = GameType.allCases
    private let visibleCount = 4
    private var maxOffset: Int { max(0, allGames.count - visibleCount) }

    @State private var floatCard = false
    @State private var featured: GameType = .fruit
    @State private var carouselOffset: Int = 0
    @State private var hoveredGame: GameType? = nil
    @State private var hoveredArrow: Int = 0 // -1 = left (<), 1 = right (>), 0 = none
    @State private var dwellProgress: CGFloat = 0
    @State private var dwellTickStep = 0
    @State private var arrowCooldown: CGFloat = 0
    @State private var entryCooldown: CGFloat = 0.75
    @State private var selectBounds: [String: CGRect] = [:]
    @State private var selectSize: CGSize = CGSize(width: 852, height: 393)
    @State private var airTimer: Timer?

    private var visibleGames: [GameType] {
        let start = max(0, min(maxOffset, carouselOffset))
        let end = min(allGames.count, start + visibleCount)
        return Array(allGames[start..<end])
    }

    var body: some View {
        GeometryReader { geo in
            let isLiveCamera = camera.isUsingCamera && !settings.devMode
            let isCompactH = geo.size.height < 500
            let isCompactW = geo.size.width < 780
            let cardArtH = min(210, max(112, geo.size.height * 0.32))
            let arrowSize: CGFloat = isCompactW ? 42 : 52

            ZStack {
                if isLiveCamera {
                    // Persistent CameraPreviewView is mounted in ContentView root so screen transitions never stutter!
                    Color(red: 0.06, green: 0.10, blue: 0.18)
                        .opacity(0.22)
                        .ignoresSafeArea()
                } else {
                    LinearGradient(
                        colors: [
                            Color(red: 0.698, green: 0.902, blue: 1.0),
                            Color(red: 0.914, green: 0.973, blue: 0.988),
                            Color(red: 0.996, green: 0.957, blue: 0.863),
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .ignoresSafeArea()
                }

                VStack(spacing: isCompactH ? 10 : 14) {
                    // Header bar with truly centered title (all buttons support Single-Hand Air Cursor + instant touch!)
                    ZStack {
                        HStack {
                            Button(action: { SoundEngine.shared.playClick(); onBack() }) {
                                Image(systemName: "chevron.left")
                                    .font(.system(size: 19, weight: .black))
                                    .foregroundStyle(Color(red: 0.15, green: 0.20, blue: 0.28))
                                    .frame(width: 46, height: 46)
                                    .background(.white.opacity(0.97), in: Circle())
                                    .shadow(color: .black.opacity(0.14), radius: 8, y: 3)
                            }
                            .handTarget("select_back", hovered: hoveredGlobalTarget)

                            Spacer()

                            HStack(spacing: 10) {
                                PlayerSegmentPill(players: $settings.players, prefix: "select", hoveredTarget: hoveredGlobalTarget)
                                Button(action: { SoundEngine.shared.playClick(); onOpenSettings() }) {
                                    BundleImage.swiftUIImage(named: "ui_gear")
                                        .resizable()
                                        .scaledToFit()
                                        .frame(width: 27, height: 27)
                                        .frame(width: 46, height: 46)
                                        .background(.white.opacity(0.97), in: Circle())
                                        .shadow(color: .black.opacity(0.14), radius: 8, y: 3)
                                }
                                .handTarget("select_settings", hovered: hoveredGlobalTarget)
                            }
                        }

                        if isLiveCamera {
                            Text("놀이 고르기")
                                .font(AppFont.swiftUIFont(size: isCompactH ? 26 : 30))
                                .foregroundStyle(Color(red: 0.137, green: 0.188, blue: 0.267))
                                .padding(.horizontal, 24)
                                .padding(.vertical, 6)
                                .background(.white.opacity(0.92), in: Capsule())
                                .shadow(color: .black.opacity(0.14), radius: 8, y: 3)
                        } else {
                            Text("놀이 고르기")
                                .font(AppFont.swiftUIFont(size: isCompactH ? 31 : 36))
                                .foregroundStyle(Color(red: 0.137, green: 0.188, blue: 0.267))
                                .shadow(color: .white.opacity(0.65), radius: 4, y: 1)
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 10)

                    Spacer(minLength: 4)

                    // Horizontal 4-Card Carousel with Chunky < > Arrows
                    HStack(spacing: isCompactW ? 6 : 12) {
                        // Left Arrow (<)
                        carouselArrowButton(direction: -1, enabled: carouselOffset > 0, diameter: arrowSize)

                        // 4 Visible Cards (equal width, chunky 3:4 proportions, dwell bar overlaid only on hover!)
                        HStack(spacing: isCompactW ? 9 : 14) {
                            ForEach(visibleGames) { game in
                                let isAirHover = hoveredGame == game
                                let isFeat = featured == game || isAirHover
                                let lvl = game.intensityLevel(quietMode: settings.quietMode)
                                Button(action: {
                                    SoundEngine.shared.playClick()
                                    featured = game
                                    onSelectGame(game)
                                }) {
                                    VStack(spacing: isCompactH ? 7 : 9) {
                                        Color.clear
                                            .frame(height: cardArtH)
                                            .overlay(
                                                BundleImage.swiftUIImage(named: game.cardImageName)
                                                    .resizable()
                                                    .scaledToFill()
                                            )
                                            .clipShape(RoundedRectangle(cornerRadius: 17, style: .continuous))

                                        Text(game.title)
                                            .font(AppFont.swiftUIFont(size: isCompactH ? 21 : 24))
                                            .foregroundStyle(Color(red: 0.122, green: 0.161, blue: 0.216))
                                            .lineLimit(1)
                                            .minimumScaleFactor(0.72)
                                            .padding(.top, 1)

                                        HStack(spacing: 4) {
                                            ForEach(0..<lvl, id: \.self) { _ in
                                                BundleImage.swiftUIImage(named: "ui_fire")
                                                    .resizable()
                                                    .scaledToFit()
                                                    .frame(width: isCompactH ? 17 : 19, height: isCompactH ? 17 : 19)
                                            }
                                            Text(game.intensityLabel(quietMode: settings.quietMode))
                                                .font(AppFont.swiftUIFont(size: isCompactH ? 15 : 16.5))
                                                .foregroundStyle(lvl == 1 ? Color(red: 0.14, green: 0.50, blue: 0.30) : lvl == 2 ? Color(red: 0.74, green: 0.37, blue: 0.05) : Color(red: 0.80, green: 0.20, blue: 0.25))
                                        }
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 4.5)
                                        .background(
                                            (lvl == 1 ? Color.green : lvl == 2 ? Color.orange : Color.red).opacity(0.14),
                                            in: Capsule()
                                        )
                                    }
                                    .padding(.top, isCompactH ? 8 : 10)
                                    .padding(.horizontal, isCompactH ? 8 : 10)
                                    .padding(.bottom, isCompactH ? 12 : 14)
                                    .frame(maxWidth: isCompactH ? 200 : 238)
                                    .background(Color.white.opacity(0.98), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                                    .overlay(alignment: .bottom) {
                                        if isAirHover {
                                            // 1.5초 드웰 프로그레스 바 (공중 원핸드 호버 시에만 카드 하단 안쪽에 오버레이)
                                            GeometryReader { bGeo in
                                                ZStack(alignment: .leading) {
                                                    Capsule().fill(Color.black.opacity(0.10))
                                                    Capsule()
                                                        .fill(LinearGradient(colors: [Color(red: 0.18, green: 0.90, blue: 0.52), Color(red: 1.0, green: 0.84, blue: 0.20)], startPoint: .leading, endPoint: .trailing))
                                                        .frame(width: bGeo.size.width * dwellProgress)
                                                }
                                            }
                                            .frame(height: 6)
                                            .padding(.horizontal, 14)
                                            .padding(.bottom, 5)
                                        }
                                    }
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 24, style: .continuous)
                                            .stroke(
                                                isFeat ? Color(red: 1.0, green: 0.835, blue: 0.188) : Color.white,
                                                lineWidth: isAirHover ? 5.5 : (isFeat ? 4.5 : 2.5)
                                            )
                                    )
                                    .shadow(
                                        color: isFeat
                                            ? Color(red: 1.0, green: 0.78, blue: 0.08).opacity(0.55)
                                            : Color(red: 0.12, green: 0.20, blue: 0.34).opacity(0.13),
                                        radius: isFeat ? 18 : 14,
                                        y: isFeat ? 8 : 6
                                    )
                                    .scaleEffect(isAirHover ? 1.07 : (isFeat ? 1.045 : 1.0))
                                    .offset(y: floatCard ? -4 : 0)
                                    .animation(.spring(response: 0.26, dampingFraction: 0.72), value: isAirHover)
                                    .animation(.spring(response: 0.28, dampingFraction: 0.78), value: isFeat)
                                }
                                .buttonStyle(.plain)
                                .zIndex(isAirHover ? 3 : (isFeat ? 2 : 1))
                                .background(
                                    GeometryReader { g in
                                        Color.clear.preference(
                                            key: SelectTargetBoundsKey.self,
                                            value: ["card_\(game.rawValue)": g.frame(in: .named("selectRoot"))]
                                        )
                                    }
                                )
                                .transition(.asymmetric(
                                    insertion: .opacity.combined(with: .scale(scale: 0.94)),
                                    removal: .opacity.combined(with: .scale(scale: 0.94))
                                ))
                            }
                        }
                        .animation(.spring(response: 0.34, dampingFraction: 0.82), value: carouselOffset)
                        .gesture(
                            DragGesture(minimumDistance: 28)
                                .onEnded { val in
                                    if val.translation.width < -32 && carouselOffset < maxOffset {
                                        slideCarousel(by: 1)
                                    } else if val.translation.width > 32 && carouselOffset > 0 {
                                        slideCarousel(by: -1)
                                    }
                                }
                        )

                        // Right Arrow (>)
                        carouselArrowButton(direction: 1, enabled: carouselOffset < maxOffset, diameter: arrowSize)
                    }
                    .padding(.horizontal, isCompactW ? 4 : 14)

                    // Pagination Dots (offsets 0...maxOffset)
                    HStack(spacing: 8) {
                        ForEach(0...maxOffset, id: \.self) { page in
                            Button(action: {
                                SoundEngine.shared.playClick()
                                withAnimation(.spring(response: 0.34, dampingFraction: 0.82)) {
                                    carouselOffset = page
                                    hoveredGame = nil
                                    dwellProgress = 0
                                }
                            }) {
                                Capsule()
                                    .fill(carouselOffset == page ? Color(red: 1.0, green: 0.82, blue: 0.16) : Color.white.opacity(0.82))
                                    .frame(width: carouselOffset == page ? 26 : 10, height: 10)
                                    .overlay(
                                        Capsule().stroke(Color.black.opacity(0.10), lineWidth: 1)
                                    )
                                    .shadow(color: .black.opacity(0.12), radius: 2, y: 1)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 5)
                    .padding(.horizontal, 14)
                    .background(Color.black.opacity(isLiveCamera ? 0.24 : 0.12), in: Capsule())

                    Spacer(minLength: 10)
                }

                // Single Dominant Hand Air Cursor + Dwell Ring Overlay (hidden when modal or top-bar global cursor is active)
                if camera.airCursor.active && camera.isUsingCamera && !settings.devMode && !modalActive && hoveredGlobalTarget == nil {
                    ZStack {
                        Circle()
                            .fill((hoveredArrow != 0 ? Color.yellow : Color.green).opacity(0.24))
                            .overlay(Circle().stroke(Color.white.opacity(0.85), lineWidth: 4))
                            .frame(width: 64, height: 64)
                        Circle()
                            .trim(from: 0, to: dwellProgress)
                            .stroke(
                                hoveredArrow != 0 ? Color(red: 1.0, green: 0.84, blue: 0.20) : Color(red: 0.13, green: 1.0, blue: 0.53),
                                style: StrokeStyle(lineWidth: 6, lineCap: .round)
                            )
                            .rotationEffect(.degrees(-90))
                            .frame(width: 64, height: 64)
                        if hoveredArrow == -1 || hoveredArrow == 1 {
                            Text(hoveredArrow == -1 ? "◀" : "▶")
                                .font(.system(size: 24, weight: .black))
                                .foregroundStyle(.white)
                        } else {
                            BundleImage.swiftUIImage(named: "ui_hand")
                                .resizable().scaledToFit().frame(width: 32, height: 32)
                                .shadow(color: .black.opacity(0.28), radius: 4, y: 2)
                        }
                    }
                    .shadow(color: (hoveredArrow != 0 ? Color.yellow : Color.green).opacity(0.65), radius: 12)
                    .position(x: camera.airCursor.x * geo.size.width, y: camera.airCursor.y * geo.size.height)
                    .allowsHitTesting(false)
                }
            }
            .coordinateSpace(name: "selectRoot")
            .onPreferenceChange(SelectTargetBoundsKey.self) { bounds in
                if bounds != selectBounds {
                    selectBounds = bounds
                }
            }
            .onAppear {
                floatCard = true
                selectSize = geo.size
                entryCooldown = 0.75
                camera.updateViewSize(geo.size)
                if !settings.devMode && !camera.isUsingCamera {
                    camera.start(expectedPlayers: settings.players, devMode: false)
                }
                startAirCursorLoop()
            }
            .onChange(of: geo.size) { _, newSize in
                selectSize = newSize
                camera.updateViewSize(newSize)
            }
            .onChange(of: modalActive) { _, isActive in
                if !isActive {
                    entryCooldown = 0.75
                    dwellProgress = 0
                    hoveredGame = nil
                    hoveredArrow = 0
                }
            }
            .onChange(of: settings.devMode) { _, isDev in
                if isDev {
                    camera.stopCamera()
                    camera.start(expectedPlayers: settings.players, devMode: true)
                } else {
                    camera.start(expectedPlayers: settings.players, devMode: false)
                }
            }
            .onDisappear {
                airTimer?.invalidate()
                airTimer = nil
            }
        }
    }

    @ViewBuilder
    private func carouselArrowButton(direction: Int, enabled: Bool, diameter: CGFloat = 52) -> some View {
        let isHovered = (hoveredArrow == direction) && enabled
        Button(action: {
            if enabled { slideCarousel(by: direction) }
        }) {
            ZStack {
                Circle()
                    .fill(enabled ? Color.white.opacity(0.95) : Color.white.opacity(0.45))
                    .frame(width: diameter, height: diameter)
                    .overlay(
                        Circle().stroke(isHovered ? Color(red: 1.0, green: 0.84, blue: 0.20) : Color.white, lineWidth: isHovered ? 4 : 2.5)
                    )
                    .shadow(color: isHovered ? Color.yellow.opacity(0.55) : .black.opacity(0.16), radius: 10, y: 4)

                if isHovered {
                    Circle()
                        .trim(from: 0, to: dwellProgress)
                        .stroke(Color(red: 0.13, green: 1.0, blue: 0.53), style: StrokeStyle(lineWidth: 5, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .frame(width: diameter + 6, height: diameter + 6)
                }

                Image(systemName: direction < 0 ? "chevron.left" : "chevron.right")
                    .font(.system(size: diameter * 0.42, weight: .black))
                    .foregroundStyle(enabled ? Color(red: 0.16, green: 0.22, blue: 0.30) : Color.gray.opacity(0.45))
            }
            .scaleEffect(isHovered ? 1.14 : 1.0)
            .animation(.spring(response: 0.22, dampingFraction: 0.7), value: isHovered)
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .background(
            GeometryReader { g in
                Color.clear.preference(
                    key: SelectTargetBoundsKey.self,
                    value: [direction < 0 ? "arrow_prev" : "arrow_next": g.frame(in: .named("selectRoot"))]
                )
            }
        )
    }

    private func slideCarousel(by delta: Int) {
        let next = max(0, min(maxOffset, carouselOffset + delta))
        guard next != carouselOffset else { return }
        SoundEngine.shared.playClick()
        withAnimation(.spring(response: 0.34, dampingFraction: 0.82)) {
            carouselOffset = next
            hoveredGame = nil
            dwellProgress = 0
            dwellTickStep = 0
        }
    }

    private func findNearestSelectTarget(pt: CGPoint, ids: [String], pad: CGFloat, currentId: String?) -> String? {
        var bestId: String? = nil
        var bestScore: CGFloat = .infinity
        for id in ids {
            guard let rect = selectBounds[id], rect.width >= 4, rect.height >= 4 else { continue }
            let insideExact = rect.contains(pt)
            let insidePad = rect.insetBy(dx: -pad, dy: -pad).contains(pt)
            guard insidePad else { continue }
            let nearX = max(rect.minX, min(pt.x, rect.maxX))
            let nearY = max(rect.minY, min(pt.y, rect.maxY))
            let edgeDist = hypot(pt.x - nearX, pt.y - nearY)
            let centerDist = hypot(pt.x - rect.midX, pt.y - rect.midY)
            let stickyBonus: CGFloat = (id == currentId) ? -10 : 0
            let score = (insideExact ? 0 : 1000) + edgeDist * 10 + centerDist * 0.08 + stickyBonus
            if score < bestScore {
                bestScore = score
                bestId = id
            }
        }
        return bestId
    }

    private func startAirCursorLoop() {
        airTimer?.invalidate()
        airTimer = Timer.scheduledTimer(withTimeInterval: 0.04, repeats: true) { _ in
            if arrowCooldown > 0 { arrowCooldown = max(0, arrowCooldown - 0.04) }
            if entryCooldown > 0 { entryCooldown = max(0, entryCooldown - 0.04) }

            guard camera.airCursor.active, camera.isUsingCamera, !settings.devMode, !modalActive, hoveredGlobalTarget == nil else {
                if dwellProgress > 0 { dwellProgress = max(0, dwellProgress - 0.08) }
                if dwellProgress <= 0 {
                    if hoveredGame != nil { hoveredGame = nil }
                    if hoveredArrow != 0 { hoveredArrow = 0 }
                    if dwellTickStep != 0 { dwellTickStep = 0 }
                }
                return
            }

            let pt = CGPoint(x: camera.airCursor.x * selectSize.width, y: camera.airCursor.y * selectSize.height)

            // 1) Check exact carousel arrow rects first (0.8s dwell with cooldown!)
            var arrowIds: [String] = []
            if carouselOffset > 0 { arrowIds.append("arrow_prev") }
            if carouselOffset < maxOffset { arrowIds.append("arrow_next") }
            let curArrowId = hoveredArrow == -1 ? "arrow_prev" : (hoveredArrow == 1 ? "arrow_next" : nil)

            if let hitArrow = findNearestSelectTarget(pt: pt, ids: arrowIds, pad: 20, currentId: curArrowId) {
                let dir = (hitArrow == "arrow_prev") ? -1 : 1
                hoveredGame = nil
                if hoveredArrow != dir {
                    hoveredArrow = dir
                    dwellProgress = 0
                    dwellTickStep = 0
                }
                if arrowCooldown <= 0 && entryCooldown <= 0 {
                    dwellProgress = min(1.0, dwellProgress + 0.04 / 0.8)
                    if dwellProgress >= 1.0 {
                        dwellProgress = 0
                        hoveredArrow = 0
                        arrowCooldown = 0.72
                        slideCarousel(by: dir)
                    }
                }
                return
            }

            // 2) Check exact visible card rects (nearest match, 1.5s dwell!)
            if hoveredArrow != 0 { hoveredArrow = 0 }
            let vis = visibleGames
            let cardIds = vis.map { "card_\($0.rawValue)" }
            let curCardId = hoveredGame.map { "card_\($0.rawValue)" }

            if let hitCardId = findNearestSelectTarget(pt: pt, ids: cardIds, pad: 10, currentId: curCardId),
               let target = vis.first(where: { "card_\($0.rawValue)" == hitCardId }) {
                if hoveredGame != target {
                    hoveredGame = target
                    dwellProgress = 0
                    dwellTickStep = 0
                }
                if entryCooldown <= 0 {
                    dwellProgress = min(1.0, dwellProgress + 0.04 / 1.5)
                    let step = Int(dwellProgress * 3)
                    if step > dwellTickStep && step < 3 {
                        dwellTickStep = step
                        SoundEngine.shared.playClick()
                    }
                    if dwellProgress >= 1.0 {
                        dwellProgress = 0
                        dwellTickStep = 0
                        airTimer?.invalidate()
                        SoundEngine.shared.playReadyOk()
                        featured = target
                        onSelectGame(target)
                    }
                }
            } else {
                if dwellProgress > 0 { dwellProgress = max(0, dwellProgress - 0.07) }
                if dwellProgress <= 0 {
                    if hoveredGame != nil { hoveredGame = nil }
                    if dwellTickStep != 0 { dwellTickStep = 0 }
                }
            }
        }
    }
}

// MARK: - 5. Minimal Parent Settings Modal (1:1 Mockup + Full Hand & Touch Support!)
struct SettingsModalView: View {
    @ObservedObject var settings: AppSettings
    var hoveredGlobalTarget: String? = nil
    let onClose: () -> Void

    private let trackColor = Color(red: 0.902, green: 0.922, blue: 0.945)

    var body: some View {
        ZStack {
            Rectangle()
                .fill(.ultraThinMaterial)
                .overlay(Color(red: 0.96, green: 0.985, blue: 1.0).opacity(0.42))
                .ignoresSafeArea()
                .onTapGesture { SoundEngine.shared.playClick(); onClose() }

            VStack(spacing: 0) {
                HStack {
                    Color.clear.frame(width: 40, height: 40)
                    Spacer()
                    Text("설정")
                        .font(AppFont.swiftUIFont(size: 28))
                        .foregroundStyle(Color(red: 0.09, green: 0.12, blue: 0.18))
                    Spacer()
                    Button(action: { SoundEngine.shared.playClick(); onClose() }) {
                        Image(systemName: "xmark")
                            .font(.system(size: 17, weight: .heavy))
                            .foregroundStyle(Color(red: 0.44, green: 0.49, blue: 0.56))
                            .frame(width: 40, height: 40)
                            .background(trackColor, in: Circle())
                    }
                    .handTarget("set_close", hovered: hoveredGlobalTarget)
                }
                .padding(.bottom, 6)

                // Row 1: Players (Hand + Touch)
                settingRow(asset: "momo_head", title: "플레이 인원") {
                    HStack(spacing: 4) {
                        pillOpt("1인", active: settings.players == 1, id: "set_1p", minWidth: 74) { settings.players = 1 }
                        pillOpt("2인", active: settings.players == 2, id: "set_2p", minWidth: 74) { settings.players = 2 }
                    }
                    .padding(4)
                    .background(trackColor, in: Capsule())
                }
                softDivider

                // Row 2: Quiet Mode (Hand + Touch)
                settingRow(asset: "ui_leaf", title: "층간소음 모드") {
                    togglePill(isOn: settings.quietMode, id: "set_quiet") { settings.quietMode.toggle() }
                }
                softDivider

                // Row 3: Play Speed (Hand + Touch)
                settingRow(asset: "ui_timer", title: "놀이 속도") {
                    HStack(spacing: 3) {
                        ForEach(PlaySpeed.allCases, id: \.rawValue) { sp in
                            pillOpt(sp.label, active: settings.speedRaw == sp.rawValue, id: "set_\(sp.rawValue)") {
                                settings.speedRaw = sp.rawValue
                            }
                        }
                    }
                    .padding(4)
                    .background(trackColor, in: Capsule())
                }
                softDivider

                // Row 4: Sound (Hand -/+ Volume)
                settingRow(asset: "ui_speaker", title: "소리") {
                    HStack(spacing: 10) {
                        Button(action: {
                            settings.volume = max(0, settings.volume - 0.2)
                            SoundEngine.shared.volume = Float(settings.volume)
                            SoundEngine.shared.playClick()
                        }) {
                            Text("−")
                                .font(.system(size: 20, weight: .black))
                                .foregroundStyle(Color(red: 0.18, green: 0.24, blue: 0.34))
                                .frame(width: 38, height: 38)
                                .background(trackColor, in: Circle())
                        }
                        .handTarget("set_vol_down", hovered: hoveredGlobalTarget)

                        Text("\(Int(round(settings.volume * 100)))%")
                            .font(AppFont.swiftUIFont(size: 17.5))
                            .foregroundStyle(Color(red: 0.12, green: 0.16, blue: 0.22))
                            .frame(width: 50)

                        Button(action: {
                            settings.volume = min(1, settings.volume + 0.2)
                            SoundEngine.shared.volume = Float(settings.volume)
                            SoundEngine.shared.playClick()
                        }) {
                            Text("+")
                                .font(.system(size: 20, weight: .black))
                                .foregroundStyle(Color(red: 0.18, green: 0.24, blue: 0.34))
                                .frame(width: 38, height: 38)
                                .background(trackColor, in: Circle())
                        }
                        .handTarget("set_vol_up", hovered: hoveredGlobalTarget)
                    }
                }
                #if DEBUG
                softDivider

                // Row 5: Developer Mode (touch only: the "debug_" id matches no air-cursor prefix, so a waving child can't flip it)
                settingRow(asset: "ui_gear", title: "개발자 모드 (터치 테스트)") {
                    togglePill(isOn: settings.devMode, id: "debug_dev") { settings.devMode.toggle() }
                }
                #endif
            }
            .padding(.horizontal, 26)
            .padding(.vertical, 14)
            .frame(maxWidth: 496)
            .background(Color.white, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
            .shadow(color: Color(red: 0.12, green: 0.22, blue: 0.36).opacity(0.16), radius: 32, y: 12)
        }
    }

    private var softDivider: some View {
        Rectangle()
            .fill(Color(red: 0.92, green: 0.935, blue: 0.96))
            .frame(height: 1)
    }

    private func pillOpt(_ title: String, active: Bool, id: String, minWidth: CGFloat? = nil, action: @escaping () -> Void) -> some View {
        Button(action: { SoundEngine.shared.playClick(); action() }) {
            Text(title)
                .font(AppFont.swiftUIFont(size: 16))
                .lineLimit(1)
                .minimumScaleFactor(0.85)
                .foregroundStyle(active ? .white : Color(red: 0.31, green: 0.37, blue: 0.46))
                .padding(.horizontal, 16)
                .padding(.vertical, 7.5)
                .frame(minWidth: minWidth)
                .background(active ? Color(red: 0.259, green: 0.753, blue: 0.863) : Color.clear, in: Capsule())
                .shadow(color: active ? Color(red: 0.259, green: 0.753, blue: 0.863).opacity(0.32) : .clear, radius: 6, y: 2)
        }
        .buttonStyle(.plain)
        .handTarget(id, hovered: hoveredGlobalTarget)
    }

    private func togglePill(isOn: Bool, id: String, action: @escaping () -> Void) -> some View {
        Button(action: { SoundEngine.shared.playClick(); action() }) {
            HStack(spacing: 6) {
                Circle()
                    .fill(.white)
                    .frame(width: 28, height: 28)
                    .shadow(color: .black.opacity(0.16), radius: 3, y: 1)
            }
            .frame(width: 62, height: 36, alignment: isOn ? .trailing : .leading)
            .padding(.horizontal, 4)
            .background(isOn ? Color(red: 0.204, green: 0.780, blue: 0.349) : Color(red: 0.84, green: 0.87, blue: 0.91), in: Capsule())
            .animation(.easeOut(duration: 0.18), value: isOn)
        }
        .buttonStyle(.plain)
        .handTarget(id, hovered: hoveredGlobalTarget)
    }

    private func settingRow<Content: View>(asset: String, title: String, @ViewBuilder trailing: () -> Content) -> some View {
        HStack {
            HStack(spacing: 12) {
                BundleImage.swiftUIImage(named: asset)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 26, height: 26)
                    .frame(width: 38, height: 38)
                    .background(trackColor, in: Circle())
                Text(title)
                    .font(AppFont.swiftUIFont(size: 18.5))
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                    .foregroundStyle(Color(red: 0.11, green: 0.145, blue: 0.20))
            }
            Spacer(minLength: 12)
            trailing()
        }
        .padding(.vertical, 7.5)
    }
}
