import SwiftUI

/// 历史开奖记录：滚动到底自动加载更早记录，逐期标注我的号码中奖情况
struct HistoryView: View {
    @EnvironmentObject var vm: AppViewModel

    var body: some View {
        VStack(spacing: 8) {
            HStack {
                Text("共 \(vm.historyDraws.count) 期（本地缓存 + 官方数据）")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Button("清空缓存") { vm.clearAllCache() }
                    .font(.caption)
                    .glassButtonStyle()
            }
            .padding(.horizontal)

            ScrollView {
                LazyVStack(spacing: 6) {
                    ForEach(vm.historyDraws) { draw in
                        DrawRow(draw: draw)
                    }
                    // 滚动到底自动加载更早记录：id 随页码变化，确保持续触发
                    if vm.hasMorePages {
                        Color.clear
                            .frame(height: 1)
                            .id("loader-\(vm.currentPage)")
                            .onAppear {
                                Task { await vm.loadMoreHistory() }
                            }
                    }
                    if vm.isLoadingMore {
                        ProgressView().padding()
                    }
                    if vm.historyDraws.isEmpty && !vm.isLoading {
                        Text("暂无开奖记录，点击上方刷新按钮获取")
                            .foregroundStyle(.secondary)
                            .padding()
                    }
                }
                .padding(.horizontal)
                .padding(.bottom, 16)
            }
        }
    }
}

/// 单期开奖行
struct DrawRow: View {
    @EnvironmentObject var vm: AppViewModel
    let draw: DrawResult

    var body: some View {
        HStack(alignment: .center, spacing: 8) {
            // 左侧：期号行 + 彩球行，位置不受中奖信息影响
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Text("第 \(draw.drawNum) 期")
                        .font(.subheadline.bold())
                        .foregroundStyle(.secondary)
                    Text(draw.drawDate)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                HStack(spacing: 5) {
                    ForEach(draw.frontNumbers, id: \.self) { NumberBall(number: $0, isFront: true, size: 26) }
                    ForEach(draw.backNumbers, id: \.self) { NumberBall(number: $0, isFront: false, size: 26) }
                }
            }
            Spacer()
            // 右侧：中奖信息，相对左侧内容垂直居中
            let matches = vm.matches(for: draw)
            if !matches.isEmpty {
                VStack(alignment: .trailing, spacing: 3) {
                    ForEach(matches) { match in
                        VStack(alignment: .trailing, spacing: 1) {
                            Text(match.myNumber.name.isEmpty ? "我的号码" : match.myNumber.name)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                                .frame(maxWidth: 110, alignment: .trailing)
                            HStack(spacing: 4) {
                                Text("中 \(match.tier.title)")
                                    .font(.caption2.bold())
                                    .padding(.horizontal, 4).padding(.vertical, 1)
                                    .background(Capsule().fill(Color.orange.opacity(0.15)))
                                    .foregroundStyle(.orange)
                                Text("¥\(amountText(match.amount))")
                                    .font(.caption2.bold())
                                    .foregroundStyle(.orange)
                                if match.myNumber.isAdditional && (match.tier == .first || match.tier == .second) {
                                    Text("含追加").font(.caption2).foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }
            }
        }
        .padding(8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(cornerRadius: 8)
    }
}
