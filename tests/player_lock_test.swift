// 실행: swiftc ios/PangPangFriends/PangPangFriends/PlayerLock.swift tests/player_lock_test.swift -o /tmp/player_lock_test && /tmp/player_lock_test
import Foundation

private struct Scenario: Decodable {
    struct Person: Decodable {
        let who: String
        let x: Double
        let toX: Double?
        let y: Double?
        let size: Double?
        let up: Bool?
        let overlapped: Bool?
    }
    struct Step: Decodable {
        let phase: String
        let sec: Double
        let releaseGone: Bool?
        let people: [Person]
        let expect: [String?]
        let present: Bool?
    }
    let name: String
    let players: Int
    let steps: [Step]
}

@main
struct PlayerLockTest {
    static func main() throws {
        let path = CommandLine.arguments.dropFirst().first ?? "tests/player_lock_scenarios.json"
        let scenarios = try JSONDecoder().decode([Scenario].self, from: Data(contentsOf: URL(fileURLWithPath: path)))
        var failures = 0
        for s in scenarios {
            let lock = PlayerLock()
            var now = 0.0
            var problems: [String] = []
            for (n, step) in s.steps.enumerated() {
                if step.releaseGone == true { lock.releaseGone() }
                let frames = max(1, Int((step.sec * 30).rounded()))
                var result: [PlayerLock.Assignment] = []
                for f in 1...frames {
                    now += 1.0 / 30
                    let bodies = step.people.enumerated().map { i, p in
                        PlayerLock.Body(
                            index: i,
                            x: p.x + ((p.toX ?? p.x) - p.x) * Double(f) / Double(frames),
                            y: p.y ?? 0.45,
                            size: p.size ?? 0.22,
                            handsUp: p.up ?? false,
                            overlapped: p.overlapped ?? false
                        )
                    }
                    result = lock.assign(bodies, now: now, phase: PlayerLock.Phase(rawValue: step.phase)!, players: s.players, aspect: 16.0 / 9)
                }
                let got = step.expect.indices.map { slot in
                    result.first { $0.slotId == slot }.map { step.people[$0.body.index].who }
                }
                if got != step.expect { problems.append("step \(n + 1): \(got) != \(step.expect)") }
                if let present = step.present, present != lock.partyPresent { problems.append("step \(n + 1): present \(lock.partyPresent)") }
            }
            print(problems.isEmpty ? "ok   \(s.name)" : "FAIL \(s.name) \(problems)")
            if !problems.isEmpty { failures += 1 }
        }
        print("\(scenarios.count - failures)/\(scenarios.count) passed")
        exit(failures == 0 ? 0 : 1)
    }
}
