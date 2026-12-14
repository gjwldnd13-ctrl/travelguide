import Foundation

/// 제주 현지 시각으로 예상 방문 구간과 장소의 주간 운영시간을 비교한다.
enum OpeningHoursWarning: String {
    case unverified = "운영시간 확인 필요"
    case closedAtArrival = "도착 시 운영시간 아님"
    case closesDuringVisit = "체류 중 마감"

    static let jejuCalendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Seoul")!
        return calendar
    }()

    private static let weekdays = ["sun", "mon", "tue", "wed", "thu", "fri", "sat"]

    static func evaluate(_ hours: Place.OpeningHours?, arrival: Date, departure: Date) -> Self? {
        guard let hours else { return .unverified }
        if hours.status == "alwaysOpen" { return nil }
        guard hours.status == "weekly", !hours.intervals.isEmpty, arrival <= departure else { return .unverified }

        let calendar = jejuCalendar
        let firstDay = calendar.startOfDay(for: arrival)
        let lastDay = calendar.startOfDay(for: departure)
        let dayCount = calendar.dateComponents([.day], from: firstDay, to: lastDay).day ?? 0
        var windows: [DateInterval] = []
        for interval in hours.intervals {
            guard !interval.weekdays.isEmpty, interval.weekdays.allSatisfy(weekdays.contains),
                  let opening = clockMinutes(interval.opensAt), opening < 24 * 60,
                  let closing = clockMinutes(interval.closesAt), opening != closing else { return .unverified }
            let endMinutes = closing < opening ? closing + 24 * 60 : closing

            // 전날 개장해 자정을 넘기는 운영 구간도 도착일에 적용한다.
            for offset in -1...dayCount {
                guard let day = calendar.date(byAdding: .day, value: offset, to: firstDay),
                      interval.weekdays.contains(weekdays[calendar.component(.weekday, from: day) - 1]),
                      let start = calendar.date(byAdding: .minute, value: opening, to: day),
                      let end = calendar.date(byAdding: .minute, value: endMinutes, to: day) else { continue }
                windows.append(DateInterval(start: start, end: end))
            }
        }

        var openUntil = arrival
        for window in windows.sorted(by: { $0.start < $1.start }) {
            if window.start > openUntil { break }
            if window.end > openUntil {
                openUntil = window.end
                if openUntil >= departure { return nil }
            }
        }
        return openUntil > arrival ? .closesDuringVisit : .closedAtArrival
    }

    private static func clockMinutes(_ value: String) -> Int? {
        let parts = value.split(separator: ":", omittingEmptySubsequences: false)
        guard parts.count == 2, parts.allSatisfy({ $0.utf8.count == 2 && $0.utf8.allSatisfy((48...57).contains) }),
              let hour = Int(parts[0]), let minute = Int(parts[1]),
              (0...59).contains(minute),
              (0...23).contains(hour) || (hour == 24 && minute == 0) else { return nil }
        return hour * 60 + minute
    }
}
