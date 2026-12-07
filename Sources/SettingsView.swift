import SwiftUI
import UniformTypeIdentifiers

struct SettingsView: View {
    @EnvironmentObject private var store: Store
    @State private var showingImporter = false
    @State private var csvURL: URL?
    @State private var icsURL: URL?
    @State private var showingResetAlert = false

    var body: some View {
        NavigationStack {
            Form {
                Section("学期") {
                    TextField("学期名称", text: $store.data.semester.name)
                    DatePicker("第一周周一", selection: $store.data.semester.startDate, displayedComponents: .date)
                    Stepper("总周数：\(store.data.semester.totalWeeks)", value: $store.data.semester.totalWeeks, in: 10...30)
                    HStack {
                        Text("当前周次")
                        Spacer()
                        Text("第 \(store.currentWeek) 周")
                            .foregroundStyle(.secondary)
                    }
                }

                Section("节次时间") {
                    NavigationLink("编辑作息时间") {
                        PeriodEditorView()
                            .environmentObject(store)
                    }
                }

                Section("课表数据") {
                    Button("导入课表") { showingImporter = true }
                    Button("载入示例课表") { store.loadSample() }
                    if let csvURL, let icsURL {
                        ShareLink(item: csvURL) { Text("分享 CSV（表格）") }
                        ShareLink(item: icsURL) { Text("分享 ICS（可导入系统日历）") }
                    } else {
                        Button("生成导出文件") { prepareExport() }
                    }
                    HStack {
                        Text("课程数")
                        Spacer()
                        Text("\(store.data.courses.count)")
                            .foregroundStyle(.secondary)
                    }
                }

                Section {
                    Button("清空所有数据", role: .destructive) { showingResetAlert = true }
                }

                Section("关于") {
                    LabeledContent("版本", value: "1.2.0")
                    LabeledContent("数据存放", value: "仅本机")
                    Text("天工助手 · 非官方工具，课程数据存在 App 沙盒内，卸载会一起删除。教务、一卡通等页面跳转学校官方系统，登录凭据不经过本 App。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("设置")
            .sheet(isPresented: $showingImporter) {
                ImportView()
                    .environmentObject(store)
            }
            .alert("确定清空？", isPresented: $showingResetAlert) {
                Button("清空", role: .destructive) {
                    store.reset()
                    csvURL = nil
                    icsURL = nil
                }
                Button("取消", role: .cancel) {}
            } message: {
                Text("所有课程和学期设置都会删除，无法恢复。")
            }
        }
    }

    private func prepareExport() {
        let directory = FileManager.default.temporaryDirectory

        let csv = Importer.exportCSV(store.data.courses)
        let newCSVURL = directory.appendingPathComponent("tiangong-courses.csv")
        if let data = csv.data(using: .utf8) {
            try? data.write(to: newCSVURL, options: .atomic)
        }

        let ics = Importer.exportICS(store.data.courses, semester: store.data.semester)
        let newICSURL = directory.appendingPathComponent("tiangong-courses.ics")
        if let data = ics.data(using: .utf8) {
            try? data.write(to: newICSURL, options: .atomic)
        }

        csvURL = newCSVURL
        icsURL = newICSURL
    }
}

struct PeriodEditorView: View {
    @EnvironmentObject private var store: Store

    var body: some View {
        Form {
            Section {
                ForEach(store.data.semester.periods.indices, id: \.self) { index in
                    HStack {
                        Text("第 \(store.data.semester.periods[index].index) 节")
                            .frame(width: 70, alignment: .leading)
                        TextField("开始", text: $store.data.semester.periods[index].start)
                            .multilineTextAlignment(.center)
                            .textFieldStyle(.roundedBorder)
                        Text("—")
                        TextField("结束", text: $store.data.semester.periods[index].end)
                            .multilineTextAlignment(.center)
                            .textFieldStyle(.roundedBorder)
                    }
                }
            } footer: {
                Text("默认作息按 11 节课排，第一节 08:00 开始。请对照学校教务处公布的作息表核对后再用。")
            }
        }
        .navigationTitle("作息时间")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct ImportView: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss

    @State private var format: ImportFormat = .ics
    @State private var text: String = ""
    @State private var message: String?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("格式", selection: $format) {
                        ForEach(ImportFormat.allCases) { item in
                            Text(item.rawValue).tag(item)
                        }
                    }
                    .pickerStyle(.segmented)
                } footer: {
                    Text(format == .ics
                         ? "把 WakeUp、各类课表 App 导出的 .ics 文件内容整段粘进来。"
                         : "每行一课：课程名,教师,教室,星期(1-7),起始节,结束节,起始周,结束周,单双(全/单/双)")
                }

                Section("粘贴内容") {
                    TextEditor(text: $text)
                        .frame(minHeight: 220)
                        .font(.system(.footnote, design: .monospaced))
                }

                Section {
                    Button("解析并导入") { runImport(append: false) }
                        .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    Button("追加到现有课表") { runImport(append: true) }
                        .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }

                if let message {
                    Section {
                        Text(message)
                            .font(.footnote)
                    }
                }
            }
            .navigationTitle("导入课表")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("关闭") { dismiss() }
                }
            }
        }
    }

    private func runImport(append: Bool) {
        let result = Importer.parse(text: text,
                                    format: format,
                                    semester: store.data.semester,
                                    weekStart: store.data.semester.startDate)
        guard !result.courses.isEmpty else {
            message = "一条都没解析出来。ICS 请确认内容包含 BEGIN:VEVENT；CSV 请检查字段数量。"
            return
        }
        store.replaceCourses(result.courses, append: append)
        var lines = ["导入成功：\(result.courses.count) 门课"]
        if !result.warnings.isEmpty {
            lines.append("提示：" + result.warnings.prefix(3).joined(separator: "；"))
        }
        message = lines.joined(separator: "\n")
    }
}
