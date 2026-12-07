import SwiftUI

enum CardKind: String, Identifiable, CaseIterable {
    case balance = "一卡通余额"
    case electricity = "宿舍电费"

    var id: String { rawValue }

    var systemImage: String {
        switch self {
        case .balance: return "creditcard"
        case .electricity: return "bolt"
        }
    }
}

struct CampusCardSection: View {
    @EnvironmentObject private var store: Store
    @State private var editingKind: CardKind?
    @State private var loadingKind: CardKind?
    @State private var errorMessage: String?

    var body: some View {
        Section {
            ForEach(CardKind.allCases) { kind in
                row(for: kind)
            }
            NavigationLink {
                BillListView()
                    .environmentObject(store)
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: "list.bullet.rectangle")
                        .font(.title3)
                        .frame(width: 28)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("消费流水")
                            .font(.subheadline)
                        if let cache = store.data.billCache, !cache.records.isEmpty {
                            Text("\(cache.records.count) 笔 · 合计 ¥\(BillService.total(cache.records))")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        } else {
                            Text("最近 20 笔消费记录")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    Spacer()
                }
                .padding(.vertical, 2)
            }
        } header: {
            Text("卡与余额")
        } footer: {
            Text("数据来自你自己填的那条请求，App 不内置任何账号或服务器。完美校园的登录态会过期，过期后重新抓一次请求头填进来即可。")
        }
        .sheet(item: $editingKind) { kind in
            CardEndpointEditor(kind: kind)
                .environmentObject(store)
        }
        .alert("查询失败", isPresented: Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )) {
            Button("好", role: .cancel) { errorMessage = nil }
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private func row(for kind: CardKind) -> some View {
        let endpoint = self.endpoint(for: kind)
        let cache = self.cache(for: kind)
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 12) {
                Image(systemName: kind.systemImage)
                    .font(.title3)
                    .frame(width: 28)
                VStack(alignment: .leading, spacing: 2) {
                    Text(kind.rawValue)
                        .font(.subheadline)
                    if let cache, !cache.balance.isEmpty {
                        Text("¥ \(cache.balance)")
                            .font(.title3.weight(.semibold))
                        Text(updatedText(cache.updatedAt))
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    } else if endpoint?.isConfigured == true {
                        Text("还没查过")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else {
                        Text("未配置接口")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer()
                if loadingKind == kind {
                    ProgressView()
                } else if endpoint?.isConfigured == true {
                    Button("刷新") { refresh(kind) }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                }
            }

            Button(endpoint?.isConfigured == true ? "修改接口" : "配置接口") {
                editingKind = kind
            }
            .font(.caption)
        }
        .padding(.vertical, 2)
    }

    private func endpoint(for kind: CardKind) -> CardEndpoint? {
        kind == .balance ? store.data.card : store.data.electricity
    }

    private func cache(for kind: CardKind) -> CardCache? {
        kind == .balance ? store.data.cardCache : store.data.electricityCache
    }

    private func updatedText(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "M月d日 HH:mm 更新"
        return formatter.string(from: date)
    }

    private func refresh(_ kind: CardKind) {
        guard let endpoint = endpoint(for: kind), endpoint.isConfigured else { return }
        loadingKind = kind
        Task {
            do {
                let value = try await CardService.fetch(endpoint)
                let cache = CardCache(balance: value, updatedAt: Date())
                if kind == .balance {
                    store.data.cardCache = cache
                } else {
                    store.data.electricityCache = cache
                }
            } catch {
                errorMessage = error.localizedDescription
            }
            loadingKind = nil
        }
    }
}

struct CardEndpointEditor: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss

    let kind: CardKind

    @State private var url = ""
    @State private var method = "GET"
    @State private var headers = ""
    @State private var requestBody = ""
    @State private var path = ""
    @State private var testResult: String?
    @State private var testError: String?
    @State private var testing = false
    @State private var loaded = false

    private let methods = ["GET", "POST"]

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("https://server.17wanxiao.com/...", text: $url)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    Picker("方法", selection: $method) {
                        ForEach(methods, id: \.self) { item in
                            Text(item).tag(item)
                        }
                    }
                    .pickerStyle(.segmented)
                } header: {
                    Text("接口地址")
                } footer: {
                    Text("从完美校园抓到的请求里复制。App 不做登录，只复用你填的 Cookie/Token。")
                }

                Section("请求头（JSON）") {
                    TextEditor(text: $headers)
                        .font(.system(.caption, design: .monospaced))
                        .frame(minHeight: 90)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                }

                Section("请求体（POST 用，可空）") {
                    TextEditor(text: $requestBody)
                        .font(.system(.caption, design: .monospaced))
                        .frame(minHeight: 70)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                }

                Section {
                    TextField("data.balance", text: $path)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                } header: {
                    Text("余额字段路径")
                } footer: {
                    Text("填返回 JSON 里余额所在的位置，支持 data.balance、result.list[0].amount 这种写法。")
                }

                Section {
                    Button(testing ? "测试中…" : "测试这条请求") { runTest() }
                        .disabled(testing || url.isEmpty || path.isEmpty)
                    if let testResult {
                        Text("取到：\(testResult)")
                            .font(.footnote)
                            .foregroundStyle(.green)
                    }
                    if let testError {
                        Text(testError)
                            .font(.footnote)
                            .foregroundStyle(.red)
                    }
                }
            }
            .navigationTitle(kind.rawValue)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") { save() }
                        .disabled(url.isEmpty || path.isEmpty)
                }
            }
            .onAppear(perform: loadOnce)
        }
    }

    private func buildEndpoint() -> CardEndpoint {
        CardEndpoint(url: url,
                     method: method,
                     headersJSON: headers,
                     body: requestBody,
                     balancePath: path)
    }

    private func loadOnce() {
        guard !loaded else { return }
        loaded = true
        let existing = kind == .balance ? store.data.card : store.data.electricity
        guard let existing else { return }
        url = existing.url
        method = existing.method
        headers = existing.headersJSON
        requestBody = existing.body
        path = existing.balancePath
    }

    private func save() {
        let endpoint = buildEndpoint()
        if kind == .balance {
            store.data.card = endpoint
        } else {
            store.data.electricity = endpoint
        }
        dismiss()
    }

    private func runTest() {
        testing = true
        testResult = nil
        testError = nil
        let endpoint = buildEndpoint()
        Task {
            do {
                let value = try await CardService.fetch(endpoint)
                testResult = value
            } catch {
                testError = error.localizedDescription
            }
            testing = false
        }
    }
}
