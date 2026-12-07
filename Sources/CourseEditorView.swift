import SwiftUI

struct CourseEditorView: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss

    private let original: Course?
    private let weekHint: Int

    @State private var name: String = ""
    @State private var teacher: String = ""
    @State private var room: String = ""
    @State private var weekday: Int = 1
    @State private var startPeriod: Int = 1
    @State private var endPeriod: Int = 2
    @State private var startWeek: Int = 1
    @State private var endWeek: Int = 16
    @State private var weekType: WeekType = .all
    @State private var colorIndex: Int = 0
    @State private var loaded = false

    init(course: Course?, weekHint: Int) {
        self.original = course
        self.weekHint = weekHint
    }

    private var periodCount: Int {
        max(store.data.semester.periods.map { $0.index }.max() ?? 11, 11)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("基本信息") {
                    TextField("课程名", text: $name)
                    TextField("教师", text: $teacher)
                    TextField("教室", text: $room)
                }

                Section("时间") {
                    Picker("星期", selection: $weekday) {
                        ForEach(1...7, id: \.self) { day in
                            Text("周" + ["一", "二", "三", "四", "五", "六", "日"][day - 1]).tag(day)
                        }
                    }
                    Picker("起始节", selection: $startPeriod) {
                        ForEach(1...periodCount, id: \.self) { index in
                            Text("第 \(index) 节").tag(index)
                        }
                    }
                    Picker("结束节", selection: $endPeriod) {
                        ForEach(1...periodCount, id: \.self) { index in
                            Text("第 \(index) 节").tag(index)
                        }
                    }
                }

                Section("周次") {
                    Stepper("起始周：第 \(startWeek) 周", value: $startWeek, in: 1...30)
                    Stepper("结束周：第 \(endWeek) 周", value: $endWeek, in: 1...30)
                    Picker("单双周", selection: $weekType) {
                        ForEach(WeekType.allCases) { type in
                            Text(type.rawValue).tag(type)
                        }
                    }
                }

                Section("颜色") {
                    HStack(spacing: 12) {
                        ForEach(0..<8, id: \.self) { index in
                            Circle()
                                .fill(Palette.color(index))
                                .frame(width: 24, height: 24)
                                .overlay(
                                    Circle()
                                        .strokeBorder(Color.primary.opacity(colorIndex == index ? 0.6 : 0), lineWidth: 2)
                                )
                                .onTapGesture { colorIndex = index }
                        }
                    }
                    .padding(.vertical, 4)
                }

                if original != nil {
                    Section {
                        Button(role: .destructive) {
                            if let original { store.delete(original) }
                            dismiss()
                        } label: {
                            Text("删除这门课")
                        }
                    }
                }
            }
            .navigationTitle(original == nil ? "添加课程" : "编辑课程")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") { save() }
                        .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .onAppear(perform: loadOnce)
        }
    }

    private func loadOnce() {
        guard !loaded else { return }
        loaded = true
        if let original {
            name = original.name
            teacher = original.teacher
            room = original.room
            weekday = original.weekday
            startPeriod = original.startPeriod
            endPeriod = original.endPeriod
            startWeek = original.startWeek
            endWeek = original.endWeek
            weekType = original.weekType
            colorIndex = original.colorIndex
        } else {
            startWeek = max(1, weekHint)
            endWeek = max(startWeek, store.data.semester.totalWeeks)
            startPeriod = 1
            endPeriod = 2
            colorIndex = Int.random(in: 0..<8)
        }
    }

    private func save() {
        let course = Course(id: original?.id ?? UUID(),
                            name: name.trimmingCharacters(in: .whitespaces),
                            teacher: teacher.trimmingCharacters(in: .whitespaces),
                            room: room.trimmingCharacters(in: .whitespaces),
                            weekday: weekday,
                            startPeriod: min(startPeriod, endPeriod),
                            endPeriod: max(startPeriod, endPeriod),
                            startWeek: min(startWeek, endWeek),
                            endWeek: max(startWeek, endWeek),
                            weekType: weekType,
                            colorIndex: colorIndex)
        store.upsert(course)
        dismiss()
    }
}
