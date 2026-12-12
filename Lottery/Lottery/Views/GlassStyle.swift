import SwiftUI

// MARK: - 液态玻璃样式（macOS 26+），旧系统自动回退

extension View {

    /// 液态玻璃卡片背景；macOS 26 以下回退为毛玻璃材质
    @ViewBuilder
    func glassCard(cornerRadius: CGFloat) -> some View {
        if #available(macOS 26.0, *) {
            self.glassEffect(.regular, in: RoundedRectangle(cornerRadius: cornerRadius))
        } else {
            self.background(
                RoundedRectangle(cornerRadius: cornerRadius)
                    .fill(.regularMaterial)
            )
        }
    }

    /// 液态玻璃按钮样式；macOS 26 以下回退为 prominent
    @ViewBuilder
    func glassButtonStyle() -> some View {
        if #available(macOS 26.0, *) {
            self.buttonStyle(.glass)
        } else {
            self.buttonStyle(.borderedProminent)
        }
    }

    /// 液态玻璃窗口背景（macOS 26 中材质自动渲染为液态玻璃）；旧系统保持默认窗口背景
    @ViewBuilder
    func glassWindowBackground() -> some View {
        if #available(macOS 26.0, *) {
            self.background(.thickMaterial)
        } else {
            self
        }
    }
}
