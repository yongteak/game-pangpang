import SpriteKit
import SwiftUI

struct ContentView: View {
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var settings = AppSettings()
    @StateObject private var camera = VisionCameraManager()

    @State private var screen: AppScreen = .home
    @State private var selectedGame: GameType = .fruit
    @State private var showSettings = false
    @State private var showPause = false
    @State private var pausedForLostPlayer = false
    @State private var cameraNoticeDismissed = false

    // Global Single-Hand Air Cursor state (works across Select top bar, Settings, Ready, Clear & Pause!)
    @State private var handTargets: [String: CGRect] = [:]
    @State private var hoveredGlobalTarget: String? = nil
    @State private var globalDwell: CGFloat = 0
    @State private var globalCooldown: CGFloat = 0
    @State private var globalAirTimer: Timer?
    @State private var rootSize: CGSize = CGSize(width: 852, height: 393)

    // Ready & Countdown state
    @State private var readyHold: [CGFloat] = [0, 0]
    @State private var countdownVal = 3
    @State private var countdownToken = 0
    @State private var readyTimer: Timer?

    // In-Game HUD state
    @State private var score = 0
    @State private var progressDone = 0
    @State private var progressTotal = 7
    @State private var calloutText = ""
    @State private var calloutVisible = false
    @State private var calloutWorkItem: DispatchWorkItem?
    @State private var clearSummary = ""
    @State private var poseSnapshots: [PoseSnapshotItem] = []

    // SpriteKit scene
    @State private var scene: KidsGameScene = {
        let s = KidsGameScene(size: CGSize(width: 852, height: 393))
        s.scaleMode = .resizeFill
        return s
    }()

    var body: some View {
        ZStack {
            // Single persistent live camera backdrop shared across Select -> Ready -> Countdown -> InGame -> Clear!
            // Eliminates AVCaptureVideoPreviewLayer teardown/recreation & RotationCoordinator main-thread stalls!
            if screen != .home {
                if camera.isUsingCamera && !settings.devMode {
                    CameraPreviewView(manager: camera)
                        .ignoresSafeArea()
                } else if screen != .select {
                    Color(red: 0.97, green: 0.98, blue: 0.99)
                        .ignoresSafeArea()
                }
            }

            if screen == .home {
                HomeScreenView(
                    settings: settings,
                    onStart: {
                        if !settings.devMode {
                            camera.start(expectedPlayers: settings.players, devMode: false)
                        }
                        screen = .select
                    },
                    onOpenSettings: { showSettings = true }
                )
            } else if screen == .select {
                StageSelectView(
                    settings: settings,
                    camera: camera,
                    hoveredGlobalTarget: hoveredGlobalTarget,
                    modalActive: showSettings || showPause,
                    onBack: {
                        camera.stopCamera()
                        screen = .home
                    },
                    onSelectGame: { game in
                        selectedGame = game
                        enterReadyScreen()
                    },
                    onOpenSettings: { showSettings = true }
                )
            } else {
                // SpriteKit + AR/HUD Overlays over the persistent CameraPreviewView
                GeometryReader { geo in
                    ZStack {
                        if screen == .inGame || screen == .clear {
                            SpriteView(scene: scene, options: [.allowsTransparency])
                                .ignoresSafeArea()
                        }

                        if screen == .ready || screen == .countdown {
                            ReadyOverlayView(
                                settings: settings,
                                camera: camera,
                                readyHold: readyHold,
                                isCountdown: screen == .countdown,
                                countdownVal: countdownVal,
                                hoveredGlobalTarget: hoveredGlobalTarget,
                                onBack: {
                                    stopReadyLoop()
                                    if settings.devMode { camera.stopCamera() }
                                    screen = .select
                                },
                                onSkip: { startCountdown() }
                            )
                        }

                        if screen == .inGame {
                            InGameHUDView(
                                gameType: selectedGame,
                                score: score,
                                progressDone: progressDone,
                                progressTotal: progressTotal,
                                calloutText: calloutText,
                                calloutVisible: calloutVisible,
                                onPause: { pauseGame(playerLost: false) }
                            )
                        }

                        if screen == .clear {
                            ClearOverlayView(
                                summary: clearSummary,
                                poseSnapshots: (selectedGame == .animal || selectedGame == .wall) ? poseSnapshots : [],
                                hoveredGlobalTarget: hoveredGlobalTarget,
                                onReplay: { startCountdown() },
                                onOtherGame: { quitToSelect() }
                            )
                        }
                    }
                    .onAppear { camera.updateViewSize(geo.size) }
                    .onChange(of: geo.size) { _, newSize in camera.updateViewSize(newSize) }
                    // Developer touch/drag gesture (works in Simulator & when Dev Mode ON)
                    .contentShape(Rectangle())
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { val in
                                guard !camera.isUsingCamera else { return }
                                let norm = CGPoint(
                                    x: val.location.x / max(1, geo.size.width),
                                    y: val.location.y / max(1, geo.size.height)
                                )
                                camera.setDevPointer(normalized: norm)
                            }
                    )
                }
            }

            if showSettings {
                SettingsModalView(settings: settings, hoveredGlobalTarget: hoveredGlobalTarget, onClose: { showSettings = false })
            }

            if showPause {
                PauseModalView(
                    playerLost: pausedForLostPlayer,
                    hoveredGlobalTarget: hoveredGlobalTarget,
                    onResume: { resumeByHand() },
                    onQuit: { quitToSelect() }
                )
            }

            if camera.permissionDenied && !settings.devMode && !cameraNoticeDismissed && screen != .home {
                CameraPermissionNoticeView(onTouchPlay: { cameraNoticeDismissed = true })
            }

            // Global Single-Hand Air Cursor Ring Overlay (Settings / Pause / Clear / Ready / Select Top Bar)
            if shouldShowGlobalAirCursor {
                ZStack {
                    Circle()
                        .fill(Color.green.opacity(0.22))
                        .overlay(Circle().stroke(Color.white.opacity(0.88), lineWidth: 4))
                        .frame(width: 64, height: 64)
                    Circle()
                        .trim(from: 0, to: globalDwell)
                        .stroke(Color(red: 0.13, green: 1.0, blue: 0.53), style: StrokeStyle(lineWidth: 6, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .frame(width: 64, height: 64)
                    BundleImage.swiftUIImage(named: "ui_hand")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 32, height: 32)
                        .shadow(color: .black.opacity(0.28), radius: 4, y: 2)
                }
                .shadow(color: .green.opacity(0.65), radius: 12)
                .position(x: camera.airCursor.x * rootSize.width, y: camera.airCursor.y * rootSize.height)
                .allowsHitTesting(false)
                .zIndex(999)
            }
        }
        .coordinateSpace(name: "appRoot")
        .background(GeometryReader { g in
            Color.clear
                .onAppear { rootSize = g.size }
                .onChange(of: g.size) { _, s in rootSize = s }
        })
        .onPreferenceChange(HandTargetBoundsKey.self) { bounds in
            if bounds != handTargets {
                handTargets = bounds
            }
        }
        .onAppear {
            AppFont.warmUpInBackground()
            BundleImage.warmUpInBackground([
                "logo_pangpang", "momo", "popo", "momo_head", "popo_head",
                "card_fruit", "card_balloon", "card_freeze", "card_animal",
                "card_jungle", "card_mole", "card_balance", "card_wall",
                "ui_star", "ui_fire", "ui_sparkle", "ui_hand",
                "ui_timer", "ui_camera", "ui_replay", "ui_gamepad",
                "ui_gear", "ui_tv", "ui_pause", "ui_play",
                "ui_leaf", "ui_speaker", "ui_heart", "ui_rainbow"
            ])
            SoundEngine.shared.volume = Float(settings.volume)
            wireScene()
            syncCameraPublishMode()
            syncGlobalAirCursorLoop()
            syncIdleTimer()
        }
        .onDisappear {
            globalAirTimer?.invalidate()
            globalAirTimer = nil
        }
        // 화면이 인게임 밖으로 나가면 어떤 경로든 BGM·게임 타이머 즉시 완전 정지!
        .onChange(of: screen) { _, newScreen in
            globalCooldown = 0.75
            if globalDwell != 0 { globalDwell = 0 }
            if hoveredGlobalTarget != nil { hoveredGlobalTarget = nil }
            syncCameraPublishMode()
            syncGlobalAirCursorLoop()
            syncIdleTimer()
            let isPlaying = (newScreen == .inGame)
            SoundEngine.shared.setBgmAllowed(isPlaying)
            if !isPlaying && newScreen != .clear {
                scene.stopGame()
            }
        }
        .onChange(of: showSettings) { _, _ in
            globalCooldown = 0.75
            if globalDwell != 0 { globalDwell = 0 }
            if hoveredGlobalTarget != nil { hoveredGlobalTarget = nil }
            syncCameraPublishMode()
            syncGlobalAirCursorLoop()
        }
        .onChange(of: showPause) { _, _ in
            globalCooldown = 0.75
            if globalDwell != 0 { globalDwell = 0 }
            if hoveredGlobalTarget != nil { hoveredGlobalTarget = nil }
            syncCameraPublishMode()
            syncGlobalAirCursorLoop()
            syncIdleTimer()
        }
        .onChange(of: settings.players) { _, newPlayers in
            camera.setExpectedPlayers(newPlayers)
        }
        // 앱이 백그라운드로 내려가거나 화면 꺼지면 BGM 즉시 일시정지 + 게임은 일시정지 모달, 카운트다운은 준비 화면으로
        .onChange(of: scenePhase) { _, phase in
            syncIdleTimer()
            if phase != .active {
                SoundEngine.shared.pauseBgm()
                if screen == .inGame && !showPause {
                    pauseGame(playerLost: false)
                } else if screen == .countdown {
                    enterReadyScreen()
                }
            } else if camera.permissionDenied && !settings.devMode && screen != .home {
                camera.start(expectedPlayers: settings.players, devMode: false)
            }
        }
    }

    private func syncIdleTimer() {
        let handsFree = [AppScreen.ready, .countdown, .inGame, .clear].contains(screen)
        UIApplication.shared.isIdleTimerDisabled = scenePhase == .active && !showPause && handsFree
    }

    private func pauseGame(playerLost: Bool) {
        scene.setPausedState(true)
        pausedForLostPlayer = playerLost
        showPause = true
    }

    private func resumeGame() {
        showPause = false
        scene.setPausedState(false)
        SoundEngine.shared.resumeBgm()
    }

    private func resumeByHand() {
        camera.releaseGonePlayers()
        resumeGame()
    }

    private func quitToSelect() {
        showPause = false
        poseSnapshots = []
        SoundEngine.shared.setBgmAllowed(false)
        scene.stopGame()
        if settings.devMode { camera.stopCamera() }
        screen = .select
    }

    private var shouldShowGlobalAirCursor: Bool {
        guard camera.airCursor.active, camera.isUsingCamera, !settings.devMode else { return false }
        if showSettings || showPause || screen == .clear || screen == .ready { return true }
        if screen == .select && hoveredGlobalTarget != nil { return true }
        return false
    }

    private var needsGlobalAirTimer: Bool {
        showSettings || showPause || screen == .select || screen == .ready || screen == .clear
    }

    private func syncGlobalAirCursorLoop() {
        if needsGlobalAirTimer {
            if globalAirTimer == nil {
                startGlobalAirCursorLoop()
            }
        } else {
            globalAirTimer?.invalidate()
            globalAirTimer = nil
            if globalDwell != 0 { globalDwell = 0 }
            if hoveredGlobalTarget != nil { hoveredGlobalTarget = nil }
        }
    }

    private func startGlobalAirCursorLoop() {
        globalAirTimer?.invalidate()
        globalAirTimer = Timer.scheduledTimer(withTimeInterval: 0.04, repeats: true) { _ in
            if globalCooldown > 0 { globalCooldown = max(0, globalCooldown - 0.04) }
            guard camera.airCursor.active, camera.isUsingCamera, !settings.devMode else {
                if globalDwell != 0 { globalDwell = 0 }
                if hoveredGlobalTarget != nil { hoveredGlobalTarget = nil }
                return
            }
            let allowedPrefix: String?
            if showSettings { allowedPrefix = "set_" }
            else if showPause { allowedPrefix = "pause_" }
            else if screen == .clear { allowedPrefix = "clear_" }
            else if screen == .ready { allowedPrefix = "ready_" }
            else if screen == .select { allowedPrefix = "select_" }
            else { allowedPrefix = nil }

            guard let prefix = allowedPrefix else {
                if globalDwell != 0 { globalDwell = 0 }
                if hoveredGlobalTarget != nil { hoveredGlobalTarget = nil }
                return
            }

            let pt = CGPoint(x: camera.airCursor.x * rootSize.width, y: camera.airCursor.y * rootSize.height)
            var hitId: String? = nil
            var bestScore: CGFloat = .infinity
            let pad: CGFloat = 14
            for (id, rect) in handTargets where id.hasPrefix(prefix) {
                guard rect.width >= 4 && rect.height >= 4 else { continue }
                let insideExact = rect.contains(pt)
                let insidePad = rect.insetBy(dx: -pad, dy: -pad).contains(pt)
                guard insidePad else { continue }
                let nearX = max(rect.minX, min(pt.x, rect.maxX))
                let nearY = max(rect.minY, min(pt.y, rect.maxY))
                let edgeDist = hypot(pt.x - nearX, pt.y - nearY)
                let centerDist = hypot(pt.x - rect.midX, pt.y - rect.midY)
                let stickyBonus: CGFloat = (id == hoveredGlobalTarget) ? -10 : 0
                let score = (insideExact ? 0 : 1000) + edgeDist * 10 + centerDist * 0.08 + stickyBonus
                if score < bestScore {
                    bestScore = score
                    hitId = id
                }
            }

            if let id = hitId {
                if hoveredGlobalTarget != id {
                    hoveredGlobalTarget = id
                    globalDwell = 0
                }
                if isAlreadyActiveGlobalTarget(id) {
                    if globalDwell != 0 { globalDwell = 0 }
                } else if globalCooldown <= 0 {
                    let prevHalf = globalDwell >= 0.5
                    let dwellDur: CGFloat = id.hasPrefix("clear_") ? 1.2 : (id.hasPrefix("set_vol") ? 0.85 : 1.05)
                    globalDwell = min(1.0, globalDwell + 0.04 / dwellDur)
                    if !prevHalf && globalDwell >= 0.5 { SoundEngine.shared.playClick() }
                    if globalDwell >= 1.0 {
                        globalDwell = 0
                        globalCooldown = 0.85
                        hoveredGlobalTarget = nil
                        SoundEngine.shared.playReadyOk()
                        triggerGlobalHandAction(id)
                    }
                }
            } else {
                if globalDwell > 0 {
                    globalDwell = max(0, globalDwell - 0.08)
                }
                if globalDwell <= 0 && hoveredGlobalTarget != nil {
                    hoveredGlobalTarget = nil
                }
            }
        }
    }

    private func isAlreadyActiveGlobalTarget(_ id: String) -> Bool {
        switch id {
        case "select_1p", "set_1p": return settings.players == 1
        case "select_2p", "set_2p": return settings.players == 2
        case "set_slow": return settings.speedRaw == PlaySpeed.slow.rawValue
        case "set_normal": return settings.speedRaw == PlaySpeed.normal.rawValue
        case "set_fast": return settings.speedRaw == PlaySpeed.fast.rawValue
        default: return false
        }
    }

    private func triggerGlobalHandAction(_ id: String) {
        switch id {
        case "select_back":
            camera.stopCamera()
            screen = .home
        case "select_1p": settings.players = 1
        case "select_2p": settings.players = 2
        case "select_settings": showSettings = true
        case "set_close": showSettings = false
        case "set_1p": settings.players = 1
        case "set_2p": settings.players = 2
        case "set_quiet": settings.quietMode.toggle()
        case "set_slow": settings.speedRaw = PlaySpeed.slow.rawValue
        case "set_normal": settings.speedRaw = PlaySpeed.normal.rawValue
        case "set_fast": settings.speedRaw = PlaySpeed.fast.rawValue
        case "set_vol_down":
            settings.volume = max(0, settings.volume - 0.2)
            SoundEngine.shared.volume = Float(settings.volume)
        case "set_vol_up":
            settings.volume = min(1, settings.volume + 0.2)
            SoundEngine.shared.volume = Float(settings.volume)
        case "ready_back":
            stopReadyLoop()
            if settings.devMode { camera.stopCamera() }
            screen = .select
        case "ready_skip": startCountdown()
        case "clear_replay": startCountdown()
        case "clear_other", "pause_quit": quitToSelect()
        case "pause_resume": resumeByHand()
        default: break
        }
    }

    private func wireScene() {
        scene.cameraManager = camera
        camera.onTrackingLost = {
            guard UIApplication.shared.applicationState == .active, screen == .inGame, !showPause, camera.isUsingCamera, !settings.devMode else { return }
            pauseGame(playerLost: true)
        }
        camera.onPartyBack = {
            guard UIApplication.shared.applicationState == .active, screen == .inGame, showPause, pausedForLostPlayer, !showSettings else { return }
            resumeGame()
        }
        scene.onScore = { val in
            DispatchQueue.main.async {
                if score != val { score = val }
            }
        }
        scene.onProgress = { done, total in
            DispatchQueue.main.async {
                if progressDone != done { progressDone = done }
                if progressTotal != total { progressTotal = total }
            }
        }
        scene.onCallout = { text, duration in
            DispatchQueue.main.async {
                calloutWorkItem?.cancel()
                if text.isEmpty {
                    withAnimation(.easeOut(duration: 0.35)) { calloutVisible = false }
                } else {
                    calloutText = text
                    withAnimation(.easeOut(duration: 0.2)) { calloutVisible = true }
                    if duration > 0 {
                        let work = DispatchWorkItem {
                            withAnimation(.easeOut(duration: 0.45)) { calloutVisible = false }
                        }
                        calloutWorkItem = work
                        DispatchQueue.main.asyncAfter(deadline: .now() + duration, execute: work)
                    }
                }
            }
        }
        scene.onFinish = { summary in
            DispatchQueue.main.async {
                clearSummary = summary
                screen = .clear
            }
        }
        scene.onSnapshotsUpdate = { items in
            DispatchQueue.main.async {
                poseSnapshots = items
            }
        }
    }

    private var lockPhase: PlayerLock.Phase {
        switch screen {
        case .ready: return .ready
        case .countdown: return .play
        case .inGame: return showPause ? .pause : .play
        case .clear: return .pause
        default: return .menu
        }
    }

    private func syncCameraPublishMode() {
        camera.setLockPhase(lockPhase)
        if showSettings || showPause {
            camera.setUIPublishMode(.cursorOnly)
        } else if screen == .inGame {
            // Zero SwiftUI re-renders during gameplay — GameScene reads lock-protected snapshotPlayers() directly at 60fps!
            camera.setUIPublishMode(.none)
        } else if screen == .ready || screen == .countdown {
            camera.setUIPublishMode(.readyAndCursor)
        } else if screen == .select || screen == .clear {
            camera.setUIPublishMode(.cursorOnly)
        } else {
            camera.setUIPublishMode(.none)
        }
    }

    private func enterReadyScreen() {
        readyHold = [0, 0]
        screen = .ready
        // Pre-decode ONLY the selected game's assets off the main thread during Ready/Countdown (0ms launch!)
        scene.warmUpAssetsInBackground(for: selectedGame)
        if settings.devMode || !camera.isUsingCamera {
            camera.start(expectedPlayers: settings.players, devMode: settings.devMode)
        } else {
            camera.setExpectedPlayers(settings.players)
        }

        stopReadyLoop()
        readyTimer = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { _ in
            guard screen == .ready else { return }
            camera.tickDevMode()
            let count = settings.players
            // Only a real camera body can auto-pass Ready; touch/dev fake players would pass with nobody there ("바로 시작" covers touch play).
            let activePlayers = camera.isUsingCamera ? camera.snapshotPlayers() : []
            var allReady = true
            for i in 0..<count {
                if let p = activePlayers.first(where: { $0.id == i }) ?? (count == 1 ? activePlayers.first : nil), p.handsUp {
                    readyHold[i] = min(1.5, readyHold[i] + 0.11)
                } else {
                    readyHold[i] = max(0, readyHold[i] - 0.05)
                }
                if readyHold[i] < 1.15 { allReady = false }
            }
            if allReady {
                SoundEngine.shared.playReadyOk()
                startCountdown()
            }
        }
    }

    private func stopReadyLoop() {
        readyTimer?.invalidate()
        readyTimer = nil
    }

    private func startCountdown() {
        stopReadyLoop()
        poseSnapshots = []
        countdownToken += 1
        let token = countdownToken
        screen = .countdown
        countdownVal = 3
        SoundEngine.shared.playCountdown(3)

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.85) {
            guard screen == .countdown, countdownToken == token else { return }
            countdownVal = 2
            SoundEngine.shared.playCountdown(2)
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.70) {
            guard screen == .countdown, countdownToken == token else { return }
            countdownVal = 1
            SoundEngine.shared.playCountdown(1)
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.55) {
            guard screen == .countdown, countdownToken == token else { return }
            SoundEngine.shared.playCountdown(0)
            SoundEngine.shared.setBgmAllowed(true)
            screen = .inGame
            scene.isPaused = false
            scene.startGame(type: selectedGame, settings: settings)
        }
    }
}

// MARK: - Reusable Web-Parity Stroked Jua Typography
struct StrokedJuaText: View {
    let text: String
    let size: CGFloat
    var fillColor: Color = Color(red: 1.0, green: 0.894, blue: 0.369)    // #FFE45E
    var strokeColor: Color = Color(red: 0.851, green: 0.525, blue: 0.0)  // #D98600
    var strokeWidth: CGFloat = 3.0
    var shadowColor: Color = Color(red: 0.627, green: 0.345, blue: 0.0).opacity(0.55)
    var shadowRadius: CGFloat = 10
    var shadowY: CGFloat = 5

    private static let strokeDirections: [(CGFloat, CGFloat)] = (0..<8).map { i in
        let angle = CGFloat(i) * (.pi * 2.0 / 8.0)
        return (cos(angle), sin(angle))
    }

    var body: some View {
        ZStack {
            ZStack {
                ForEach(0..<Self.strokeDirections.count, id: \.self) { idx in
                    let dir = Self.strokeDirections[idx]
                    Text(text)
                        .font(AppFont.swiftUIFont(size: size))
                        .foregroundStyle(strokeColor)
                        .offset(x: dir.0 * strokeWidth, y: dir.1 * strokeWidth)
                }
            }
            .compositingGroup()
            .shadow(color: shadowColor, radius: shadowRadius, x: 0, y: shadowY)

            Text(text)
                .font(AppFont.swiftUIFont(size: size))
                .foregroundStyle(fillColor)
        }
        .accessibilityLabel(text)
    }
}

// MARK: - Inline 3D Clay Icon Helpers (replaces OS emojis with bundled RGBA assets)
private enum ClayIconMapper {
    static let leadingMap: [(String, String)] = [
        ("🔥", "ui_fire"), ("✨", "ui_sparkle"), ("💖", "ui_heart"), ("🌈", "ui_rainbow"),
        ("👑", "fx_crown_gold"), ("⭐", "ui_star"), ("✋", "ui_hand"), ("⏱️", "ui_timer"),
        ("🌿", "ui_leaf"), ("🛠️", "ui_gear"), ("🐹", "mole_cute"), ("🪵", "log_bridge"),
        ("🦩", "animal_flamingo"), ("🏃", "pose_run"), ("🌴", "jungle_vine"), ("🎉", "ui_sparkle"),
    ]

    static func splitLeading(_ raw: String) -> (asset: String?, text: String) {
        var cleaned = raw.trimmingCharacters(in: .whitespaces)
            .replacingOccurrences(of: " · ", with: " | ")
            .replacingOccurrences(of: "·", with: "/")
        for (emoji, asset) in leadingMap where cleaned.hasPrefix(emoji) {
            cleaned.removeFirst(emoji.count)
            if emoji == "🎉" && cleaned.hasSuffix("🎉") {
                cleaned.removeLast()
            }
            return (asset, cleaned.trimmingCharacters(in: .whitespaces))
        }
        return (nil, cleaned)
    }
}

private struct ViewfinderBracketsView: View {
    var darkStroke: Bool = false

    var body: some View {
        GeometryReader { geo in
            let m: CGFloat = 18
            let topY: CGFloat = 62
            let botY: CGFloat = geo.size.height - 14
            let ln: CGFloat = 24
            let w = geo.size.width
            Path { p in
                // Top-left (positioned below top bar so it never crowds the close button)
                p.move(to: CGPoint(x: m, y: topY + ln))
                p.addLine(to: CGPoint(x: m, y: topY))
                p.addLine(to: CGPoint(x: m + ln, y: topY))
                // Top-right (positioned below top bar so it never crowds the skip button)
                p.move(to: CGPoint(x: w - m - ln, y: topY))
                p.addLine(to: CGPoint(x: w - m, y: topY))
                p.addLine(to: CGPoint(x: w - m, y: topY + ln))
                // Bottom-left
                p.move(to: CGPoint(x: m, y: botY - ln))
                p.addLine(to: CGPoint(x: m, y: botY))
                p.addLine(to: CGPoint(x: m + ln, y: botY))
                // Bottom-right
                p.move(to: CGPoint(x: w - m - ln, y: botY))
                p.addLine(to: CGPoint(x: w - m, y: botY))
                p.addLine(to: CGPoint(x: w - m, y: botY - ln))
            }
            .stroke(
                darkStroke ? Color(red: 0.14, green: 0.24, blue: 0.38).opacity(0.24) : Color.white.opacity(0.76),
                style: StrokeStyle(lineWidth: 3.2, lineCap: .round, lineJoin: .round)
            )
            .shadow(color: darkStroke ? .clear : .black.opacity(0.28), radius: 2, y: 1)
        }
        .allowsHitTesting(false)
    }
}

// MARK: - 3. Ready Check & 3-2-1 Countdown Overlay
struct ReadyOverlayView: View {
    @ObservedObject var settings: AppSettings
    @ObservedObject var camera: VisionCameraManager
    let readyHold: [CGFloat]
    let isCountdown: Bool
    let countdownVal: Int
    var hoveredGlobalTarget: String? = nil
    let onBack: () -> Void
    let onSkip: () -> Void

    @State private var countdownArc: CGFloat = 1.0

    var body: some View {
        ZStack {
            ViewfinderBracketsView(darkStroke: !camera.isUsingCamera)
            // Live detected hand tracking rings during Ready Check (only genuinely tracked hands!)
            GeometryReader { geo in
                ForEach(camera.players) { p in
                    let col = p.id == 0 ? Color(red: 0.36, green: 0.90, blue: 0.85) : Color(red: 1.0, green: 0.54, blue: 0.58)
                    let handList: [(CGPoint, CGFloat)] = [
                        (p.leftHand, p.metrics.lWristConf),
                        (p.rightHand, p.metrics.rWristConf)
                    ]
                    ForEach(Array(handList.enumerated()), id: \.offset) { _, pair in
                        if pair.1 >= 0.22 {
                            Circle()
                                .fill(col.opacity(0.28))
                                .overlay(Circle().stroke(col, lineWidth: 3.5))
                                .frame(width: 40, height: 40)
                                .position(x: pair.0.x * geo.size.width, y: pair.0.y * geo.size.height)
                        }
                    }
                }
            }
            .allowsHitTesting(false)

            // Spaced AR Player Zones for 1P or 2P (preserves P1 mint / P2 coral identity when ready + leaves clean center lane for countdown)
            GeometryReader { geo in
                let capW = min(210, geo.size.width * (settings.players == 1 ? 0.30 : 0.24))
                let capH = min(300, geo.size.height * 0.62)
                let cornerR: CGFloat = 42
                HStack(spacing: 0) {
                    if settings.players == 1 { Spacer(minLength: 0) }
                    ForEach(0..<settings.players, id: \.self) { idx in
                        if idx == 1 { Spacer(minLength: 20) }
                        let isOk = readyHold[idx] >= 1.0
                        let baseCol = idx == 0 ? Color(red: 0.32, green: 0.89, blue: 0.84) : Color(red: 1.0, green: 0.51, blue: 0.48)
                        let pillBg = idx == 0 ? Color(red: 0.84, green: 0.98, blue: 0.96) : Color(red: 1.0, green: 0.89, blue: 0.87)
                        let pillInk = idx == 0 ? Color(red: 0.10, green: 0.20, blue: 0.19) : Color(red: 0.24, green: 0.13, blue: 0.12)
                        ZStack {
                            RoundedRectangle(cornerRadius: cornerR, style: .continuous)
                                .fill(isOk ? baseCol.opacity(0.14) : Color.white.opacity(0.08))
                                .overlay(
                                    RoundedRectangle(cornerRadius: cornerR, style: .continuous)
                                        .stroke(
                                            baseCol.opacity(isOk ? 1.0 : 0.88),
                                            style: StrokeStyle(lineWidth: isOk ? 5.5 : 3.8, dash: isOk ? [] : [10, 8])
                                        )
                                )
                                .shadow(color: isOk ? baseCol.opacity(0.55) : .clear, radius: 14)
                                .frame(width: capW, height: capH)

                            VStack {
                                if isOk {
                                    HStack(spacing: 6) {
                                        Image(systemName: "checkmark")
                                            .font(.system(size: 10.5, weight: .black))
                                            .foregroundStyle(.white)
                                            .frame(width: 20, height: 20)
                                            .background(Color(red: 0.18, green: 0.77, blue: 0.42), in: Circle())
                                        Text("P\(idx + 1) OK!")
                                            .font(AppFont.swiftUIFont(size: 17))
                                            .foregroundStyle(pillInk)
                                    }
                                    .padding(.leading, 8)
                                    .padding(.trailing, 14)
                                    .padding(.vertical, 5)
                                    .background(pillBg.opacity(0.96), in: Capsule())
                                    .overlay(Capsule().stroke(Color.white.opacity(0.9), lineWidth: 1.5))
                                    .shadow(color: .black.opacity(0.14), radius: 6, y: 2)
                                    .offset(y: -15)
                                }
                                Spacer()
                                BundleImage.swiftUIImage(named: idx == 0 ? "momo_head" : "popo_head")
                                    .resizable().scaledToFit().frame(width: 52, height: 52)
                                    .offset(y: 12)
                            }
                            .frame(height: capH)
                        }
                    }
                    if settings.players == 1 { Spacer(minLength: 0) }
                }
                .padding(.horizontal, settings.players == 2 ? geo.size.width * 0.10 : 0)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
                .offset(y: 26)
            }

            // Top bar + inline centered Banner (keeps banner clear of 1P/2P OK! badges on compact landscape!)
            VStack {
                ZStack {
                    HStack {
                        Button(action: { SoundEngine.shared.playClick(); onBack() }) {
                            Text("✕")
                                .font(.system(size: 16, weight: .heavy))
                                .foregroundStyle(.white)
                                .frame(width: 40, height: 40)
                                .background(Color.black.opacity(0.55), in: Circle())
                        }
                        .handTarget("ready_back", hovered: hoveredGlobalTarget)
                        HStack(spacing: 6) {
                            if camera.isUsingCamera {
                                Circle().fill(.red).frame(width: 8, height: 8)
                                Text("LIVE | \(settings.players)P")
                                    .font(.system(size: 13, weight: .heavy))
                                    .foregroundStyle(.white)
                            } else {
                                BundleImage.swiftUIImage(named: "ui_gear")
                                    .resizable()
                                    .scaledToFit()
                                    .frame(width: 15, height: 15)
                                Text("DEV | \(settings.players)P")
                                    .font(.system(size: 13, weight: .heavy))
                                    .foregroundStyle(.white)
                            }
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(Color.black.opacity(0.62), in: Capsule())

                        Spacer()

                        Button(action: { SoundEngine.shared.playClick(); onSkip() }) {
                            HStack(spacing: 6) {
                                Text("바로 시작")
                                    .font(AppFont.swiftUIFont(size: 15))
                                    .foregroundStyle(Color(red: 0.153, green: 0.196, blue: 0.267))
                                BundleImage.swiftUIImage(named: "ui_play")
                                    .resizable().scaledToFit().frame(width: 16, height: 16)
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 8)
                            .background(.white.opacity(0.95), in: Capsule())
                            .shadow(color: .black.opacity(0.10), radius: 8, y: 3)
                        }
                        .handTarget("ready_skip", hovered: hoveredGlobalTarget)
                    }

                    Text(isCountdown ? "준비 완료! 곧 시작해요!" : (settings.players == 2 ? "모모와 포포 자리에 서서 만세! 해주세요" : "모모 자리에 서서 만세! 해주세요"))
                        .font(AppFont.swiftUIFont(size: 18))
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                        .foregroundStyle(Color(red: 0.153, green: 0.196, blue: 0.267))
                        .padding(.horizontal, 20)
                        .padding(.vertical, 9)
                        .background(.white.opacity(0.96), in: Capsule())
                        .shadow(color: Color(red: 0.10, green: 0.15, blue: 0.24).opacity(0.18), radius: 12, y: 5)
                }
                .padding(.horizontal, 20)
                .padding(.top, 12)

                Spacer()

                let parsedStatus = ClayIconMapper.splitLeading(camera.statusText)
                HStack(spacing: 5) {
                    if let asset = parsedStatus.asset {
                        BundleImage.swiftUIImage(named: asset)
                            .resizable()
                            .scaledToFit()
                            .frame(width: 14, height: 14)
                    }
                    Text(parsedStatus.text)
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(.white)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 5)
                .background(Color.black.opacity(0.55), in: Capsule())
                .padding(.bottom, 8)
            }

            if isCountdown {
                ZStack {
                    Circle()
                        .fill(.ultraThinMaterial)
                        .opacity(0.55)
                        .overlay(
                            Circle()
                                .fill(
                                    RadialGradient(
                                        colors: [
                                            Color(red: 1.0, green: 0.94, blue: 0.62).opacity(0.22),
                                            Color(red: 1.0, green: 0.80, blue: 0.10).opacity(0.06),
                                        ],
                                        center: .center,
                                        startRadius: 6,
                                        endRadius: 72
                                    )
                                )
                        )
                        .overlay(
                            Circle()
                                .stroke(
                                    camera.isUsingCamera ? Color.white.opacity(0.36) : Color.black.opacity(0.08),
                                    lineWidth: 10
                                )
                        )
                        .overlay(
                            Circle()
                                .trim(from: 0, to: countdownArc)
                                .stroke(
                                    LinearGradient(
                                        colors: [Color(red: 1.0, green: 0.88, blue: 0.30), Color(red: 1.0, green: 0.64, blue: 0.06)],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    ),
                                    style: StrokeStyle(lineWidth: 10, lineCap: .round)
                                )
                                .rotationEffect(.degrees(-90))
                        )
                        .overlay(
                            Circle()
                                .inset(by: 6.5)
                                .stroke(Color.white.opacity(0.52), lineWidth: 1.6)
                        )
                        .frame(width: 146, height: 146)
                        .shadow(color: Color(red: 1.0, green: 0.80, blue: 0.16).opacity(0.52), radius: 22)

                    StrokedJuaText(
                        text: "\(countdownVal)",
                        size: 86,
                        fillColor: Color(red: 1.0, green: 0.894, blue: 0.35),
                        strokeColor: Color(red: 0.78, green: 0.44, blue: 0.0),
                        strokeWidth: 3.2,
                        shadowColor: Color(red: 0.64, green: 0.34, blue: 0.0).opacity(0.52),
                        shadowRadius: 8,
                        shadowY: 4
                    )
                }
                .offset(y: 22)
                .onAppear { restartCountdownArc() }
                .onChange(of: countdownVal) { _, _ in restartCountdownArc() }
            }
        }
    }

    private func restartCountdownArc() {
        countdownArc = 1.0
        withAnimation(.linear(duration: 0.85)) {
            countdownArc = 0.0
        }
    }
}

// MARK: - 4. In-Game Minimal HUD
struct InGameHUDView: View {
    let gameType: GameType
    let score: Int
    let progressDone: Int
    let progressTotal: Int
    let calloutText: String
    let calloutVisible: Bool
    let onPause: () -> Void

    var body: some View {
        VStack {
            HStack {
                // 즉시 탭으로 바로 일시정지!
                Button(action: {
                    SoundEngine.shared.playClick()
                    onPause()
                }) {
                    BundleImage.swiftUIImage(named: "ui_pause")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 28, height: 28)
                        .frame(width: 54, height: 54)
                        .background(.ultraThinMaterial, in: Circle())
                        .background(Color.black.opacity(0.16), in: Circle())
                        .overlay(Circle().stroke(.white.opacity(0.88), lineWidth: 2.2))
                        .shadow(color: .black.opacity(0.18), radius: 10, y: 4)
                }

                Spacer()

                // Hide redundant top-center progress dots in games with dedicated visual progress UI (.animal, .jungle, .wall)
                if gameType != .animal && gameType != .jungle && gameType != .wall {
                    HStack(spacing: 9) {
                        ForEach(0..<max(1, progressTotal), id: \.self) { i in
                            Circle()
                                .fill(i < progressDone ? Color.white : Color.white.opacity(0.42))
                                .frame(width: 12, height: 12)
                                .shadow(color: i < progressDone ? .white.opacity(0.65) : .clear, radius: 3)
                        }
                    }
                    .padding(.horizontal, 18)
                    .padding(.vertical, 10)
                    .background(.ultraThinMaterial, in: Capsule())
                    .background(Color(red: 0.22, green: 0.26, blue: 0.32).opacity(0.32), in: Capsule())
                    .overlay(Capsule().stroke(.white.opacity(0.42), lineWidth: 1.5))
                    .shadow(color: .black.opacity(0.12), radius: 8, y: 3)
                }

                Spacer()

                HStack(spacing: 8) {
                    BundleImage.swiftUIImage(named: "ui_star")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 30, height: 30)
                        .shadow(color: Color.orange.opacity(0.35), radius: 2, y: 1)
                    Text("\(score)")
                        .font(AppFont.swiftUIFont(size: 30))
                        .foregroundStyle(Color(red: 0.42, green: 0.25, blue: 0.12))
                }
                .padding(.horizontal, 22)
                .padding(.vertical, 9)
                .background(Color.white.opacity(0.98), in: Capsule())
                .overlay(Capsule().stroke(.white, lineWidth: 2.5))
                .shadow(color: Color(red: 0.06, green: 0.09, blue: 0.16).opacity(0.18), radius: 12, y: 4)
            }
            .padding(.horizontal, 18)
            .padding(.top, 10)

            if calloutVisible && !calloutText.isEmpty {
                let parsed = ClayIconMapper.splitLeading(calloutText)
                HStack(spacing: 8) {
                    if let asset = parsed.asset {
                        BundleImage.swiftUIImage(named: asset)
                            .resizable()
                            .scaledToFit()
                            .frame(width: 24, height: 24)
                    }
                    Text(parsed.text)
                        .font(AppFont.swiftUIFont(size: 21))
                        .foregroundStyle(.white)
                        .shadow(color: Color(red: 0.06, green: 0.09, blue: 0.16).opacity(0.28), radius: 3, y: 2)
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 9)
                .background(Color(red: 1.0, green: 0.376, blue: 0.416).opacity(0.94), in: Capsule())
                .overlay(Capsule().stroke(.white.opacity(0.94), lineWidth: 3))
                .shadow(color: Color(red: 0.06, green: 0.09, blue: 0.16).opacity(0.24), radius: 12, y: 5)
                .transition(.opacity)
            }

            Spacer()
        }
    }
}

// MARK: - Clear & Pause Overlays (Open Live-Camera Celebration + Phase 4 Polaroid Album + Hand & Touch Support!)
struct ClearOverlayView: View {
    let summary: String
    var poseSnapshots: [PoseSnapshotItem] = []
    var hoveredGlobalTarget: String? = nil
    let onReplay: () -> Void
    let onOtherGame: () -> Void

    @State private var appeared = false
    @State private var starShow: [Bool] = [false, false, false]
    @State private var cardShow: [Bool] = [false, false, false]
    @State private var mascotBounce = false

    private let cardAngles: [Double] = [-6.0, 2.0, 7.0]
    private let tapeColors: [Color] = [
        Color(red: 1.0, green: 0.68, blue: 0.72),
        Color(red: 0.56, green: 0.90, blue: 0.62),
        Color(red: 1.0, green: 0.58, blue: 0.74),
    ]

    var body: some View {
        VStack(spacing: poseSnapshots.isEmpty ? 0 : 10) {
            // Top floating translucent victory ribbon (mascots overlaid above yellow stroke!)
            VStack(spacing: poseSnapshots.isEmpty ? 6 : 4) {
                HStack(spacing: 6) {
                    ForEach(0..<3, id: \.self) { idx in
                        BundleImage.swiftUIImage(named: "ui_star")
                            .resizable()
                            .scaledToFit()
                            .frame(width: poseSnapshots.isEmpty ? 36 : 28, height: poseSnapshots.isEmpty ? 36 : 28)
                            .shadow(color: .orange.opacity(0.45), radius: 5, y: 2)
                            .scaleEffect(starShow[idx] ? 1.0 : 0.15)
                            .opacity(starShow[idx] ? 1.0 : 0.0)
                            .animation(.spring(response: 0.42, dampingFraction: 0.58), value: starShow[idx])
                    }
                }
                HStack(spacing: 8) {
                    if !poseSnapshots.isEmpty {
                        BundleImage.swiftUIImage(named: "ui_camera")
                            .resizable().scaledToFit().frame(width: 28, height: 28)
                    }
                    Text(poseSnapshots.isEmpty ? "최고야! 짝짝짝!" : "최고야! 오늘의 변신 앨범!")
                        .font(AppFont.swiftUIFont(size: poseSnapshots.isEmpty ? 32 : 26))
                        .foregroundStyle(Color(red: 0.153, green: 0.196, blue: 0.267))
                }
                let cleanSummary = summary
                    .replacingOccurrences(of: " · ", with: " | ")
                    .replacingOccurrences(of: "·", with: "/")
                let starParts = cleanSummary.components(separatedBy: "⭐")
                HStack(spacing: 4) {
                    ForEach(Array(starParts.enumerated()), id: \.offset) { idx, part in
                        let trimmed = part.trimmingCharacters(in: .whitespaces)
                        if idx > 0 {
                            BundleImage.swiftUIImage(named: "ui_star")
                                .resizable()
                                .scaledToFit()
                                .frame(width: poseSnapshots.isEmpty ? 18 : 16, height: poseSnapshots.isEmpty ? 18 : 16)
                        }
                        if !trimmed.isEmpty {
                            Text(trimmed)
                                .font(AppFont.swiftUIFont(size: poseSnapshots.isEmpty ? 16 : 14))
                                .foregroundStyle(Color(red: 0.392, green: 0.443, blue: 0.533))
                        }
                    }
                }
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            }
            .padding(.horizontal, poseSnapshots.isEmpty ? 34 : 28)
            .padding(.top, poseSnapshots.isEmpty ? 28 : 20)
            .padding(.bottom, poseSnapshots.isEmpty ? 14 : 10)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
            .background(Color(red: 1.0, green: 0.96, blue: 0.86).opacity(poseSnapshots.isEmpty ? 0.76 : 0.90), in: RoundedRectangle(cornerRadius: 28, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous).stroke(Color(red: 1.0, green: 0.839, blue: 0.267), lineWidth: 4))
            .overlay(alignment: .top) {
                HStack(spacing: 10) {
                    BundleImage.swiftUIImage(named: "momo_head").resizable().scaledToFit().frame(width: poseSnapshots.isEmpty ? 54 : 44)
                        .offset(y: mascotBounce ? -6 : 0)
                    BundleImage.swiftUIImage(named: "popo_head").resizable().scaledToFit().frame(width: poseSnapshots.isEmpty ? 54 : 44)
                        .offset(y: mascotBounce ? 0 : -6)
                }
                .offset(y: poseSnapshots.isEmpty ? -24 : -18)
                .animation(.easeInOut(duration: 0.85).repeatForever(autoreverses: true), value: mascotBounce)
            }
            .shadow(color: .black.opacity(0.18), radius: 18, y: 8)
            .padding(.top, poseSnapshots.isEmpty ? 30 : 20)
            .scaleEffect(appeared ? 1.0 : 0.82)
            .offset(y: appeared ? 0 : -26)
            .opacity(appeared ? 1.0 : 0.0)
            .animation(.spring(response: 0.55, dampingFraction: 0.72), value: appeared)

            if !poseSnapshots.isEmpty {
                Spacer(minLength: 4)
                // Phase 4: 3 Tilted Glossy Polaroid Photo Cards (-6° / +2° / +7°) matching Mockup 4!
                HStack(spacing: 22) {
                    ForEach(Array(poseSnapshots.prefix(3).enumerated()), id: \.element.id) { idx, item in
                        PolaroidCardView(
                            item: item,
                            tapeColor: tapeColors[idx % tapeColors.count],
                            angle: cardAngles[idx % cardAngles.count]
                        )
                        .scaleEffect(cardShow[idx] ? 1.0 : 0.45)
                        .offset(y: cardShow[idx] ? 0 : 48)
                        .opacity(cardShow[idx] ? 1.0 : 0.0)
                        .animation(.spring(response: 0.52, dampingFraction: 0.68), value: cardShow[idx])
                    }
                }
                .padding(.horizontal, 20)
                Spacer(minLength: 4)
            } else {
                Spacer()
            }

            // Bottom floating action dock (hand hover 1.2s OR instant touch!)
            HStack(spacing: 18) {
                Button(action: { SoundEngine.shared.playClick(); onReplay() }) {
                    HStack(spacing: 8) {
                        BundleImage.swiftUIImage(named: "ui_replay")
                            .resizable().scaledToFit().frame(width: 26, height: 26)
                        Text("다시 하기")
                            .font(AppFont.swiftUIFont(size: 22))
                    }
                    .foregroundStyle(.white)
                    .shadow(color: Color(red: 0.620, green: 0.294, blue: 0.0).opacity(0.88), radius: 0, y: 2)
                    .padding(.horizontal, 30)
                    .padding(.vertical, 12)
                    .background(
                        LinearGradient(
                            colors: [
                                Color(red: 1.0, green: 0.824, blue: 0.180),
                                Color(red: 1.0, green: 0.682, blue: 0.0),
                                Color(red: 0.910, green: 0.529, blue: 0.0),
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        ),
                        in: Capsule()
                    )
                    .overlay(Capsule().stroke(.white.opacity(0.78), lineWidth: 2.5))
                    .shadow(color: Color(red: 0.910, green: 0.529, blue: 0.0).opacity(0.42), radius: 10, y: 5)
                }
                .handTarget("clear_replay", hovered: hoveredGlobalTarget)

                Button(action: { SoundEngine.shared.playClick(); onOtherGame() }) {
                    HStack(spacing: 8) {
                        BundleImage.swiftUIImage(named: "ui_gamepad")
                            .resizable().scaledToFit().frame(width: 38, height: 34)
                            .padding(.vertical, -4)
                        Text("다른 놀이")
                            .font(AppFont.swiftUIFont(size: 22))
                    }
                    .foregroundStyle(.white)
                    .shadow(color: Color(red: 0.035, green: 0.306, blue: 0.282).opacity(0.55), radius: 0, y: 2)
                    .padding(.horizontal, 30)
                    .padding(.vertical, 12)
                    .background(
                        LinearGradient(
                            colors: [
                                Color(red: 0.235, green: 0.847, blue: 0.792),
                                Color(red: 0.075, green: 0.620, blue: 0.573),
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        ),
                        in: Capsule()
                    )
                    .overlay(Capsule().stroke(.white.opacity(0.78), lineWidth: 2.5))
                    .shadow(color: Color(red: 0.075, green: 0.620, blue: 0.573).opacity(0.38), radius: 10, y: 5)
                }
                .handTarget("clear_other", hovered: hoveredGlobalTarget)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 10)
            .background(.ultraThinMaterial, in: Capsule())
            .padding(.bottom, 14)
            .offset(y: appeared ? 0 : 40)
            .opacity(appeared ? 1.0 : 0.0)
            .animation(.spring(response: 0.55, dampingFraction: 0.75).delay(0.12), value: appeared)
        }
        .onAppear {
            appeared = true
            mascotBounce = true
            for i in 0..<3 {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.16 + Double(i) * 0.16) {
                    starShow[i] = true
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.22 + Double(i) * 0.16) {
                    cardShow[i] = true
                }
            }
        }
    }
}

private struct PolaroidCardView: View {
    let item: PoseSnapshotItem
    let tapeColor: Color
    let angle: Double

    var body: some View {
        ZStack(alignment: .top) {
            VStack(spacing: 6) {
                ZStack {
                    if let uiImg = item.image {
                        Image(uiImage: uiImg)
                            .resizable()
                            .scaledToFill()
                    } else {
                        LinearGradient(
                            colors: [
                                Color(red: 1.0, green: 0.96, blue: 0.88),
                                Color(red: 0.88, green: 0.96, blue: 1.0),
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                        BundleImage.swiftUIImage(named: item.stickerTexName)
                            .resizable()
                            .scaledToFit()
                            .padding(16)
                    }
                }
                .frame(width: 126, height: 112)
                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .stroke(Color.black.opacity(0.08), lineWidth: 1)
                )

                Text(item.caption)
                    .font(AppFont.swiftUIFont(size: 16))
                    .foregroundStyle(Color(red: 0.12, green: 0.22, blue: 0.36))
                    .lineLimit(1)
            }
            .padding(.top, 10)
            .padding(.horizontal, 10)
            .padding(.bottom, 10)
            .background(Color.white, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .shadow(color: .black.opacity(0.24), radius: 12, x: 0, y: 6)
            // Bottom-left 3D Pose Sticker
            .overlay(alignment: .bottomLeading) {
                BundleImage.swiftUIImage(named: item.stickerTexName)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 44, height: 44)
                    .shadow(color: .black.opacity(0.18), radius: 4, y: 2)
                    .offset(x: -10, y: -14)
            }
            // Top-right Golden Crown on Best Cut!
            .overlay(alignment: .topTrailing) {
                if item.isBestCut {
                    BundleImage.swiftUIImage(named: "fx_crown_gold")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 42, height: 38)
                        .rotationEffect(.degrees(14))
                        .shadow(color: .orange.opacity(0.45), radius: 5, y: 2)
                        .offset(x: 12, y: -14)
                }
            }

            // Pastel Washi Tape Strip at Top Center
            RoundedRectangle(cornerRadius: 2)
                .fill(tapeColor.opacity(0.86))
                .frame(width: 46, height: 13)
                .rotationEffect(.degrees(angle > 0 ? -4 : 4))
                .offset(y: -6)
        }
        .rotationEffect(.degrees(angle))
    }
}

struct PauseModalView: View {
    var playerLost = false
    var hoveredGlobalTarget: String? = nil
    let onResume: () -> Void
    let onQuit: () -> Void

    var body: some View {
        ZStack {
            Color.black.opacity(0.38).ignoresSafeArea()
            VStack(spacing: 14) {
                if playerLost {
                    HStack(spacing: -8) {
                        BundleImage.swiftUIImage(named: "momo_head").resizable().scaledToFit().frame(width: 50)
                        BundleImage.swiftUIImage(named: "popo_head").resizable().scaledToFit().frame(width: 54)
                    }
                }
                Text(playerLost ? "어디 갔지? 가운데서 만세! 해주세요" : "잠깐 쉬어가기")
                    .font(AppFont.swiftUIFont(size: playerLost ? 24 : 28))
                    .foregroundStyle(Color(red: 0.153, green: 0.196, blue: 0.267))
                Button(action: { SoundEngine.shared.playClick(); onResume() }) {
                    HStack(spacing: 8) {
                        BundleImage.swiftUIImage(named: "ui_play")
                            .resizable().scaledToFit().frame(width: 22, height: 22)
                        Text("계속 놀기")
                            .font(AppFont.swiftUIFont(size: 21))
                    }
                    .foregroundStyle(.white)
                    .shadow(color: Color(red: 0.620, green: 0.294, blue: 0.0).opacity(0.88), radius: 0, y: 2)
                    .frame(width: 220, height: 50)
                    .background(
                        LinearGradient(
                            colors: [
                                Color(red: 1.0, green: 0.824, blue: 0.180),
                                Color(red: 1.0, green: 0.682, blue: 0.0),
                                Color(red: 0.910, green: 0.529, blue: 0.0),
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        ),
                        in: Capsule()
                    )
                    .overlay(Capsule().stroke(.white.opacity(0.78), lineWidth: 2.5))
                    .shadow(color: Color(red: 0.910, green: 0.529, blue: 0.0).opacity(0.38), radius: 10, y: 4)
                }
                .handTarget("pause_resume", hovered: hoveredGlobalTarget)

                Button(action: { SoundEngine.shared.playClick(); onQuit() }) {
                    HStack(spacing: 8) {
                        BundleImage.swiftUIImage(named: "ui_gamepad")
                            .resizable().scaledToFit().frame(width: 36, height: 32)
                            .padding(.vertical, -4)
                        Text("다른 놀이")
                            .font(AppFont.swiftUIFont(size: 21))
                    }
                    .foregroundStyle(.white)
                    .shadow(color: Color(red: 0.035, green: 0.306, blue: 0.282).opacity(0.55), radius: 0, y: 2)
                    .frame(width: 220, height: 50)
                    .background(
                        LinearGradient(
                            colors: [
                                Color(red: 0.235, green: 0.847, blue: 0.792),
                                Color(red: 0.075, green: 0.620, blue: 0.573),
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        ),
                        in: Capsule()
                    )
                    .overlay(Capsule().stroke(.white.opacity(0.78), lineWidth: 2.5))
                    .shadow(color: Color(red: 0.075, green: 0.620, blue: 0.573).opacity(0.34), radius: 10, y: 4)
                }
                .handTarget("pause_quit", hovered: hoveredGlobalTarget)
            }
            .padding(28)
            .background(.white, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
            .shadow(color: .black.opacity(0.2), radius: 20, y: 10)
        }
    }
}

struct CameraPermissionNoticeView: View {
    let onTouchPlay: () -> Void
    @State private var holding = false

    private let accent = Color(red: 0.26, green: 0.77, blue: 0.86)

    var body: some View {
        ZStack {
            Color(red: 0.97, green: 0.98, blue: 0.99).ignoresSafeArea()
            VStack(spacing: 12) {
                HStack(spacing: -14) {
                    BundleImage.swiftUIImage(named: "momo").resizable().scaledToFit().frame(height: 100)
                    BundleImage.swiftUIImage(named: "popo").resizable().scaledToFit().frame(height: 100)
                }
                Text("카메라를 켜야 몸으로 놀 수 있어요")
                    .font(AppFont.swiftUIFont(size: 26))
                    .foregroundStyle(Color(red: 0.153, green: 0.196, blue: 0.267))
                Text("보호자님, 설정에서 카메라를 허용해 주세요")
                    .font(AppFont.swiftUIFont(size: 16))
                    .foregroundStyle(Color(red: 0.35, green: 0.42, blue: 0.52))
                HStack(spacing: 14) {
                    HStack(spacing: 8) {
                        BundleImage.swiftUIImage(named: "ui_gear")
                            .resizable().scaledToFit().frame(width: 22, height: 22)
                        Text(holding ? "계속 누르고 있어요..." : "설정 열기 (어른이 2초 꾹)")
                            .font(AppFont.swiftUIFont(size: 17))
                            .foregroundStyle(.white)
                    }
                    .frame(width: 266, height: 50)
                    .background {
                        GeometryReader { g in
                            ZStack(alignment: .leading) {
                                Rectangle().fill(accent.opacity(0.55))
                                Rectangle().fill(accent).frame(width: holding ? g.size.width : 0)
                            }
                        }
                    }
                    .clipShape(Capsule())
                    .overlay(Capsule().stroke(.white.opacity(0.78), lineWidth: 2.5))
                    .onLongPressGesture(minimumDuration: 2, perform: openSettings, onPressingChanged: { pressing in
                        withAnimation(pressing ? .linear(duration: 2) : .easeOut(duration: 0.2)) { holding = pressing }
                    })

                    Button(action: { SoundEngine.shared.playClick(); onTouchPlay() }) {
                        HStack(spacing: 7) {
                            BundleImage.swiftUIImage(named: "ui_hand")
                                .resizable().scaledToFit().frame(width: 22, height: 22)
                            Text("터치로 놀기")
                                .font(AppFont.swiftUIFont(size: 19))
                                .foregroundStyle(Color(red: 0.153, green: 0.196, blue: 0.267))
                        }
                        .frame(width: 190, height: 50)
                        .background(Color(white: 0.92), in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
                .padding(.top, 6)
            }
        }
    }

    private func openSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }
}
