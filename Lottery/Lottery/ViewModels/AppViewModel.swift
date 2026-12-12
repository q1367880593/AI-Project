import Foundation
import Combine
import AppKit

@MainActor
final class AppViewModel: ObservableObject {

    // MARK: - 对外状态

    @Published private(set) var latestDraw: DrawResult?
    @Published private(set) var historyDraws: [DrawResult] = []
    @Published private(set) var myNumbers: [MyNumber] = []
    @Published private(set) var isLoading = false
    @Published private(set) var isLoadingMore = false
    @Published private(set) var errorMessage: String?
    @Published private(set) var lastUpdated: Date?
    @Published private(set) var purchaseRecords: [PurchaseRecord] = []

    /// 我的号码在最新一期中的中奖汇总
    var latestSummary: (winCount: Int, totalAmount: Double)? {
        guard let latestDraw else { return nil }
        let ms = matches(for: latestDraw)
        return (ms.count, ms.reduce(0) { $0 + $1.amount })
    }

    // MARK: - 私有状态

    private let network = NetworkService.shared
    private let cache = CacheService.shared

    /// 历史分页状态（仅与官方接口分页对应）
    @Published private(set) var currentPage = 0
    @Published private(set) var totalPages = 1

    /// 是否还有更早的官方记录可加载
    var hasMorePages: Bool { currentPage < totalPages }

    private var refreshTask: Task<Void, Never>?
    private var cancellables = Set<AnyCancellable>()

    init() {
        // 优先加载本地缓存与我的号码，离线也能浏览
        myNumbers = cache.loadMyNumbers()
        purchaseRecords = cache.loadPurchaseRecords()
        let cached = cache.allCachedDraws()
        if !cached.isEmpty {
            historyDraws = cached
            latestDraw = cached.first
        }
        // 应用回到前台时检查是否有新开奖
        NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)
            .sink { [weak self] _ in
                Task { await self?.refreshIfNeeded() }
            }
            .store(in: &cancellables)
        startAutoRefresh()
    }

    // MARK: - 网络刷新

    /// 拉取最新一页开奖（更新首页卡片与历史第一页）
    func refreshLatest() async {
        guard !isLoading else { return }
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        do {
            let result = try await network.fetchDraws(page: 1, pageSize: 30)
            cache.save(draws: result.draws)
            currentPage = 1
            totalPages = result.totalPages
            mergeIntoHistory(result.draws)
            latestDraw = result.draws.first
            lastUpdated = Date()
        } catch {
            // 已有缓存时不打扰用户，静默保持旧数据
            if historyDraws.isEmpty {
                errorMessage = error.localizedDescription
            }
        }
    }

    /// 历史列表滚动到底时加载更早记录
    func loadMoreHistory() async {
        guard !isLoading, !isLoadingMore else { return }
        // 第一页尚未加载完成（启动刷新中或失败），先确保首页数据
        if currentPage == 0 {
            await refreshLatest()
            return
        }
        guard currentPage < totalPages else { return }
        isLoadingMore = true
        defer { isLoadingMore = false }

        do {
            let next = currentPage + 1
            let result = try await network.fetchDraws(page: next, pageSize: 30)
            cache.save(draws: result.draws)
            currentPage = next
            mergeIntoHistory(result.draws)
        } catch {
            if historyDraws.isEmpty {
                errorMessage = error.localizedDescription
            }
        }
    }

    /// 合并分页数据到历史列表（按期号去重，按开奖日期倒序）
    private func mergeIntoHistory(_ newDraws: [DrawResult]) {
        var merged: [String: DrawResult] = [:]
        for draw in historyDraws { merged[draw.drawNum] = draw }
        for draw in newDraws { merged[draw.drawNum] = draw }
        historyDraws = merged.values.sorted {
            if $0.drawDate == $1.drawDate { return $0.drawNum > $1.drawNum }
            return $0.drawDate > $1.drawDate
        }
    }

    // MARK: - 自动刷新（大乐透每周一/三/六 21:25 左右开奖）

    private func startAutoRefresh() {
        refreshTask = Task { [weak self] in
            guard let self else { return }
            // 启动即拉取最新（有缓存时静默更新）
            await self.refreshLatest()
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 5 * 60 * 1_000_000_000) // 每 5 分钟检查
                guard !Task.isCancelled else { return }
                await self.refreshIfNeeded()
            }
        }
    }

    /// 开奖日 21:25 之后且尚未拿到当日结果时刷新
    private func refreshIfNeeded() async {
        let calendar = Calendar.current
        let now = Date()
        let weekday = calendar.component(.weekday, from: now) // 1=周日 ... 7=周六
        guard [2, 4, 7].contains(weekday) else { return }     // 周一/三/六
        let hour = calendar.component(.hour, from: now)
        let minute = calendar.component(.minute, from: now)
        guard hour >= 21, minute >= 25 else { return }

        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        let today = formatter.string(from: now)
        if latestDraw?.drawDate == today { return } // 今日结果已获取

        await refreshLatest()
    }

    // MARK: - 我的号码

    func addMyNumber(_ number: MyNumber) {
        myNumbers.append(number)
        persistMyNumbers()
    }

    func removeMyNumber(_ number: MyNumber) {
        myNumbers.removeAll { $0.id == number.id }
        persistMyNumbers()
    }

    func updateMyNumber(_ number: MyNumber) {
        if let idx = myNumbers.firstIndex(where: { $0.id == number.id }) {
            myNumbers[idx] = number
            persistMyNumbers()
        }
    }

    private func persistMyNumbers() {
        cache.saveMyNumbers(myNumbers)
    }

    // MARK: - 中奖核对

    /// 某期开奖与全部我的号码的核对结果（仅保留中奖的，按金额降序）
    func matches(for draw: DrawResult) -> [PrizeMatch] {
        myNumbers.map { PrizeMatcher.match(myNumber: $0, draw: draw) }
            .filter(\.isWin)
            .sorted { $0.amount > $1.amount }
    }

    // MARK: - 购买记录

    func addPurchaseRecord(purchaseDate: Date, drawCount: Int) {
        purchaseRecords.append(PurchaseRecord(purchaseDate: purchaseDate, drawCount: drawCount))
        persistPurchaseRecords()
    }

    func removePurchaseRecord(_ record: PurchaseRecord) {
        purchaseRecords.removeAll { $0.id == record.id }
        persistPurchaseRecords()
    }

    private func persistPurchaseRecords() {
        cache.savePurchaseRecords(purchaseRecords)
    }

    /// 计算某条购买记录的提醒信息（now 用于天数倒计时）
    func recordInfo(for record: PurchaseRecord, now: Date = Date()) -> PurchaseReminderInfo {
        PurchaseReminderInfo(
            coveredDates: DrawCalendar.coveredDrawDates(purchaseDate: record.purchaseDate,
                                                        count: record.drawCount),
            now: now
        )
    }

    /// 某条购买记录：已开奖期数 / 覆盖总期数，以及我的号码在已开奖期数中的累计中奖金额
    func cumulativeWin(for record: PurchaseRecord) -> (drawnCount: Int, totalCount: Int, amount: Double) {
        let dates = DrawCalendar.coveredDrawDates(purchaseDate: record.purchaseDate,
                                                  count: record.drawCount)
        var drawsByDate: [String: DrawResult] = [:]
        for draw in historyDraws { drawsByDate[draw.drawDate] = draw }

        var drawn = 0
        var amount = 0.0
        for date in dates {
            if let draw = drawsByDate[DrawCalendar.drawDateString(date)] {
                drawn += 1
                amount += matches(for: draw).reduce(0) { $0 + $1.amount }
            }
        }
        return (drawn, dates.count, amount)
    }

    /// 清空开奖记录缓存并重新拉取
    func clearAllCache() {
        cache.clearDrawCache()
        historyDraws = []
        latestDraw = nil
        currentPage = 0
        totalPages = 1
        errorMessage = nil
        Task { await refreshLatest() }
    }
}
