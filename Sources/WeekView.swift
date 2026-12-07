import SwiftUI

struct WeekView: View {
    @EnvironmentObject private var store: Store
    @State private var weekOffset: Int = 0
    @State private var editingCourse: Course?
    @State private var showingNewCourse = false

    private let rowHeight: CGFloat = 56
    private let timeWidth: CGFloat = 40

    private var displayedWeek: Int {
        min(max(1, store.currentWeek + weekOffset), max(1, store.data.semester.totalWeeks))
    }

    private var periodCount: Int {
        max(store.data.semester.periods.map { $0.index }.max() ?? 11, 11)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                weekBar
                weekdayHeader
                ScrollView {
                    HStack(alignment: .top, spacing: 2) {
                        timeColumn
                        ForEach(1...7, id: \.self) { day in
                            dayColumn(day)
                        }
                    }
                    .padding(.horizontal, 6)
                    .padding(.bottom, 24)
                }
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("第 \(displayedWeek) 周")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        showingNewCourse = true
                    } label: {
                        Image(systemName: "plus")
                    }
                }
            }
            .sheet(item: $editingCourse) { course in
                CourseEditorView(course: course, weekHint: displayedWeek)
                    .environmentObject(store)
            }
            .sheet(isPresented: $showingNewCourse) {
                CourseEditorView(course: nil, weekHint: displayedWeek)
                    .environmentObject(store)
            }
        }
    }

    private var weekBar: some View {
        HStack {
            Button {
                weekOffset -= 1
            } label: {
                Image(systemName: "chevron.left")
            }
            .disabled(displayedWeek <= 1)

            Spacer()

            Text(store.data.semester.name)
                .font(.footnote)
                .foregroundStyle(.secondary)

            Spacer()

            Button {
                weekOffset = 0
            } label: {
                Text("本周")
                    .font(.footnote)
            }

            Spacer()

            Button {
                weekOffset += 1
            } label: {
                Image(systemName: "chevron.right")
            }
            .disabled(displayedWeek >= store.data.semester.totalWeeks)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 8)
        .background(Color(.systemBackground))
    }

    private var weekdayHeader: some View {
        HStack(spacing: 2) {
            Color.clear.frame(width: timeWidth)
            ForEach(1...7, id: \.self) { day in
                VStack(spacing: 2) {
                    Text(weekdayName(day))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Text(dateText(day))
                        .font(.caption2.weight(.medium))
                }
                .frame(maxWidth: .infinity)
            }
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 6)
        .background(Color(.systemBackground))
    }

    private var timeColumn: some View {
        VStack(spacing: 0) {
            ForEach(1...periodCount, id: \.self) { index in
                VStack(spacing: 1) {
                    Text("\(index)")
                        .font(.caption2.weight(.semibold))
                    if let period = store.data.semester.periods.first(where: { $0.index == index }) {
                        Text(period.start)
                            .font(.system(size: 9))
                            .foregroundStyle(.secondary)
                    }
                }
                .frame(width: timeWidth, height: rowHeight)
            }
        }
    }

    private func dayColumn(_ day: Int) -> some View {
        let courses = store.courses(onWeekday: day, inWeek: displayedWeek)
        return ZStack(alignment: .top) {
            VStack(spacing: 0) {
                ForEach(0..<periodCount, id: \.self) { index in
                    Rectangle()
                        .fill(index % 2 == 0 ? Color(.secondarySystemBackground) : Color(.systemBackground))
                        .frame(height: rowHeight)
                }
            }

            ForEach(courses) { course in
                Button {
                    editingCourse = course
                } label: {
                    courseCard(course)
                }
                .buttonStyle(.plain)
                .frame(height: CGFloat(max(1, course.endPeriod - course.startPeriod + 1)) * rowHeight - 6)
                .padding(.horizontal, 1)
                .offset(y: CGFloat(course.startPeriod - 1) * rowHeight + 3)
            }
        }
        .frame(maxWidth: .infinity)
        .clipShape(RoundedRectangle(cornerRadius: 6))
    }

    private func courseCard(_ course: Course) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(course.name)
                .font(.system(size: 11, weight: .semibold))
                .lineLimit(3)
            if !course.room.isEmpty {
                Text(course.room)
                    .font(.system(size: 9))
                    .lineLimit(2)
                    .opacity(0.85)
            }
            Spacer(minLength: 0)
        }
        .padding(4)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Palette.color(course.colorIndex).opacity(0.16))
        .overlay(
            RoundedRectangle(cornerRadius: 5)
                .strokeBorder(Palette.color(course.colorIndex).opacity(0.5), lineWidth: 0.8)
        )
        .clipShape(RoundedRectangle(cornerRadius: 5))
    }

    private func weekdayName(_ day: Int) -> String {
        ["一", "二", "三", "四", "五", "六", "日"][day - 1]
    }

    private func dateText(_ day: Int) -> String {
        guard let date = store.date(forWeekday: day, inWeek: displayedWeek) else { return "" }
        return Date.shortDayFormatter.string(from: date)
    }
}

struct TodayView: View {
    @EnvironmentObject private var store: Store
    @State private var editingCourse: Course?

    private var courses: [Course] { store.courses(on: Date()) }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(Date.dayFormatter.string(from: Date()))
                                .font(.headline)
                            Text("第 \(store.currentWeek) 周 · \(courses.count) 门课")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                    }
                }

                if courses.isEmpty {
                    Section {
                        Text("今天没有课")
                            .foregroundStyle(.secondary)
                    }
                } else {
                    Section("今日课程") {
                        ForEach(courses) { course in
                            Button {
                                editingCourse = course
                            } label: {
                                courseRow(course)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .navigationTitle("今天")
            .sheet(item: $editingCourse) { course in
                CourseEditorView(course: course, weekHint: store.currentWeek)
                    .environmentObject(store)
            }
        }
    }

    private func courseRow(_ course: Course) -> some View {
        let period = store.data.semester.periods.first { $0.index == course.startPeriod }
        return HStack(spacing: 12) {
            RoundedRectangle(cornerRadius: 3)
                .fill(Palette.color(course.colorIndex))
                .frame(width: 4, height: 34)
            VStack(alignment: .leading, spacing: 3) {
                Text(course.name)
                    .font(.subheadline.weight(.medium))
                Text("\(course.periodText) · \(period?.start ?? "") \(course.room.isEmpty ? "" : "· \(course.room)")")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
    }
}
