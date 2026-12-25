import Foundation

/// 一次读卡的结果
struct CardRecord: Codable, Identifiable, Equatable {
    let id: UUID
    let date: Date
    /// 卡型 / 技术名称
    let tech: String
    /// 卡号（连续大写 hex）
    let uid: String
    /// 卡号（空格分隔）
    let uidBytes: String
    /// 附加信息
    let details: [String]
    /// 结论
    let verdict: String
    /// 是否大概率能通过克隆 UID 到 CUID 贴纸「一碰开」
    let cloneable: Bool
}

enum CardStore {
    private static let key = "nfc.reader.records.v1"

    static func load() -> [CardRecord] {
        guard let data = UserDefaults.standard.data(forKey: key),
              let list = try? JSONDecoder().decode([CardRecord].self, from: data) else { return [] }
        return list
    }

    static func save(_ list: [CardRecord]) {
        if let data = try? JSONEncoder().encode(list) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }

    static func add(_ r: CardRecord) -> [CardRecord] {
        var list = load()
        list.removeAll { $0.uid == r.uid }
        list.insert(r, at: 0)
        if list.count > 30 { list = Array(list.prefix(30)) }
        save(list)
        return list
    }

    static func remove(id: UUID) -> [CardRecord] {
        var list = load()
        list.removeAll { $0.id == id }
        save(list)
        return list
    }
}

extension Data {
    var hexUpper: String { map { String(format: "%02X", $0) }.joined() }
    var hexSpaced: String { map { String(format: "%02X", $0) }.joined(separator: " ") }
}