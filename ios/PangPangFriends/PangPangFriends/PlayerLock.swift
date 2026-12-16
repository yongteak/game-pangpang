import Foundation

/// 사람 고정(락인): 보이는 모든 사람을 따로 추적하고, 1P/2P 자리는 그중 한 명에게만 연결합니다.
/// 웹의 src/playerLock.js와 같은 규칙이며 tests/player_lock_scenarios.json으로 함께 검증합니다.
/// 거리와 크기 단위는 몸통 길이입니다.
final class PlayerLock {
    enum Phase: String {
        case menu, ready, play, pause
    }

    struct Body {
        /// 호출한 쪽의 감지 결과 배열에서의 위치
        let index: Int
        /// 화면 비율 0~1 좌표의 어깨 중심과 몸통 길이
        let x: Double
        let y: Double
        let size: Double
        let handsUp: Bool
        var overlapped = false
    }

    struct Assignment {
        let slotId: Int
        let trackId: Int
        let body: Body
    }

    /// own은 자기 자리 안, side는 어느 자리든 안쪽, any는 화면 어디서나 자리를 얻습니다.
    private enum ZoneRule { case own, side, any }
    /// 이미 주인이 있는 자리를 만세로 넘겨받을 수 있는 조건
    private enum Takeover { case handsDown, gone, never }

    private struct Policy {
        let zone: ZoneRule
        let autoFill: Bool
        let takeover: Takeover
        let releaseAfter: Double
    }

    private final class Track {
        let id: Int
        var x: Double
        var y: Double
        var size: Double
        var vx = 0.0
        var vy = 0.0
        var lastSeen: Double
        var upTime = 0.0
        var mustLower = false
        var body: Body?

        init(id: Int, body: Body, now: Double) {
            self.id = id
            self.x = body.x
            self.y = body.y
            self.size = body.size
            self.lastSeen = now
            self.body = body
        }
    }

    private static let exitMargin = 0.05
    private static let claimHold = 0.6
    private static let goneAfter = 0.5
    private static let bystanderTTL = 1.0
    private static let gateBase = 0.6
    private static let gateGrowth = 4.0
    private static let gateMax = 2.5
    private static let sizeWeight = 0.5
    private static let returnMaxSizeLog = 0.35
    private static let heldBonus = 0.35
    private static let predictMax = 0.3

    private var tracks: [Track] = []
    private var slots: [Track?] = [nil, nil]
    private var nextId = 1
    private var lastTime: Double?
    private var lastPhase: Phase?

    /// 자리 주인이 한 명 이상이고 모두 지금 보이는지
    var partyPresent: Bool {
        let held = slots.compactMap { $0 }
        return !held.isEmpty && held.allSatisfy { $0.body != nil }
    }

    func reset() {
        tracks = []
        slots = [nil, nil]
        lastTime = nil
        lastPhase = nil
    }

    /// 보호자가 직접 이어하기를 누르면 떠난 사람의 자리를 비웁니다.
    func releaseGone() {
        guard let lastTime else { return }
        for i in slots.indices {
            if let t = slots[i], lastTime - t.lastSeen > Self.goneAfter { slots[i] = nil }
        }
    }

    /// 자리 주인과 얼마나 가까운지. 겹친 사람 중 주인을 남기는 데 씁니다.
    func affinity(_ body: Body, now: Double, aspect: Double) -> Double {
        slots.compactMap { $0 }.map { cost($0, body, now, aspect) }.min() ?? .infinity
    }

    /// 지금 보이는 자리 주인만 돌려줍니다.
    func assign(_ bodies: [Body], now: Double, phase: Phase, players: Int, aspect: Double) -> [Assignment] {
        let policy = Self.policy(for: phase)
        let dt = lastTime.map { max(0, min(0.1, now - $0)) } ?? 0
        lastTime = now
        for i in slots.indices where i >= players { slots[i] = nil }

        // 단계가 바뀌기 전부터 들고 있던 손은 만세로 치지 않습니다.
        if phase != lastPhase {
            lastPhase = phase
            for t in tracks {
                t.mustLower = t.upTime > 0
                t.upTime = 0
            }
        }

        matchTracks(bodies, now, dt, aspect)
        releaseSlots(policy, players, now)
        tracks.removeAll { !isHeld($0) && now - $0.lastSeen > Self.bystanderTTL }

        let zones = Self.zones(players)
        for i in 0..<players { claimSlot(i, policy, policy.zone == .any ? [0...1] : [zones[i]], now) }
        if policy.zone == .side {
            for i in 0..<players { claimSlot(i, policy, zones, now) }
        }

        return slots.enumerated().compactMap { i, t in
            guard let t, let body = t.body else { return nil }
            return Assignment(slotId: i, trackId: t.id, body: body)
        }
    }

    private static func policy(for phase: Phase) -> Policy {
        switch phase {
        case .menu: return Policy(zone: .any, autoFill: true, takeover: .handsDown, releaseAfter: 1.2)
        case .ready: return Policy(zone: .own, autoFill: true, takeover: .handsDown, releaseAfter: 1.2)
        case .play: return Policy(zone: .side, autoFill: false, takeover: .never, releaseAfter: .infinity)
        case .pause: return Policy(zone: .side, autoFill: false, takeover: .gone, releaseAfter: .infinity)
        }
    }

    private static func zones(_ players: Int) -> [ClosedRange<Double>] {
        players == 1 ? [0.2...0.8] : [0.08...0.5, 0.5...0.92]
    }

    private func isHeld(_ track: Track) -> Bool {
        slots.contains { $0 === track }
    }

    private func cost(_ track: Track, _ body: Body, _ now: Double, _ aspect: Double) -> Double {
        let gap = now - track.lastSeen
        let lead = min(gap, Self.predictMax)
        let dx = (body.x - track.x - track.vx * lead) * aspect
        let dy = body.y - track.y - track.vy * lead
        let dist = hypot(dx, dy) / track.size
        let sizeLog = abs(log(body.size / track.size))
        if dist > min(Self.gateBase + Self.gateGrowth * gap, Self.gateMax) { return .infinity }
        if gap > Self.goneAfter && (body.overlapped || sizeLog > Self.returnMaxSizeLog) { return .infinity }
        return dist + Self.sizeWeight * sizeLog
    }

    private func matchTracks(_ bodies: [Body], _ now: Double, _ dt: Double, _ aspect: Double) {
        var pairs: [(track: Track, bodyAt: Int, cost: Double)] = []
        for track in tracks {
            track.body = nil
            let bonus = isHeld(track) ? Self.heldBonus : 0
            for (i, body) in bodies.enumerated() {
                let c = cost(track, body, now, aspect)
                if c < .infinity { pairs.append((track, i, c - bonus)) }
            }
        }
        pairs.sort { $0.cost < $1.cost }

        var taken = Set<Int>()
        for pair in pairs where pair.track.body == nil && !taken.contains(pair.bodyAt) {
            taken.insert(pair.bodyAt)
            follow(pair.track, bodies[pair.bodyAt], now, dt)
        }
        for (i, body) in bodies.enumerated() where !taken.contains(i) {
            tracks.append(Track(id: nextId, body: body, now: now))
            nextId += 1
        }
    }

    private func follow(_ track: Track, _ body: Body, _ now: Double, _ dt: Double) {
        let gap = now - track.lastSeen
        if gap > Self.predictMax {
            track.vx = 0
            track.vy = 0
        } else if gap > 0 {
            track.vx += ((body.x - track.x) / gap - track.vx) * 0.4
            track.vy += ((body.y - track.y) / gap - track.vy) * 0.4
        }
        track.x = body.x
        track.y = body.y
        track.size += (body.size - track.size) * 0.15
        track.lastSeen = now
        if !body.handsUp { track.mustLower = false }
        let raised = body.handsUp && !track.mustLower
        track.upTime = raised ? min(track.upTime + dt, 1) : max(0, track.upTime - dt * 3)
        track.body = body
    }

    private func releaseSlots(_ policy: Policy, _ players: Int, _ now: Double) {
        let zones = Self.zones(players)
        for i in 0..<players {
            guard let t = slots[i] else { continue }
            let leftZone = policy.zone == .own
                && (t.x < zones[i].lowerBound - Self.exitMargin || t.x > zones[i].upperBound + Self.exitMargin)
            if leftZone || now - t.lastSeen > policy.releaseAfter { slots[i] = nil }
        }
    }

    private func claimSlot(_ i: Int, _ policy: Policy, _ zones: [ClosedRange<Double>], _ now: Double) {
        let holder = slots[i]
        if let holder, !canTakeOver(holder, policy, now) { return }

        let free = tracks.filter { t in
            guard let body = t.body, !body.overlapped, !isHeld(t) else { return false }
            return zones.contains { $0.contains(t.x) }
        }
        let raised = free.filter { $0.upTime >= Self.claimHold }
        let pool = !raised.isEmpty || holder != nil || !policy.autoFill ? raised : free
        if let pick = pool.max(by: { $0.size < $1.size }) { slots[i] = pick }
    }

    private func canTakeOver(_ holder: Track, _ policy: Policy, _ now: Double) -> Bool {
        switch policy.takeover {
        case .never: return false
        case .gone: return now - holder.lastSeen > Self.goneAfter
        case .handsDown:
            if now - holder.lastSeen > Self.goneAfter { return true }
            guard let body = holder.body else { return false }
            return !body.handsUp && holder.upTime <= 0
        }
    }
}
