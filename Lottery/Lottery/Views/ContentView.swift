import SwiftUI

struct ContentView: View {
    @EnvironmentObject var vm: AppViewModel
    @State private var section: SectionTab = .history

    enum SectionTab: String, CaseIterable {
        case history = "开奖记录"
        case reminder = "购买提醒"
        case myNumbers = "我的号码"
    }

    var body: some View {
        VStack(spacing: 6) {
            HomeView()

            Picker("", selection: $section) {
                ForEach(SectionTab.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .frame(maxWidth: 280)

            switch section {
            case .history:
                HistoryView()
            case .reminder:
                PurchaseReminderView()
            case .myNumbers:
                MyNumbersView()
            }
        }
        .padding(.vertical, 6)
    }
}
