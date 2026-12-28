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
                UserDefaults.standard.removeObject(forKey: "auragram.visual.v1.\(id).wallet")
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
        let data = Data([1, 2, 3])
        func buy(_ token: String, _ amount: Int64) -> AuraStarMode.PurchaseResult {
            AuraStarMode.buy(a, token: token, title: "Gift", amount: amount, payload: data)
        }
        AuraStarMode.setBalance(a, amount: 100)
        precondition(buy("gift", 25) == .added && AuraStarMode.balance(a) == 75)
        precondition(buy("gift", 25) == .duplicate && AuraStarMode.balance(a) == 75)
        precondition(buy("other", 80) == .insufficient && buy("invalid", -1) == .unavailable)
        AuraStarMode.setBalance(a, amount: 900, onlyIfNew: true)
        precondition(AuraStarMode.balance(a) == 75 && AuraStarMode.balance(b) == 0)
        precondition(AuraStarMode.purchases(a).first?.payload == data && AuraStarMode.purchases(b).isEmpty)
        AuraStarMode.setReal(a, true)
        precondition(buy("real", 1) == .unavailable)
        AuraStarMode.setReal(a, false)
        precondition(AuraStarMode.setVisible(a, token: "gift", visible: false))
        precondition(!AuraStarMode.setVisible(b, token: "gift", visible: true))
        precondition(AuraStarMode.purchases(a).first?.hidden == true)
        precondition(AuraStarMode.setVisible(a, token: "gift", visible: true))
        precondition(AuraStarMode.purchases(a).first?.hidden == false)
        AuraStarMode.remove(a, token: "gift")
        precondition(AuraStarMode.purchases(a).isEmpty && AuraStarMode.balance(a) == 75)
        precondition(buy("new", 75) == .added && AuraStarMode.balance(a) == 0)
        AuraStarMode.setBalance(b, amount: 100)
        DispatchQueue.concurrentPerform(iterations: 16) { i in
            _ = AuraStarMode.buy(b, token: String(i), title: "Test", amount: 25, payload: data)
        }
        precondition(AuraStarMode.balance(b) == 0 && AuraStarMode.purchases(b).count == 4)
        precondition(AuraStarMode.purchases(a).first?.token == "new")
        AuraStarMode.setBalance(b, amount: -1)
        AuraStarMode.setBalance(b, amount: 1_000_000_000)
        precondition(AuraStarMode.balance(b) == 0)
        let items = AuraStarMode.purchases(a)
        let style = [2,1,3]
        AuraStarMode.setReal(a, false)
        AuraStarMode.setBalance(a, amount: 349)
        precondition(AuraStarMode.quote(a, card: style) == 350)
        precondition(AuraStarMode.craft(a, card: style, expected: 350) == .insufficient)
        precondition(AuraStarMode.balance(a) == 349)
        AuraStarMode.setBalance(a, amount: 500)
        precondition(AuraStarMode.craft(a, card: style, expected: 0) == .unavailable)
        precondition(AuraStarMode.craft(a, card: style, expected: 350) == .added)
        precondition(AuraStarMode.craft(a, card: style, expected: 350) == .unavailable)
        precondition(AuraStarMode.card(a) == style && AuraStarMode.balance(a) == 150)
        precondition(AuraStarMode.card(b) == [0,0,0] && AuraStarMode.quote(b, card: style) == 350)
        precondition(AuraStarMode.quote(a, card: [-1,0,0]) == nil)
        precondition(AuraStarMode.craft(a, card: [0,0,0], expected: 0) == .added)
        precondition(AuraStarMode.craft(a, card: style, expected: 0) == .added)
        precondition(AuraStarMode.purchases(a) == items && AuraStarMode.balance(a) == 150)
        AuraStarMode.setReal(a, true)
        precondition(AuraStarMode.craft(a, card: [0,0,0], expected: 0) == .unavailable)
        print("STAR_MODE_OK")
    }
}
