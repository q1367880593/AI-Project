import Foundation

/// 本地 JSON 缓存：
/// - ~/Library/Application Support/DLT Lottery/cache/{期号}.json  每期一个文件
/// - ~/Library/Application Support/DLT Lottery/cache/index.json    期号索引
/// - ~/Library/Application Support/DLT Lottery/myNumbers.json      我的号码
final class CacheService {

    static let shared = CacheService()

    private let baseDir: URL
    private let cacheDir: URL
    private let indexURL: URL
    private let myNumbersURL: URL
    private let purchaseRecordsURL: URL

    private struct IndexEntry: Codable {
        let drawNum: String
        let drawDate: String
        let fileName: String
    }

    private init() {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        baseDir = support.appendingPathComponent("DLT Lottery", isDirectory: true)
        cacheDir = baseDir.appendingPathComponent("cache", isDirectory: true)
        indexURL = cacheDir.appendingPathComponent("index.json")
        myNumbersURL = baseDir.appendingPathComponent("myNumbers.json")
        purchaseRecordsURL = baseDir.appendingPathComponent("purchaseRecords.json")
        try? FileManager.default.createDirectory(at: cacheDir, withIntermediateDirectories: true)
    }

    // MARK: - 开奖记录

    /// 读取某期缓存
    func cachedDraw(drawNum: String) -> DrawResult? {
        let url = cacheDir.appendingPathComponent("\(drawNum).json")
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(DrawResult.self, from: data)
    }

    /// 读取全部缓存（按开奖日期倒序）
    func allCachedDraws() -> [DrawResult] {
        loadIndex()
            .sorted {
                if $0.drawDate == $1.drawDate { return $0.drawNum > $1.drawNum }
                return $0.drawDate > $1.drawDate
            }
            .compactMap { cachedDraw(drawNum: $0.drawNum) }
    }

    /// 保存一批开奖记录（逐期写文件并更新索引，同期号覆盖）
    func save(draws: [DrawResult]) {
        var index = loadIndex()
        for draw in draws {
            let url = cacheDir.appendingPathComponent("\(draw.drawNum).json")
            if let data = try? JSONEncoder().encode(draw) {
                try? data.write(to: url, options: .atomic)
            }
            index.removeAll { $0.drawNum == draw.drawNum }
            index.append(IndexEntry(drawNum: draw.drawNum,
                                    drawDate: draw.drawDate,
                                    fileName: "\(draw.drawNum).json"))
        }
        saveIndex(index)
    }

    /// 只清空开奖记录缓存，不影响我的号码
    func clearDrawCache() {
        try? FileManager.default.removeItem(at: cacheDir)
        try? FileManager.default.createDirectory(at: cacheDir, withIntermediateDirectories: true)
    }

    // MARK: - 我的号码

    func loadMyNumbers() -> [MyNumber] {
        guard let data = try? Data(contentsOf: myNumbersURL),
              let list = try? JSONDecoder().decode([MyNumber].self, from: data) else { return [] }
        return list
    }

    func saveMyNumbers(_ list: [MyNumber]) {
        if let data = try? JSONEncoder().encode(list) {
            try? data.write(to: myNumbersURL, options: .atomic)
        }
    }

    // MARK: - 购买记录

    func loadPurchaseRecords() -> [PurchaseRecord] {
        guard let data = try? Data(contentsOf: purchaseRecordsURL),
              let list = try? JSONDecoder().decode([PurchaseRecord].self, from: data) else { return [] }
        return list
    }

    func savePurchaseRecords(_ list: [PurchaseRecord]) {
        if let data = try? JSONEncoder().encode(list) {
            try? data.write(to: purchaseRecordsURL, options: .atomic)
        }
    }

    // MARK: - 索引

    private func loadIndex() -> [IndexEntry] {
        guard let data = try? Data(contentsOf: indexURL),
              let entries = try? JSONDecoder().decode([IndexEntry].self, from: data) else { return [] }
        return entries
    }

    private func saveIndex(_ entries: [IndexEntry]) {
        if let data = try? JSONEncoder().encode(entries) {
            try? data.write(to: indexURL, options: .atomic)
        }
    }
}
