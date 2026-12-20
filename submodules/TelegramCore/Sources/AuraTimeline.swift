// SPDX-License-Identifier: GPL-3.0-only
import Foundation

/// Gregorian civil days, independent of DST and of the system calendar's era.
public struct AuraTimeline: Codable {
    public struct Version: Codable {
        public let text: String
        public let time: Date
    }
    public struct Day: Codable {
        public var received = 0
        public var sent = 0
        public var both: Bool { self.received > 0 && self.sent > 0 }
    }
    private var seen: [Int32:Int] = [:]
    private var versions: [Int32:[Version]] = [:]
    public private(set) var days: [Int:Day] = [:]
    public init() {}

    /// One notification at most. Only schedule tomorrow after today's send.
    public static func reminderTime(now: Date, sentToday: Bool, hoursBeforeReset: Int) -> Date {
        let start = floor(now.timeIntervalSince1970 / 86400) * 86400
        let lead = Double(min(12, max(1, hoursBeforeReset))) * 3600
        let reset = start + (sentToday ? 172800 : 86400)
        return Date(timeIntervalSince1970: min(reset - 1, max(now.timeIntervalSince1970 + 60, reset - lead)))
    }

    public static func day(_ date: Date, zone: TimeZone = .current) -> Int {
        return Int(floor((date.timeIntervalSince1970 + Double(zone.secondsFromGMT(for:date))) / 86400.0))
    }
    public static func fullSpan(_ days: [Int: Day], ending today: Int) -> Int {
        let earliest = days.keys.min() ?? today
        return max(1, (today - earliest + 7) / 7)
    }

    public static func buckets(_ days: [Int: Day], ending today: Int, span: Int) -> [Day] {
        let width = max(1, span)
        var buckets = Array(repeating: Day(), count: 7)
        for (day, activity) in days where day <= today {
            let distance = (today - day) / width
            guard distance < buckets.count else { continue }
            buckets[6 - distance].sent += activity.sent
            buckets[6 - distance].received += activity.received
        }
        return buckets
    }

    public func streak(today: Int) -> Int {
        var cursor = self.days[today]?.both == true ? today : today - 1
        let last = cursor
        while self.days[cursor]?.both == true { cursor -= 1 }
        return last - cursor
    }
    public var count: Int { self.seen.count }
    public var hasText: Bool { !self.versions.isEmpty }
    public func contains(_ id:Int32) -> Bool { self.seen[id] != nil }
    public func history(_ id: Int32) -> [Version] { self.versions[id] ?? [] }
    public mutating func removeText(_ id: Int32) { self.versions[id] = nil }
    public mutating func clearText() { self.versions.removeAll() }

    @discardableResult public mutating func record(id:Int32, date:Date, incoming:Bool, text:String? = nil, edited:Bool = false) -> Bool {
        guard id > 0 else { return false }
        let day = Self.day(date)
        var changed = false
        if self.seen[id] == nil {
            if self.seen.count >= 30000 {
                // Prune complete old days, never count a replay twice.
                let first = self.seen.values.min() ?? day
                if day <= first { return false }
                self.days[first] = nil
                self.seen = self.seen.filter { $0.value > first }
                self.versions = self.versions.filter { self.seen[$0.key] != nil }
            }
            self.seen[id] = day
            var value = self.days[day] ?? Day()
            if incoming { value.received += 1 } else { value.sent += 1 }
            self.days[day] = value
            changed = true
        }
        if let text, !text.isEmpty, text.utf8.count <= 16384 {
            var entries = self.versions[id] ?? []
            if entries.isEmpty || (edited && entries.last?.text != text) {
                if entries.isEmpty && self.versions.count >= 300, let oldest = self.versions.keys.min() {
                    if id < oldest { return changed }
                    self.versions[oldest] = nil
                }
                entries.append(Version(text:text,time:Date()))
                self.versions[id] = Array(entries.suffix(6))
                changed = true
            }
        }
        return changed
    }
}
