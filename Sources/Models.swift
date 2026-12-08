import Foundation

enum WeekType: String, Codable, CaseIterable, Identifiable {
    case all = "每周"
    case odd = "单周"
    case even = "双周"

    var id: String { rawValue }
}

struct Course: Codable, Identifiable, Hashable {
    var id: UUID = UUID()
    var name: String
    var teacher: String = ""
    var room: String = ""
    var weekday: Int = 1          // 1 = 周一 ... 7 = 周日
    var startPeriod: Int = 1
    var endPeriod: Int = 2
    var startWeek: Int = 1
    var endWeek: Int = 16
    var weekType: WeekType = .all
    var colorIndex: Int = 0

    func active(inWeek week: Int) -> Bool {
        guard week >= startWeek && week <= endWeek else { return false }
        switch weekType {
        case .all: return true
        case .odd: return week % 2 == 1
        case .even: return week % 2 == 0
        }
    }
}

struct PeriodTime: Codable, Identifiable, Hashable {
    var id: UUID = UUID()
    var index: Int
    var start: String
    var end: String
}

struct Semester: Codable {
    var name: String = "本学期"
    var startDate: Date = Semester.suggestedStartDate()
    var totalWeeks: Int = 18
    var periods: [PeriodTime] = Semester.defaultPeriods()

    static func defaultPeriods() -> [PeriodTime] {
        [
            PeriodTime(index: 1, start: "08:00", end: "08:45"),
            PeriodTime(index: 2, start: "08:55", end: "09:40"),
            PeriodTime(index: 3, start: "10:00", end: "10:45"),
            PeriodTime(index: 4, start: "10:55", end: "11:40"),
            PeriodTime(index: 5, start: "14:00", end: "14:45"),
            PeriodTime(index: 6, start: "14:55", end: "15:40"),
            PeriodTime(index: 7, start: "16:00", end: "16:45"),
            PeriodTime(index: 8, start: "16:55", end: "17:40"),
            PeriodTime(index: 9, start: "18:30", end: "19:15"),
            PeriodTime(index: 10, start: "19:25", end: "20:10"),
            PeriodTime(index: 11, start: "20:20", end: "21:05")
        ]
    }

    /// 取最近一个星期一作为默认开学日期，用户可在设置里改
    static func suggestedStartDate() -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.firstWeekday = 2
        let today = calendar.startOfDay(for: Date())
        let weekday = calendar.component(.weekday, from: today) // 1 = 周日
        let offset = weekday == 1 ? -6 : (2 - weekday)
        return calendar.date(byAdding: .day, value: offset, to: today) ?? today
    }
}

struct AppData: Codable {
    var semester: Semester = Semester()
    var courses: [Course] = []
    var card: CardEndpoint?
    var cardCache: CardCache?
    var electricity: CardEndpoint?
    var electricityCache: CardCache?
    var bills: BillEndpoint?
    var billCache: BillCache?
}

extension Course {
    var periodText: String {
        startPeriod == endPeriod ? "第\(startPeriod)节" : "第\(startPeriod)-\(endPeriod)节"
    }

    var weekText: String {
        if startWeek == endWeek { return "第\(startWeek)周" }
        return "\(startWeek)-\(endWeek)周 \(weekType.rawValue)"
    }
}

extension Date {
    static let dayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "M月d日 EEE"
        return f
    }()

    static let shortDayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "M/d"
        return f
    }()
}
