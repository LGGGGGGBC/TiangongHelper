import Foundation

enum ImportFormat: String, CaseIterable, Identifiable {
    case ics = "ICS 日历 (.ics)"
    case csv = "文本表格 (CSV)"

    var id: String { rawValue }
}

struct ImportResult {
    var courses: [Course]
    var warnings: [String]
}

enum Importer {
    // MARK: - 入口

    static func parse(text: String, format: ImportFormat, semester: Semester,
                      weekStart: Date) -> ImportResult {
        switch format {
        case .ics: return parseICS(text: text, semester: semester, weekStart: weekStart)
        case .csv: return parseCSV(text: text)
        }
    }

    // MARK: - ICS

    static func parseICS(text: String, semester: Semester, weekStart: Date) -> ImportResult {
        var courses: [Course] = []
        var warnings: [String] = []

        let unfolded = text
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
            .replacingOccurrences(of: "\n ", with: "")
            .replacingOccurrences(of: "\n\t", with: "")

        let lines = unfolded.components(separatedBy: "\n")
        var index = 0

        while index < lines.count {
            let line = lines[index]
            if line.uppercased().hasPrefix("BEGIN:VEVENT") {
                var block: [String] = []
                index += 1
                while index < lines.count, !lines[index].uppercased().hasPrefix("END:VEVENT") {
                    block.append(lines[index])
                    index += 1
                }
                if let course = makeCourse(fromEvent: block, semester: semester, weekStart: weekStart) {
                    courses.append(course)
                } else {
                    warnings.append("跳过 1 个无法解析的日程")
                }
            }
            index += 1
        }

        return ImportResult(courses: mergeDuplicates(courses), warnings: warnings)
    }

    private static func value(_ prefix: String, in block: [String]) -> String? {
        for line in block where line.uppercased().hasPrefix(prefix.uppercased()) {
            let parts = line.components(separatedBy: ":")
            if parts.count > 1 {
                return parts.dropFirst().joined(separator: ":")
            }
        }
        return nil
    }

    private static func makeCourse(fromEvent block: [String], semester: Semester,
                                   weekStart: Date) -> Course? {
        guard let summaryRaw = value("SUMMARY", in: block) else { return nil }
        let name = summaryRaw.replacingOccurrences(of: "\\,", with: ",").trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty, let startRaw = value("DTSTART", in: block) else { return nil }

        let location = value("LOCATION", in: block)?.trimmingCharacters(in: .whitespaces) ?? ""

        guard let startDate = parseICalDate(startRaw) else { return nil }
        let calendar = Calendar(identifier: .gregorian)
        let weekdayValue = calendar.component(.weekday, from: startDate)
        let weekday = weekdayValue == 1 ? 7 : weekdayValue - 1

        // 时间 -> 节次
        let startMinutes = calendar.component(.hour, from: startDate) * 60 + calendar.component(.minute, from: startDate)
        var endMinutes = startMinutes + 45
        if let endRaw = value("DTEND", in: block), let endDate = parseICalDate(endRaw) {
            endMinutes = calendar.component(.hour, from: endDate) * 60 + calendar.component(.minute, from: endDate)
        }

        let periods = semester.periods.sorted { $0.index < $1.index }
        guard let firstPeriod = nearestPeriod(toMinutes: startMinutes, in: periods) else { return nil }
        var lastPeriod = firstPeriod
        for period in periods where period.index >= firstPeriod {
            if let start = minutes(of: period.start), start < endMinutes - 5 {
                lastPeriod = max(lastPeriod, period.index)
            }
        }
        if lastPeriod < firstPeriod { lastPeriod = firstPeriod }

        // 周次
        let startWeek = weekNumber(for: startDate, weekStart: weekStart)
        var endWeek = startWeek
        var weekType: WeekType = .all

        if let rruleRaw = value("RRULE", in: block) {
            let rrule = rruleRaw.uppercased()
            if let countRange = rrule.range(of: "COUNT=") {
                let rest = rrule[countRange.upperBound...]
                let digits = rest.prefix { $0.isNumber }
                if let count = Int(digits), count > 0 {
                    endWeek = min(startWeek + count - 1, semester.totalWeeks)
                }
            } else if let untilRange = rrule.range(of: "UNTIL=") {
                let rest = rrule[untilRange.upperBound...]
                let token = rest.prefix { $0 != ";" }
                if let untilDate = parseICalDate(String(token)) {
                    endWeek = min(weekNumber(for: untilDate, weekStart: weekStart), semester.totalWeeks)
                }
            }
            if rrule.contains("INTERVAL=2") {
                weekType = startWeek % 2 == 1 ? .odd : .even
            }
        }

        return Course(name: name,
                      teacher: "",
                      room: location,
                      weekday: weekday,
                      startPeriod: firstPeriod,
                      endPeriod: lastPeriod,
                      startWeek: max(1, startWeek),
                      endWeek: max(startWeek, endWeek),
                      weekType: weekType,
                      colorIndex: abs(name.hashValue) % 8)
    }

    private static func parseICalDate(_ raw: String) -> Date? {
        var token = raw.trimmingCharacters(in: .whitespaces)
        if let semicolon = token.lastIndex(of: ";") {
            token = String(token[token.index(after: semicolon)...])
        }
        let formats = ["yyyyMMdd'T'HHmmss", "yyyyMMdd'T'HHmm", "yyyyMMdd"]
        for format in formats {
            let f = DateFormatter()
            f.locale = Locale(identifier: "en_US_POSIX")
            f.timeZone = TimeZone(identifier: "Asia/Shanghai")
            f.dateFormat = format
            if let date = f.date(from: token) { return date }
        }
        return nil
    }

    private static func minutes(of text: String) -> Int? {
        let parts = text.components(separatedBy: ":")
        guard parts.count >= 2, let hour = Int(parts[0]), let minute = Int(parts[1]) else { return nil }
        return hour * 60 + minute
    }

    private static func nearestPeriod(toMinutes target: Int, in periods: [PeriodTime]) -> Int? {
        var best: (index: Int, distance: Int)? = nil
        for period in periods {
            guard let start = minutes(of: period.start) else { continue }
            let distance = abs(start - target)
            if best == nil || distance < best!.distance {
                best = (period.index, distance)
            }
        }
        // 超过 40 分钟视为对不上，避免把无关日程塞进课表
        if let best, best.distance <= 40 { return best.index }
        return nil
    }

    private static func weekNumber(for date: Date, weekStart: Date) -> Int {
        let calendar = Calendar(identifier: .gregorian)
        let start = calendar.startOfDay(for: weekStart)
        let day = calendar.startOfDay(for: date)
        let days = calendar.dateComponents([.day], from: start, to: day).day ?? 0
        if days < 0 { return 1 }
        return days / 7 + 1
    }

    /// 同一门课每周都会生成一个事件，按 名称+星期+节次+周次 去重
    private static func mergeDuplicates(_ courses: [Course]) -> [Course] {
        var result: [Course] = []
        for course in courses {
            if let index = result.firstIndex(where: {
                $0.name == course.name && $0.weekday == course.weekday &&
                $0.startPeriod == course.startPeriod && $0.room == course.room
            }) {
                result[index].startWeek = min(result[index].startWeek, course.startWeek)
                result[index].endWeek = max(result[index].endWeek, course.endWeek)
            } else {
                result.append(course)
            }
        }
        return result.sorted {
            if $0.weekday != $1.weekday { return $0.weekday < $1.weekday }
            return $0.startPeriod < $1.startPeriod
        }
    }

    // MARK: - CSV

    /// 每行一课：课程名,教师,教室,星期(1-7),起始节,结束节,起始周,结束周,单双(全/单/双)
    static func parseCSV(text: String) -> ImportResult {
        var courses: [Course] = []
        var warnings: [String] = []

        let lines = text
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
            .components(separatedBy: "\n")

        for (offset, line) in lines.enumerated() {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.isEmpty || trimmed.hasPrefix("#") { continue }
            let fields = trimmed
                .replacingOccurrences(of: "，", with: ",")
                .components(separatedBy: ",")
                .map { $0.trimmingCharacters(in: .whitespaces) }
            if fields.count < 6 || fields[0] == "课程名" {
                warnings.append("第 \(offset + 1) 行格式不对，已跳过")
                continue
            }

            let name = fields[0]
            let teacher = fields.count > 1 ? fields[1] : ""
            let room = fields.count > 2 ? fields[2] : ""
            let weekday = Int(fields[3]) ?? 1
            let startPeriod = Int(fields[4]) ?? 1
            let endPeriod = max(Int(fields[5]) ?? startPeriod, startPeriod)
            let startWeek = fields.count > 6 ? (Int(fields[6]) ?? 1) : 1
            let endWeek = fields.count > 7 ? (Int(fields[7]) ?? 16) : 16
            let weekText = fields.count > 8 ? fields[8] : "全"

            var weekType: WeekType = .all
            if weekText.contains("单") { weekType = .odd }
            if weekText.contains("双") { weekType = .even }

            guard (1...7).contains(weekday), name.isEmpty == false else {
                warnings.append("第 \(offset + 1) 行星期或课程名无效，已跳过")
                continue
            }

            courses.append(Course(name: name,
                                  teacher: teacher,
                                  room: room,
                                  weekday: weekday,
                                  startPeriod: startPeriod,
                                  endPeriod: endPeriod,
                                  startWeek: max(1, startWeek),
                                  endWeek: max(startWeek, endWeek),
                                  weekType: weekType,
                                  colorIndex: abs(name.hashValue) % 8))
        }

        return ImportResult(courses: courses, warnings: warnings)
    }

    // MARK: - 导出

    static func exportCSV(_ courses: [Course]) -> String {
        var lines = ["课程名,教师,教室,星期,起始节,结束节,起始周,结束周,单双"]
        for course in courses {
            let weekText: String
            switch course.weekType {
            case .all: weekText = "全"
            case .odd: weekText = "单"
            case .even: weekText = "双"
            }
            lines.append("\(course.name),\(course.teacher),\(course.room),\(course.weekday),\(course.startPeriod),\(course.endPeriod),\(course.startWeek),\(course.endWeek),\(weekText)")
        }
        return lines.joined(separator: "\n")
    }

    static func exportICS(_ courses: [Course], semester: Semester) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "Asia/Shanghai")
        formatter.dateFormat = "yyyyMMdd'T'HHmmss"

        var output = [
            "BEGIN:VCALENDAR",
            "VERSION:2.0",
            "PRODID:-//TiangongHelper//CN",
            "CALSCALE:GREGORIAN"
        ]

        let calendar = Calendar(identifier: .gregorian)

        for course in courses {
            let dayOffset = (course.startWeek - 1) * 7 + (course.weekday - 1)
            guard let day = calendar.date(byAdding: .day, value: dayOffset, to: semester.startDate) else { continue }

            let startParts = semester.periods.first { $0.index == course.startPeriod }?.start.components(separatedBy: ":") ?? ["08", "00"]
            let endParts = semester.periods.first { $0.index == course.endPeriod }?.end.components(separatedBy: ":") ?? ["09", "40"]

            var components = calendar.dateComponents([.year, .month, .day], from: day)
            components.hour = Int(startParts[0])
            components.minute = Int(startParts[1])
            guard let startDate = calendar.date(from: components) else { continue }

            var endComponents = calendar.dateComponents([.year, .month, .day], from: day)
            endComponents.hour = Int(endParts[0])
            endComponents.minute = Int(endParts[1])
            guard let endDate = calendar.date(from: endComponents) else { continue }

            let count = max(1, course.endWeek - course.startWeek + 1)
            let interval = course.weekType == .all ? "" : ";INTERVAL=2"

            output.append("BEGIN:VEVENT")
            output.append("UID:\(course.id.uuidString)@tiangong.helper")
            output.append("SUMMARY:\(course.name)")
            output.append("LOCATION:\(course.room)")
            output.append("DTSTART;TZID=Asia/Shanghai:\(formatter.string(from: startDate))")
            output.append("DTEND;TZID=Asia/Shanghai:\(formatter.string(from: endDate))")
            output.append("RRULE:FREQ=WEEKLY;COUNT=\(count)\(interval)")
            output.append("END:VEVENT")
        }

        output.append("END:VCALENDAR")
        return output.joined(separator: "\r\n")
    }
}
