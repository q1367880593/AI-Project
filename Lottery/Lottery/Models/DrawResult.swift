import Foundation

/// 一期大乐透开奖结果（缓存落盘用的裁剪后结构）
struct DrawResult: Codable, Identifiable, Hashable {
    /// 期号，如 "26136"
    let drawNum: String
    /// 开奖日期，如 "2026-11-28"
    let drawDate: String
    /// 前区 5 个号码（升序）
    let frontNumbers: [Int]
    /// 后区 2 个号码（升序）
    let backNumbers: [Int]
    /// 奖池余额（元，官方原文，可能含千分位逗号）
    let poolBalance: String?
    /// 本期销量（元）
    let totalSale: String?
    /// 各奖级明细
    let prizeLevels: [PrizeLevel]

    var id: String { drawNum }

    /// 取某奖级当期官方单注奖金（元），如 "三等奖"、"一等奖(追加)"
    func prizeAmount(of level: String) -> Double? {
        prizeLevels.first { $0.level == level }?.stakeAmount
    }
}

/// 单个奖级明细
struct PrizeLevel: Codable, Hashable {
    let level: String        // 如 "一等奖"、"二等奖(追加)"
    let stakeCount: String   // 中奖注数
    let stakeAmount: Double? // 单注奖金（元），官方未公布时为 nil
}

// MARK: - 官方接口原始响应 DTO（中国体彩网 webapi.sporttery.cn）

struct APIResponse: Codable {
    let success: Bool
    let errorCode: String
    let value: APIValue
}

struct APIValue: Codable {
    let list: [APIDraw]
    let pages: Int
    let total: Int
}

struct APIDraw: Codable {
    let lotteryDrawNum: String
    let lotteryDrawResult: String
    let lotteryDrawTime: String
    let poolBalanceAfterdraw: String?
    let totalSaleAmount: String?
    let prizeLevelList: [APIPrizeLevel]?
}

struct APIPrizeLevel: Codable {
    let prizeLevel: String
    let stakeCount: String
    let stakeAmount: String
}

extension APIDraw {
    /// 转换为裁剪后的开奖结果模型；号码串格式为 "前区5个 后区2个"，如 "01 12 24 28 32 01 08"
    var toDrawResult: DrawResult? {
        let parts = lotteryDrawResult.split(separator: " ").map(String.init)
        guard parts.count == 7 else { return nil }
        let front = parts[0..<5].compactMap(Int.init).sorted()
        let back = parts[5..<7].compactMap(Int.init).sorted()
        guard front.count == 5, back.count == 2 else { return nil }
        let levels = (prizeLevelList ?? []).map { lvl in
            PrizeLevel(level: lvl.prizeLevel,
                       stakeCount: lvl.stakeCount,
                       stakeAmount: Double(lvl.stakeAmount.replacingOccurrences(of: ",", with: "")))
        }
        return DrawResult(drawNum: lotteryDrawNum,
                          drawDate: lotteryDrawTime,
                          frontNumbers: front,
                          backNumbers: back,
                          poolBalance: poolBalanceAfterdraw,
                          totalSale: totalSaleAmount,
                          prizeLevels: levels)
    }
}
