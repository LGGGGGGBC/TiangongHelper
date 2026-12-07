import Foundation

/// 一卡通/电费查询配置。
/// 完美校园（新开普）的接口没有公开文档，登录还要微信 openid + 签名，
/// 所以这里不写死任何地址：把你在自己手机上能跑通的那条请求填进来即可。
struct CardEndpoint: Codable, Hashable {
    var url: String = ""
    var method: String = "GET"
    var headersJSON: String = ""
    var body: String = ""
    /// 余额字段在返回 JSON 里的路径，例如 data.balance 或 result.list[0].amount
    var balancePath: String = ""

    var isConfigured: Bool {
        !url.trimmingCharacters(in: .whitespaces).isEmpty &&
        !balancePath.trimmingCharacters(in: .whitespaces).isEmpty
    }
}

struct CardCache: Codable, Hashable {
    var balance: String = ""
    var updatedAt: Date = Date()
}

enum CardError: LocalizedError {
    case badURL
    case badHeaders
    case badStatus(Int)
    case noValue(String)
    case notJSON

    var errorDescription: String? {
        switch self {
        case .badURL: return "地址不是合法的 URL"
        case .badHeaders: return "请求头不是合法 JSON，应形如 {\"Cookie\":\"...\"}"
        case .badStatus(let code): return "服务器返回 \(code)，多半是登录态过期"
        case .noValue(let path): return "返回里找不到 \(path) 这个字段"
        case .notJSON: return "返回不是 JSON，可能是登录页或错误页"
        }
    }
}

struct CardService {
    static func fetch(_ endpoint: CardEndpoint) async throws -> String {
        let json = try await requestJSON(endpoint.url,
                                         method: endpoint.method,
                                         headersJSON: endpoint.headersJSON,
                                         body: endpoint.body)

        guard let value = extract(path: endpoint.balancePath, from: json) else {
            throw CardError.noValue(endpoint.balancePath)
        }
        return format(value)
    }

    static func requestJSON(_ urlText: String, method: String,
                            headersJSON: String, body: String) async throws -> Any {
        guard let url = URL(string: urlText.trimmingCharacters(in: .whitespaces)) else {
            throw CardError.badURL
        }

        var request = URLRequest(url: url)
        request.httpMethod = method.uppercased()
        request.timeoutInterval = 20

        let trimmedHeaders = headersJSON.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedHeaders.isEmpty {
            guard let data = trimmedHeaders.data(using: .utf8),
                  let object = try? JSONSerialization.jsonObject(with: data),
                  let headers = object as? [String: String] else {
                throw CardError.badHeaders
            }
            for (key, value) in headers {
                request.setValue(value, forHTTPHeaderField: key)
            }
        }

        if request.httpMethod != "GET", !body.isEmpty {
            request.httpBody = body.data(using: .utf8)
        }

        let (data, response) = try await URLSession.shared.data(for: request)
        if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            throw CardError.badStatus(http.statusCode)
        }

        guard let json = try? JSONSerialization.jsonObject(with: data) else {
            throw CardError.notJSON
        }
        return json
    }

    /// 取单条记录里的字符串字段，支持点路径与数组下标
    static func stringValue(key: String, in item: Any) -> String {
        guard let value = extract(path: key, from: item) else { return "" }
        return format(value)
    }

    /// 支持 a.b.c、list[0].amount 这类路径
    static func extract(path: String, from json: Any) -> Any? {
        var current: Any? = json
        let compact = path.replacingOccurrences(of: " ", with: "")
        for rawPart in compact.split(separator: ".") {
            var part = String(rawPart)
            var indices: [Int] = []
            while let start = part.firstIndex(of: "["), let end = part.firstIndex(of: "]"), start < end {
                let indexText = part[part.index(after: start)..<end]
                if let index = Int(indexText) { indices.append(index) }
                part = String(part[part.startIndex..<start])
            }

            if !part.isEmpty {
                guard let dict = current as? [String: Any] else { return nil }
                current = dict[part]
            }
            for index in indices {
                guard let array = current as? [Any], array.indices.contains(index) else { return nil }
                current = array[index]
            }
        }
        return current
    }

    static func format(_ value: Any) -> String {
        if let number = value as? NSNumber {
            let double = number.doubleValue
            if double == double.rounded() && abs(double) < 1_000_000 {
                return String(format: "%.0f", double)
            }
            return String(format: "%.2f", double)
        }
        if let text = value as? String { return text }
        return "\(value)"
    }
}
