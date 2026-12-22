import SwiftUI

struct TodayView: View {
    @Binding var path: NavigationPath
    @Binding var tab: TabItem
    @State private var home: HomePayload?
    @State private var errorText: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(Date.now.formatted(.dateTime.month().day().weekday()))
                            .font(.system(size: 12))
                            .foregroundStyle(Theme.muted)
                        Text("今日")
                            .font(.system(size: 28, weight: .bold))
                            .foregroundStyle(Theme.ink)
                    }
                    Spacer()
                    Button {
                        path.append(Route.settings)
                    } label: {
                        Image(systemName: "gearshape")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(Theme.ai)
                            .frame(width: 36, height: 36)
                            .background(Theme.card)
                            .overlay(Circle().stroke(Theme.line, lineWidth: 1.5))
                    }
                    .accessibilityLabel("设置")
                }

                CardBlock {
                    Text("到期生词").font(.system(size: 13)).foregroundStyle(Theme.muted)
                    Text("\(home?.dueCount ?? 0)")
                        .font(.system(size: 34, weight: .bold))
                        .foregroundStyle(Theme.shu)
                    Text("新词优先，其次是错过的词。每天最多 20 条。")
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.muted)
                    AppButton(title: "开始复习") { path.append(Route.review) }
                }

                CardBlock {
                    Text("今日练习").font(.system(size: 13)).foregroundStyle(Theme.muted)
                    Text(home?.currentPassage?.scene ?? "下一组短文")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(Theme.ink)
                    Text("第 \(home?.setNumber ?? 1) 组。先读短文，再写中文翻译。短文下不给词义。")
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.muted)
                    AppButton(title: "开始练习") { tab = .practice }
                }

                CardBlock {
                    Text("阶段测验").font(.system(size: 13)).foregroundStyle(Theme.muted)
                    Text("笔记已积累 \(home?.notesCount ?? 0) 条")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(Theme.ink)
                    Text("从到期和易错条目出题，检查生词、读音和固定搭配。")
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.muted)
                    AppButton(title: "开始测验", kind: .secondary) { tab = .quiz }
                }

                if let errorText {
                    Text(errorText).foregroundStyle(Theme.shu).font(.system(size: 13))
                }
            }
            .padding(16)
        }
        .task { await load() }
        .onAppear { Task { await load() } }
        .refreshable { await load() }
    }

    private func load() async {
        do {
            home = try await APIClient.shared.home()
            errorText = nil
        } catch {
            errorText = error.localizedDescription
        }
    }
}
