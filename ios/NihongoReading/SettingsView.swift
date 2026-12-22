import SwiftUI

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var settings: AppSettings

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                BackButton { dismiss() }
                Text("设置")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(Theme.ink)
            }
            CardBlock {
                Toggle(isOn: $settings.showReadings) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("标注日文读音")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(Theme.ink)
                        Text("打开后写成 冷たい（つめたい）。关掉后只显示汉字。")
                            .font(.system(size: 13))
                            .foregroundStyle(Theme.muted)
                    }
                }
                .tint(Theme.shu)
            }
            Spacer()
        }
        .padding(16)
        .background(Theme.washi.ignoresSafeArea())
        .navigationBarBackButtonHidden(true)
        .enableInteractivePopGesture()
    }
}
