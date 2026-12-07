import SwiftUI

struct BillListView: View {
    @EnvironmentObject private var store: Store

    @State private var loading = false
    @State private var errorMessage: String?
    @State private var showingEditor = false

    private var cache: BillCache? { store.data.billCache }
    private var endpoint: BillEndpoint? { store.data.bills }

    var body: some View {
        List {
            if let cache, !cache.records.isEmpty {
                Section {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("合计 ¥\(BillService.total(cache.records))")
                            .font(.title3.weight(.semibold))
                        Text("\(cache.records.count) 笔 · \(updatedText(cache.updatedAt))")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                Section("流水") {
                    ForEach(cache.records) { record in
                        HStack(alignment: .firstTextBaseline, spacing: 12) {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(record.place.isEmpty ? "未知地点" : record.place)
                                    .font(.subheadline)
                                if !record.time.isEmpty {
                                    Text(record.time)
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            Spacer()
                            Text("-\(record.amount)")
                                .font(.subheadline.weight(.medium))
                                .monospacedDigit()
                        }
                    }
                }

                Section {
                    Button("修改接口配置") { showingEditor = true }
                        .font(.footnote)
                }
            } else {
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(endpoint?.isConfigured == true ? "还没有拉取过流水" : "还没有配置流水接口")
                            .font(.subheadline)
                        Text("填一次请求地址、请求头和列表路径，之后在这个页面下拉就能刷新。")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Button("配置流水接口") { showingEditor = true }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                    }
                    .padding(.vertical, 4)
                }
            }
        }
        .navigationTitle("消费流水")
        .navigationBarTitleDisplayMode(.inline)
        .refreshable {
            await load()
        }
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                if loading {
                    ProgressView()
                } else {
                    Button("刷新") {
                        Task { await load() }
                    }
                }
            }
        }
        .sheet(isPresented: $showingEditor) {
            BillEndpointEditor()
                .environmentObject(store)
        }
        .alert("拉取失败", isPresented: Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )) {
            Button("好", role: .cancel) { errorMessage = nil }
        } message: {
            Text(errorMessage ?? "")
        }
        .task {
            if endpoint == nil { showingEditor = true }
        }
    }

    private func updatedText(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "M月d日 HH:mm 更新"
        return formatter.string(from: date)
    }

    private func load() async {
        guard let endpoint, endpoint.isConfigured else {
            showingEditor = true
            return
        }
        loading = true
        do {
            let records = try await BillService.fetch(endpoint)
            store.data.billCache = BillCache(records: records, updatedAt: Date())
        } catch {
            errorMessage = error.localizedDescription
        }
        loading = false
    }
}

struct BillEndpointEditor: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss

    @State private var url = ""
    @State private var method = "GET"
    @State private var headers = ""
    @State private var requestBody = ""
    @State private var itemsPath = ""
    @State private var timeKey = "time"
    @State private var placeKey = "place"
    @State private var amountKey = "amount"

    @State private var testing = false
    @State private var testMessage: String?
    @State private var testFailed = false
    @State private var loaded = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("https://...", text: $url)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    Picker("方法", selection: $method) {
                        ForEach(["GET", "POST"], id: \.self) { item in
                            Text(item).tag(item)
                        }
                    }
                    .pickerStyle(.segmented)
                } header: {
                    Text("接口地址")
                }

                Section("请求头（JSON）") {
                    TextEditor(text: $headers)
                        .font(.system(.caption, design: .monospaced))
                        .frame(minHeight: 80)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                }

                Section("请求体（POST 用，可空）") {
                    TextEditor(text: $requestBody)
                        .font(.system(.caption, design: .monospaced))
                        .frame(minHeight: 60)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                }

                Section {
                    TextField("data.list", text: $itemsPath)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                } header: {
                    Text("列表路径")
                } footer: {
                    Text("填流水数组在返回 JSON 里的位置，比如 data.list、result.rows。")
                }

                Section {
                    TextField("time", text: $timeKey)
                    TextField("place", text: $placeKey)
                    TextField("amount", text: $amountKey)
                } header: {
                    Text("单条记录的字段名")
                } footer: {
                    Text("填每条记录里对应时间、地点、金额的字段名，比如 occurTime、place、amount。")
                }

                Section {
                    Button(testing ? "测试中…" : "测试并预览前 3 笔") { runTest() }
                        .disabled(testing || url.isEmpty || itemsPath.isEmpty)
                    if let testMessage {
                        Text(testMessage)
                            .font(.footnote)
                            .foregroundStyle(testFailed ? .red : .green)
                    }
                }
            }
            .navigationTitle("流水接口")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") { save() }
                        .disabled(url.isEmpty || itemsPath.isEmpty)
                }
            }
            .onAppear(perform: loadOnce)
        }
    }

    private func buildEndpoint() -> BillEndpoint {
        BillEndpoint(url: url,
                     method: method,
                     headersJSON: headers,
                     body: requestBody,
                     itemsPath: itemsPath,
                     timeKey: timeKey,
                     placeKey: placeKey,
                     amountKey: amountKey)
    }

    private func loadOnce() {
        guard !loaded else { return }
        loaded = true
        guard let existing = store.data.bills else { return }
        url = existing.url
        method = existing.method
        headers = existing.headersJSON
        requestBody = existing.body
        itemsPath = existing.itemsPath
        timeKey = existing.timeKey
        placeKey = existing.placeKey
        amountKey = existing.amountKey
    }

    private func save() {
        store.data.bills = buildEndpoint()
        dismiss()
    }

    private func runTest() {
        testing = true
        testMessage = nil
        testFailed = false
        let endpoint = buildEndpoint()
        Task {
            do {
                let records = try await BillService.fetch(endpoint)
                let preview = records.prefix(3).map { "\($0.time) \($0.place) -\($0.amount)" }
                testMessage = "共 \(records.count) 笔：\n" + preview.joined(separator: "\n")
            } catch {
                testFailed = true
                testMessage = error.localizedDescription
            }
            testing = false
        }
    }
}
