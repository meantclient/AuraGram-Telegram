// SPDX-License-Identifier: GPL-3.0-only
// swiftc submodules/TelegramCore/Sources/AuraTimeline.swift auragram/TimelineTests.swift -o /tmp/auragram-tests
import Foundation

@main
struct TimelineTests {
    static func main() throws {
        let utc = Date(timeIntervalSince1970: 86400)
        precondition(AuraTimeline.reminderTime(now: utc, sentToday: false, hoursBeforeReset: 3).timeIntervalSince(utc) == 75600)
        precondition(AuraTimeline.reminderTime(now: utc, sentToday: true, hoursBeforeReset: 1).timeIntervalSince(utc) == 169200)
        precondition(AuraTimeline.reminderTime(now: utc.addingTimeInterval(85000), sentToday: false, hoursBeforeReset: 3).timeIntervalSince(utc) == 85060)
        var state = AuraTimeline()
        let midday = Date(timeIntervalSince1970: 1759348800)
        let today = AuraTimeline.day(midday)
        for day in 0..<3 {
            let when = midday.addingTimeInterval(Double(day) * -86400)
            let id = Int32(1 + 2 * day)
            precondition(state.record(id:id,date:when,incoming:true,text:"A"))
            precondition(!state.record(id:id,date:when,incoming:true,text:"A"))
            precondition(state.record(id:id+1,date:when,incoming:false))
        }
        let weekly = AuraTimeline.buckets(state.days, ending: today, span: 1)
        precondition(weekly.count == 7 && weekly[3].sent == 0 && weekly[4].both && weekly[6].both)
        let monthly = AuraTimeline.buckets(state.days, ending: today, span: 4)
        precondition(monthly[6].sent == 3 && monthly[6].received == 3 && monthly[5].sent == 0)
        let boundary = AuraTimeline.buckets(state.days, ending: today + 4, span: 4)
        precondition(boundary[5].sent == 3 && boundary[6].received == 0)
        precondition(state.streak(today:today) == 3)
        precondition(state.streak(today:today + 1) == 3)
        precondition(state.streak(today:today + 2) == 0)
        let tomorrow = midday.addingTimeInterval(86400)
        state.record(id:7,date:tomorrow,incoming:false)
        precondition(state.streak(today:today + 1) == 3)
        state.record(id:8,date:tomorrow,incoming:true)
        precondition(state.streak(today:today + 1) == 4)
        for n in 1...9 { state.record(id:1,date:midday,incoming:true,text:String(n),edited:true) }
        precondition(state.history(1).map { $0.text } == ["4","5","6","7","8","9"])
        precondition(state.days[today]?.received == 1 && state.days[today]?.sent == 1)
        precondition(!state.record(id:0,date:midday,incoming:true))
        let encoded = try JSONEncoder().encode(state)
        var restored = try JSONDecoder().decode(AuraTimeline.self,from:encoded)
        precondition(restored.count == 8 && restored.streak(today:today + 1) == 4)
        restored.removeText(1)
        precondition(restored.history(1).isEmpty)
        restored.clearText()
        precondition(!restored.hasText && restored.days.count == 4)
        let zone = TimeZone(identifier:"America/New_York")!
        let format = ISO8601DateFormatter()
        let a = format.date(from:"2026-03-08T05:30:00Z")!
        let b = format.date(from:"2026-03-09T04:30:00Z")!
        precondition(AuraTimeline.day(b,zone:zone) - AuraTimeline.day(a,zone:zone) == 1)
        for i in 9...30010 {
            restored.record(id:Int32(i),date:tomorrow.addingTimeInterval(Double(i)),incoming:false)
        }
        precondition(restored.count <= 30000)
        precondition(AuraTimeline.fullSpan([:], ending: today) == 1)
        let span = AuraTimeline.fullSpan(restored.days, ending: today + 700)
        precondition(span > 31)
        let full = AuraTimeline.buckets(restored.days, ending: today + 700, span: span)
        precondition(full.count == 7 && full.reduce(0) { $0 + $1.received + $1.sent } == restored.count)
        precondition(AuraTimeline.buckets(restored.days, ending: today + 700, span: 4).allSatisfy { $0.sent + $0.received == 0 })
        print("PASS: duplicate delivery, reciprocal streak, midnight grace, skipped day, edit cap, persistence, erasure, DST, retention")
    }
}
