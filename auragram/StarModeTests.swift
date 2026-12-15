// SPDX-License-Identifier: GPL-3.0-only
import Foundation

@main
struct StarModeTests {
    static func main() {
        let a = Int64.random(in: 1_000_000_000_000 ... 2_000_000_000_000)
        let b = a + 1
        defer {
            for id in [a, b] {
                AuraStarMode.clear(id)
                UserDefaults.standard.removeObject(forKey: "auragram.visual.v1.\(id).pay")
            }
        }
        for id: Int64 in [0, -1] {
            AuraStarMode.setReal(id, true)
            AuraStarMode.remember(id, title: "Test", amount: 10)
            precondition(!AuraStarMode.real(id) && AuraStarMode.previews(id).isEmpty)
        }
        precondition(!AuraStarMode.real(a))
        AuraStarMode.setReal(a, true)
        precondition(AuraStarMode.real(a) && !AuraStarMode.real(b))
        AuraStarMode.remember(a, title: "Test", amount: 10)
        AuraStarMode.setReal(a, false)
        AuraStarMode.remember(a, title: "Zero", amount: 0)
        AuraStarMode.remember(a, title: "Invalid", amount: -1)
        precondition(AuraStarMode.previews(a).isEmpty)
        for i: Int64 in 1 ... 25 {
            AuraStarMode.remember(a, title: "Подписка", amount: i)
        }
        AuraStarMode.remember(a, title: "Подписка", amount: 7)
        let prices = AuraStarMode.previews(a).map { $0.amount }
        precondition(prices.count == 20 && prices.first == 7 && prices.last == 6 && Set(prices).count == 20)
        precondition(AuraStarMode.previews(b).isEmpty)
        AuraStarMode.clear(a)
        precondition(AuraStarMode.previews(a).isEmpty && !AuraStarMode.real(a))
        print("STAR_MODE_OK")
    }
}
