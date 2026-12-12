import Foundation

/// 中奖等级：0 未中奖，1-9 对应一至九等奖（2026-02 新规则下最多到七等奖）
enum PrizeTier: Int {
    case none = 0, first, second, third, fourth, fifth, sixth, seventh, eighth, ninth

    var title: String {
        switch self {
        case .first: return "一等奖"
        case .second: return "二等奖"
        case .third: return "三等奖"
        case .fourth: return "四等奖"
        case .fifth: return "五等奖"
        case .sixth: return "六等奖"
        case .seventh: return "七等奖"
        case .eighth: return "八等奖"
        case .ninth: return "九等奖"
        case .none: return "未中奖"
        }
    }
}

/// 大乐透规则版本：
/// 第26014期（2026-02-02 开奖）起为 7 奖级新规则；此前为 9 奖级旧规则
enum DrawRuleVersion {
    case oldNineTiers
    case newSevenTiers

    /// 新规则起始期号
    static let newRuleStartDrawNum = "26014"
}

/// 一组我的号码对某期开奖的核对结果
struct PrizeMatch: Identifiable {
    let drawNum: String
    let myNumber: MyNumber
    let tier: PrizeTier
    /// 中奖金额（元）
    let amount: Double

    var id: String { "\(drawNum)-\(myNumber.id)" }
    var isWin: Bool { tier != .none }
}

/// 大乐透官方中奖规则引擎（按当期规则版本判定奖级）
enum PrizeMatcher {

    /// 核对一组号码与某期开奖结果
    static func match(myNumber: MyNumber, draw: DrawResult) -> PrizeMatch {
        let version = ruleVersion(for: draw)
        let tier = tierFor(frontHit: hitCount(myNumber.front, draw.frontNumbers),
                           backHit: hitCount(myNumber.back, draw.backNumbers),
                           version: version)
        return PrizeMatch(drawNum: draw.drawNum,
                          myNumber: myNumber,
                          tier: tier,
                          amount: amount(for: tier, myNumber: myNumber, draw: draw))
    }

    /// 按开奖期号判断当期适用的规则版本（期号格式：两位年份+三位序号，如 "26136"）
    static func ruleVersion(for draw: DrawResult) -> DrawRuleVersion {
        draw.drawNum >= DrawRuleVersion.newRuleStartDrawNum ? .newSevenTiers : .oldNineTiers
    }

    /// 按前区/后区命中个数判定奖级
    static func tierFor(frontHit: Int, backHit: Int, version: DrawRuleVersion) -> PrizeTier {
        switch version {
        case .oldNineTiers:
            // 旧规则（第26013期及之前）：9 个奖级
            switch (frontHit, backHit) {
            case (5, 2): return .first
            case (5, 1): return .second
            case (5, 0): return .third
            case (4, 2): return .fourth
            case (4, 1): return .fifth
            case (3, 2): return .sixth
            case (4, 0): return .seventh
            case (3, 1), (2, 2): return .eighth
            case (3, 0), (2, 1), (1, 2), (0, 2): return .ninth
            default: return .none
            }
        case .newSevenTiers:
            // 新规则（第26014期起）：7 个奖级，13 个中奖条件不变
            switch (frontHit, backHit) {
            case (5, 2): return .first
            case (5, 1): return .second
            case (5, 0), (4, 2): return .third
            case (4, 1): return .fourth
            case (4, 0), (3, 2): return .fifth
            case (3, 1), (2, 2): return .sixth
            case (3, 0), (2, 1), (1, 2), (0, 2): return .seventh
            default: return .none
            }
        }
    }

    /// 命中号码个数
    static func hitCount(_ mine: [Int], _ drawn: [Int]) -> Int {
        Set(mine).intersection(Set(drawn)).count
    }

    /// 计算中奖金额：
    /// 一、二等奖为浮动奖，取当期官方实际奖金（追加优先取官方追加奖金，缺失时按基本奖金 ×1.8）；
    /// 固定奖优先取当期官方实际单注奖金（新规则下奖池 ≥8 亿时会自动上调），缺失时按当期规则版本标准金额。
    static func amount(for tier: PrizeTier, myNumber: MyNumber, draw: DrawResult) -> Double {
        guard tier != .none else { return 0 }
        if tier == .first || tier == .second {
            let base = draw.prizeAmount(of: tier.title)
            let additional = draw.prizeAmount(of: "\(tier.title)(追加)")
            if myNumber.isAdditional {
                if let additional { return additional }
                if let base { return base * 1.8 }
            }
            return base ?? 0
        }
        if let actual = draw.prizeAmount(of: tier.title) { return actual }
        return baseAmount(for: tier, version: ruleVersion(for: draw))
    }

    /// 固定奖标准单注金额（奖池低于 8 亿元时）
    static func baseAmount(for tier: PrizeTier, version: DrawRuleVersion) -> Double {
        switch version {
        case .oldNineTiers:
            switch tier {
            case .third: return 10_000
            case .fourth: return 3_000
            case .fifth: return 300
            case .sixth: return 200
            case .seventh: return 100
            case .eighth: return 15
            case .ninth: return 5
            default: return 0
            }
        case .newSevenTiers:
            switch tier {
            case .third: return 5_000
            case .fourth: return 300
            case .fifth: return 150
            case .sixth: return 15
            case .seventh: return 5
            default: return 0
            }
        }
    }
}

/// 金额格式化：整数不带小数，非整数最多两位
func amountText(_ value: Double) -> String {
    value.formatted(.number.precision(.fractionLength(0...2)))
}
