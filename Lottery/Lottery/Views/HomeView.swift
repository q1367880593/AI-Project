import SwiftUI

/// 顶部卡片：最新一期开奖号码 + 我的号码中奖汇总
struct HomeView: View {
    @EnvironmentObject var vm: AppViewModel

    var body: some View {
        VStack(spacing: 6) {
            HStack {
                Text("超级大乐透 · 最新开奖").font(.headline)
                Spacer()
                if let updated = vm.lastUpdated {
                    Text("更新于 \(updated.formatted(date: .omitted, time: .shortened))")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                Button {
                    Task { await vm.refreshLatest() }
                } label: {
                    if vm.isLoading {
                        ProgressView().controlSize(.small)
                    } else {
                        Label("刷新", systemImage: "arrow.clockwise")
                    }
                }
                .glassButtonStyle()
                .disabled(vm.isLoading)
            }

            if let draw = vm.latestDraw {
                VStack(spacing: 4) {
                    HStack(spacing: 5) {
                        ForEach(draw.frontNumbers, id: \.self) { NumberBall(number: $0, isFront: true, size: 36) }
                        ForEach(draw.backNumbers, id: \.self) { NumberBall(number: $0, isFront: false, size: 36) }
                    }
                    HStack(spacing: 6) {
                        Text("第 \(draw.drawNum) 期").font(.caption)
                        Text(draw.drawDate).font(.caption).foregroundStyle(.secondary)
                        if let pool = draw.poolBalance {
                            Text("奖池 \(pool) 元").font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    if let summary = vm.latestSummary, summary.winCount > 0 {
                        Text("我的号码：中 \(summary.winCount) 注，合计 ¥\(amountText(summary.totalAmount))")
                            .font(.caption.bold())
                            .foregroundStyle(.orange)
                    }
                }
            } else if vm.isLoading {
                ProgressView("正在拉取最新开奖…")
                    .padding(.vertical, 6)
            } else {
                Text(vm.errorMessage ?? "暂无开奖数据，点击右上角刷新")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 6)
            }
        }
        .padding(8)
        .glassCard(cornerRadius: 10)
        .padding(.horizontal)
    }
}
