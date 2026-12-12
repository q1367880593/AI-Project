import Foundation

/// 一次多期购买记录（同一号码连续购买多期）
struct PurchaseRecord: Codable, Identifiable, Equatable {
    var id = UUID()
    /// 购买日期
    var purchaseDate: Date
    /// 购买的期数
    var drawCount: Int
}

/// 大乐透开奖日历工具（每周一/三/六开奖）
enum DrawCalendar {

    /// 是否为开奖日
    static func isDrawDay(_ date: Date) -> Bool {
        [2, 4, 7].contains(Calendar.current.component(.weekday, from: date))
    }

    /// 严格晚于 date 的下一个开奖日
    static func nextDrawDate(after date: Date) -> Date {
        var d = Calendar.current.date(byAdding: .day, value: 1, to: date) ?? date
        while !isDrawDay(d) {
            d = Calendar.current.date(byAdding: .day, value: 1, to: d) ?? d
        }
        return d
    }

    /// 从购买日起连续 count 期的开奖日期列表（购买日若为开奖日则计入第一期）
    static func coveredDrawDates(purchaseDate: Date, count: Int) -> [Date] {
        guard count > 0 else { return [] }
        var dates: [Date] = []
        var d = isDrawDay(purchaseDate) ? purchaseDate : nextDrawDate(after: purchaseDate)
        for _ in 0..<count {
            dates.append(d)
            d = nextDrawDate(after: d)
        }
        return dates
    }

    /// 中文星期名
    static func weekdayName(_ date: Date) -> String {
        let w = Calendar.current.component(.weekday, from: date) // 1=周日 ... 7=周六
        return ["周日", "周一", "周二", "周三", "周四", "周五", "周六"][w - 1]
    }

    /// "M月d日" 格式
    static func shortDate(_ date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "M月d日"
        return f.string(from: date)
    }

    /// "yyyy-MM-dd" 格式（与开奖数据日期字段一致，用于匹配已开奖记录）
    static func drawDateString(_ date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: date)
    }
}

/// 提醒计算结果
struct PurchaseReminderInfo {
    /// 覆盖的每期开奖日期
    let coveredDates: [Date]
    /// 已过期天数（今天到期为 0，未到期为负数）
    let overdueDays: Int

    var firstCoveredDate: Date? { coveredDates.first }
    /// 最后一期开奖日 = 下次购买截止日
    var lastCoveredDate: Date? { coveredDates.last }
    /// 截止日之后的下一个开奖日（下一批建议起始日）
    var nextBatchStart: Date? { coveredDates.last.map { DrawCalendar.nextDrawDate(after: $0) } }
    /// 距截止日还剩几天（已过期则为负数）
    var daysUntilDeadline: Int { -overdueDays }
    var isOverdue: Bool { overdueDays > 0 }

    init(coveredDates: [Date], now: Date = Date()) {
        self.coveredDates = coveredDates
        if let last = coveredDates.last {
            let startOfLast = Calendar.current.startOfDay(for: last)
            let startOfToday = Calendar.current.startOfDay(for: now)
            overdueDays = Calendar.current.dateComponents([.day], from: startOfLast, to: startOfToday).day ?? 0
        } else {
            overdueDays = 0
        }
    }
}
