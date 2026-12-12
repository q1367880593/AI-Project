import Foundation

/// 我的号码（一组大乐透投注号码）
struct MyNumber: Codable, Identifiable, Hashable {
    var id = UUID()
    /// 备注名称，如 "幸运号"
    var name: String
    /// 前区 5 个号码（1-35，升序）
    var front: [Int]
    /// 后区 2 个号码（1-12，升序）
    var back: [Int]
    /// 是否追加投注（仅一、二等奖生效）
    var isAdditional: Bool

    /// 号码合法性校验
    var isValid: Bool {
        front.count == 5 && back.count == 2 &&
        front.allSatisfy { (1...35).contains($0) } &&
        back.allSatisfy { (1...12).contains($0) } &&
        Set(front).count == 5 && Set(back).count == 2
    }
}
