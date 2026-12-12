import SwiftUI

/// 我的号码：添加/删除号码，并显示与最新一期的中奖情况
struct MyNumbersView: View {
    @EnvironmentObject var vm: AppViewModel

    @State private var name = ""
    @State private var frontInputs = Array(repeating: "", count: 5)
    @State private var backInputs = Array(repeating: "", count: 2)
    @State private var isAdditional = false
    @State private var validationMessage: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                addForm
                savedList
            }
            .padding(.horizontal)
            .padding(.bottom, 16)
        }
    }

    // MARK: - 添加表单

    private var addForm: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("添加我的号码").font(.headline)
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    Text("前区").font(.caption).foregroundStyle(.secondary)
                    ForEach(0..<5, id: \.self) { i in
                        numberField($frontInputs[i])
                    }
                }
                HStack(spacing: 6) {
                    Text("后区").font(.caption).foregroundStyle(.secondary)
                    ForEach(0..<2, id: \.self) { i in
                        numberField($backInputs[i])
                    }
                }
                HStack(spacing: 8) {
                    TextField("备注（可选）", text: $name)
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 120)
                    Toggle("追加", isOn: $isAdditional)
                        .toggleStyle(.checkbox)
                    Spacer()
                    Button("保存号码") { save() }
                        .glassButtonStyle()
                        .disabled(!isFormValid)
                }
                if let msg = validationMessage {
                    Text(msg).font(.caption).foregroundStyle(.red)
                }
            }
            .padding(8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassCard(cornerRadius: 10)
        }
    }

    private func numberField(_ text: Binding<String>) -> some View {
        TextField("", text: text)
            .textFieldStyle(.roundedBorder)
            .frame(width: 46)
            .multilineTextAlignment(.center)
            .onChange(of: text.wrappedValue) { newValue in
                text.wrappedValue = String(newValue.filter(\.isNumber).prefix(2))
            }
    }

    private var isFormValid: Bool {
        parsedNumber() != nil
    }

    private func parsedNumber() -> (front: [Int], back: [Int])? {
        let front = frontInputs.compactMap(Int.init)
        let back = backInputs.compactMap(Int.init)
        guard front.count == 5, back.count == 2,
              front.allSatisfy({ (1...35).contains($0) }),
              back.allSatisfy({ (1...12).contains($0) }),
              Set(front).count == 5, Set(back).count == 2 else { return nil }
        return (front.sorted(), back.sorted())
    }

    private func save() {
        guard let (front, back) = parsedNumber() else {
            validationMessage = "号码不合法：前区需 5 个 1-35 的不重复号码，后区需 2 个 1-12 的不重复号码"
            return
        }
        vm.addMyNumber(MyNumber(name: name.trimmingCharacters(in: .whitespaces),
                                front: front,
                                back: back,
                                isAdditional: isAdditional))
        frontInputs = Array(repeating: "", count: 5)
        backInputs = Array(repeating: "", count: 2)
        name = ""
        isAdditional = false
        validationMessage = nil
    }

    // MARK: - 已保存号码

    @ViewBuilder
    private var savedList: some View {
        if vm.myNumbers.isEmpty {
            Text("还没有保存的号码，先在上方添加一组")
                .foregroundStyle(.secondary)
                .padding(.top, 4)
        } else {
            ForEach(vm.myNumbers) { number in
                MyNumberRow(number: number)
            }
        }
    }
}

/// 单组我的号码行
struct MyNumberRow: View {
    @EnvironmentObject var vm: AppViewModel
    let number: MyNumber

    var body: some View {
        HStack(spacing: 10) {
            Text(number.name.isEmpty ? "未命名" : number.name)
                .font(.subheadline)
                .frame(width: 90, alignment: .leading)
                .lineLimit(1)
            HStack(spacing: 5) {
                ForEach(number.front, id: \.self) { NumberBall(number: $0, isFront: true, size: 26) }
                ForEach(number.back, id: \.self) { NumberBall(number: $0, isFront: false, size: 26) }
            }
            if number.isAdditional {
                Text("追加")
                    .font(.caption2)
                    .padding(.horizontal, 5).padding(.vertical, 2)
                    .background(Capsule().fill(Color.purple.opacity(0.15)))
                    .foregroundStyle(.purple)
            }
            Spacer()
            // 与最新一期的核对结果
            if let draw = vm.latestDraw {
                let match = PrizeMatcher.match(myNumber: number, draw: draw)
                if match.isWin {
                    Text("上期中 \(match.tier.title) ¥\(amountText(match.amount))")
                        .font(.caption.bold())
                        .foregroundStyle(.orange)
                }
            }
            Button(role: .destructive) {
                vm.removeMyNumber(number)
            } label: {
                Image(systemName: "trash").font(.caption)
            }
            .buttonStyle(.borderless)
        }
        .padding(8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(cornerRadius: 8)
    }
}
