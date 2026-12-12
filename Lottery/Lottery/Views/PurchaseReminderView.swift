import SwiftUI

/// 购买提醒：添加多期购买记录（本地缓存持久化），每条记录显示覆盖范围与下次购买截止日
struct PurchaseReminderView: View {
    @EnvironmentObject var vm: AppViewModel

    @State private var purchaseDate = Date()
    @State private var drawCount = 20

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                addForm
                recordsList
            }
            .padding(.horizontal)
            .padding(.bottom, 16)
        }
    }

    // MARK: - 添加表单

    private var addForm: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("添加购买记录").font(.headline)
            VStack(alignment: .leading, spacing: 6) {
                DatePicker("购买日期", selection: $purchaseDate, displayedComponents: .date)
                HStack(spacing: 8) {
                    Stepper("购买期数：\(drawCount) 期", value: $drawCount, in: 1...50)
                    Spacer()
                    Button("添加购买记录") {
                        vm.addPurchaseRecord(purchaseDate: purchaseDate, drawCount: drawCount)
                    }
                    .glassButtonStyle()
                }
            }
            .padding(8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassCard(cornerRadius: 10)
        }
    }

    // MARK: - 记录列表

    @ViewBuilder
    private var recordsList: some View {
        if vm.purchaseRecords.isEmpty {
            Text("还没有购买记录，设置日期与期数后点击“添加购买记录”，记录会保存在本地缓存")
                .foregroundStyle(.secondary)
                .padding(.top, 4)
        } else {
            // 倒计时内容随时间自动更新（每 5 分钟刷新一次）
            TimelineView(.periodic(from: .now, by: 300)) { context in
                ForEach(vm.purchaseRecords.sorted { $0.purchaseDate > $1.purchaseDate }) { record in
                    PurchaseRecordCard(record: record,
                                       info: vm.recordInfo(for: record, now: context.date))
                }
            }
        }
    }
}

/// 单条购买记录卡片
struct PurchaseRecordCard: View {
    @EnvironmentObject var vm: AppViewModel
    let record: PurchaseRecord
    let info: PurchaseReminderInfo

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("购买于 \(DrawCalendar.shortDate(record.purchaseDate))（\(DrawCalendar.weekdayName(record.purchaseDate))）· \(record.drawCount) 期")
                    .font(.subheadline.bold())
                Spacer()
                Button(role: .destructive) {
                    vm.removePurchaseRecord(record)
                } label: {
                    Image(systemName: "trash").font(.caption)
                }
                .buttonStyle(.borderless)
            }
            if let first = info.firstCoveredDate,
               let last = info.lastCoveredDate,
               let nextStart = info.nextBatchStart {
                HStack(spacing: 6) {
                    Text("覆盖").font(.caption).foregroundStyle(.secondary)
                    Text("\(DrawCalendar.shortDate(first)) → \(DrawCalendar.shortDate(last))")
                        .font(.caption)
                    Text("（共 \(info.coveredDates.count) 期）")
                        .font(.caption2).foregroundStyle(.tertiary)
                }
                HStack(spacing: 6) {
                    Text("最后一期开奖日").font(.caption).foregroundStyle(.secondary)
                    Text("\(DrawCalendar.shortDate(last))（\(DrawCalendar.weekdayName(last))）")
                        .font(.subheadline.bold())
                        .foregroundStyle(statusColor)
                    Text(statusText)
                        .font(.caption.bold())
                        .foregroundStyle(statusColor)
                }
                // 累积奖金：已开奖期数中我的号码累计中奖金额
                let win = vm.cumulativeWin(for: record)
                HStack(spacing: 6) {
                    Text("已开奖 \(win.drawnCount)/\(win.totalCount) 期")
                        .font(.caption).foregroundStyle(.secondary)
                    Text("累积奖金 ¥\(amountText(win.amount))")
                        .font(.subheadline.bold())
                        .foregroundStyle(win.amount > 0 ? .orange : .secondary)
                }
                Text("请在最后一期开奖日之前购买下一批，建议从 \(DrawCalendar.shortDate(nextStart))（\(DrawCalendar.weekdayName(nextStart))）开始，避免断档")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(cornerRadius: 8)
    }

    private var statusText: String {
        if info.overdueDays > 0 { return "已过期 \(info.overdueDays) 天，请尽快购买" }
        if info.daysUntilDeadline == 0 { return "今天截止，请今天购买下一批" }
        return "还剩 \(info.daysUntilDeadline) 天"
    }

    private var statusColor: Color {
        if info.overdueDays > 0 { return .red }
        if info.daysUntilDeadline <= 3 { return .orange }
        return .green
    }
}
