import SwiftUI

@main
struct LotteryApp: App {
    @StateObject private var viewModel = AppViewModel()

    var body: some Scene {
        Window("大乐透开奖查询", id: "main") {
            ContentView()
                .environmentObject(viewModel)
                .frame(width: 400, height: 400)
        }
        .windowResizability(.contentSize)
    }
}
