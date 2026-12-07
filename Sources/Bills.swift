import Foundation

/// 消费流水接口配置：同样是「你抓到的请求 + 字段路径」，不内置任何服务器。
struct BillEndpoint: Codable, Hashable {
    var url: String = ""
    var method: String = "GET"
    var headersJSON: String = ""
    var body: String = ""
    /// 列表所在路径，例如 data.list 或 result.rows
    var itemsPath: String = ""
    /// 单条记录里的字段名
    var timeKey: String = "time"
    var placeKey: String = "place"
    var amountKey: String = "amount"

    var isConfigured: Bool {
        !url.trimmingCharacters(in: .whitespaces).isEmpty &&
        !itemsPath.trimmingCharacters(in: .whitespaces).isEmpty
    }
}

struct BillRecord: Codable, Identifiable, Hashable {
    var id: UUID = UUID()
    var time: String
    var place: String
    var amount: String
}

struct BillCache: Codable, Hashable {
    var records: [BillRecord] = []
    var updatedAt: Date = Date()
}

enum BillError: LocalizedError {
    case notAList(String)
    case empty

    var errorDescription: String? {
        switch self {
        case .notAList(let path): return "\(path) 不是一个列表，检查一下路径"
        case .empty: return "列表是空的，可能这两天没消费，也可能路径错了"
        }
    }
}

struct BillService {
    static func fetch(_ endpoint: BillEndpoint) async throws -> [BillRecord] {
        let root = try await CardService.requestJSON(endpoint.url,
                                                     method: endpoint.method,
                                                     headersJSON: endpoint.headersJSON,
                                                     body: endpoint.body)
        guard let list = CardService.extract(path: endpoint.itemsPath, from: root) as? [Any] else {
            throw BillError.notAList(endpoint.itemsPath)
        }
        guard !list.isEmpty else { throw BillError.empty }

        var records: [BillRecord] = []
        for item in list {
            let time = CardService.stringValue(key: endpoint.timeKey, in: item)
            let place = CardService.stringValue(key: endpoint.placeKey, in: item)
            let amount = CardService.stringValue(key: endpoint.amountKey, in: item)
            if time.isEmpty && place.isEmpty && amount.isEmpty { continue }
            records.append(BillRecord(time: time, place: place, amount: amount))
        }

        if records.isEmpty { throw BillError.empty }
        return records
    }

    /// 把 amount 里可能带的符号、千分位去掉，用于合计
    static func number(_ text: String) -> Double? {
        let cleaned = text
            .replacingOccurrences(of: "¥", with: "")
            .replacingOccurrences(of: ",", with: "")
            .trimmingCharacters(in: .whitespaces)
        return Double(cleaned)
    }

    static func total(_ records: [BillRecord]) -> String {
        let sum = records.compactMap { number($0.amount) }.reduce(0, +)
        return String(format: "%.2f", sum)
    }
}
