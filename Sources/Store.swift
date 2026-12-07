import Foundation
import SwiftUI

@MainActor
final class Store: ObservableObject {
    @Published var data: AppData {
        didSet { save() }
    }

    private let fileURL: URL

    init() {
        let base = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        fileURL = base.appendingPathComponent("tiangong-helper.json")
        if let raw = try? Data(contentsOf: fileURL),
           let decoded = try? JSONDecoder.tjh.decode(AppData.self, from: raw) {
            data = decoded
        } else {
            data = AppData()
        }
    }

    private func save() {
        guard let raw = try? JSONEncoder.tjh.encode(data) else { return }
        try? raw.write(to: fileURL, options: .atomic)
    }

    // MARK: - 周次

    var currentWeek: Int {
        let calendar = Calendar(identifier: .gregorian)
        let start = calendar.startOfDay(for: data.semester.startDate)
        let today = calendar.startOfDay(for: Date())
        let days = calendar.dateComponents([.day], from: start, to: today).day ?? 0
        if days < 0 { return 1 }
        return days / 7 + 1
    }

    func week(for date: Date) -> Int {
        let calendar = Calendar(identifier: .gregorian)
        let start = calendar.startOfDay(for: data.semester.startDate)
        let day = calendar.startOfDay(for: date)
        let days = calendar.dateComponents([.day], from: start, to: day).day ?? 0
        if days < 0 { return 1 }
        return days / 7 + 1
    }

    func date(forWeekday weekday: Int, inWeek week: Int) -> Date? {
        let calendar = Calendar(identifier: .gregorian)
        let start = calendar.startOfDay(for: data.semester.startDate)
        let offset = (week - 1) * 7 + (weekday - 1)
        return calendar.date(byAdding: .day, value: offset, to: start)
    }

    func courses(onWeekday weekday: Int, inWeek week: Int) -> [Course] {
        data.courses
            .filter { $0.weekday == weekday && $0.active(inWeek: week) }
            .sorted { $0.startPeriod < $1.startPeriod }
    }

    func courses(on date: Date) -> [Course] {
        let calendar = Calendar(identifier: .gregorian)
        let weekdayValue = calendar.component(.weekday, from: date) // 1 = 周日
        let weekday = weekdayValue == 1 ? 7 : weekdayValue - 1
        return courses(onWeekday: weekday, inWeek: week(for: date))
    }

    // MARK: - 编辑

    func upsert(_ course: Course) {
        if let index = data.courses.firstIndex(where: { $0.id == course.id }) {
            data.courses[index] = course
        } else {
            data.courses.append(course)
        }
    }

    func delete(_ course: Course) {
        data.courses.removeAll { $0.id == course.id }
    }

    func replaceCourses(_ courses: [Course], append: Bool) {
        if append {
            data.courses.append(contentsOf: courses)
        } else {
            data.courses = courses
        }
    }

    func reset() {
        data = AppData()
    }

    /// 首次打开先用一套示例课表把界面跑起来，导入真实课表前方便核对排版
    func loadSample() {
        data.courses = [
            Course(name: "高分子物理", teacher: "", room: "材料楼 A301",
                   weekday: 1, startPeriod: 1, endPeriod: 2,
                   startWeek: 1, endWeek: 16, weekType: .all, colorIndex: 0),
            Course(name: "化工原理", teacher: "", room: "材料楼 B204",
                   weekday: 1, startPeriod: 3, endPeriod: 4,
                   startWeek: 1, endWeek: 16, weekType: .all, colorIndex: 1),
            Course(name: "专业英语", teacher: "", room: "外语楼 305",
                   weekday: 2, startPeriod: 5, endPeriod: 6,
                   startWeek: 1, endWeek: 12, weekType: .all, colorIndex: 2),
            Course(name: "分离膜技术", teacher: "", room: "材料楼 A410",
                   weekday: 3, startPeriod: 1, endPeriod: 2,
                   startWeek: 1, endWeek: 16, weekType: .odd, colorIndex: 3),
            Course(name: "大学物理实验", teacher: "", room: "实验楼 2 层",
                   weekday: 4, startPeriod: 7, endPeriod: 8,
                   startWeek: 2, endWeek: 14, weekType: .all, colorIndex: 4),
            Course(name: "体育（羽毛球）", teacher: "", room: "风雨操场",
                   weekday: 5, startPeriod: 3, endPeriod: 4,
                   startWeek: 1, endWeek: 16, weekType: .even, colorIndex: 5)
        ]
    }
}

extension JSONEncoder {
    static let tjh: JSONEncoder = {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .iso8601
        e.outputFormatting = .prettyPrinted
        return e
    }()
}

extension JSONDecoder {
    static let tjh: JSONDecoder = {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return d
    }()
}

// MARK: - 配色

enum Palette {
    static let colors: [Color] = [
        Color(red: 0.42, green: 0.30, blue: 0.60),
        Color(red: 0.20, green: 0.50, blue: 0.72),
        Color(red: 0.18, green: 0.60, blue: 0.50),
        Color(red: 0.85, green: 0.50, blue: 0.20),
        Color(red: 0.80, green: 0.32, blue: 0.38),
        Color(red: 0.35, green: 0.40, blue: 0.70),
        Color(red: 0.55, green: 0.55, blue: 0.22),
        Color(red: 0.62, green: 0.36, blue: 0.62)
    ]

    static func color(_ index: Int) -> Color {
        colors[((index % colors.count) + colors.count) % colors.count]
    }
}
