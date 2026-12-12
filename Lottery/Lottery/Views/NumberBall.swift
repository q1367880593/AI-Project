import SwiftUI
import Foundation

/// 号码球：前区红色、后区蓝色渐变圆球
struct NumberBall: View {
    let number: Int
    let isFront: Bool
    var size: CGFloat = 40

    var body: some View {
        Text(String(format: "%02d", number))
            .font(.system(size: size * 0.4, weight: .bold, design: .rounded))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(
                Circle().fill(
                    LinearGradient(
                        colors: isFront
                            ? [.red, Color(red: 0.85, green: 0.15, blue: 0.1)]
                            : [.blue, Color(red: 0.1, green: 0.35, blue: 0.85)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
            )
    }
}
