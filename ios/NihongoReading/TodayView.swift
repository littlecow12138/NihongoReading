import SwiftUI

struct TodayView: View {
    @Binding var path: NavigationPath
    @Binding var tab: TabItem
    var isActive: Bool
    @EnvironmentObject private var library: LibraryStore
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
                    Text("\(library.home?.dueCount ?? 0)")
                        .font(.system(size: 34, weight: .bold))
                        .foregroundStyle(Theme.shu)
                    Text("新词优先，其次是错过的词。每天最多 20 条。")
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.muted)
                    AppButton(title: "开始复习") { path.append(Route.review) }
                }

                CardBlock {
                    Text("笔记").font(.system(size: 13)).foregroundStyle(Theme.muted)
                    Text("已积累 \(library.home?.notesCount ?? 0) 条")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(Theme.ink)
                    Text("短文练习和批改在 Cursor 里完成。这里只收整理好的生词、语法和搭配。")
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.muted)
                    AppButton(title: "查看笔记", kind: .secondary) { tab = .notes }
                }

                CardBlock {
                    Text("阶段测验").font(.system(size: 13)).foregroundStyle(Theme.muted)
                    Text("从已有笔记出题")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(Theme.ink)
                    Text("检查生词、读音和固定搭配。测验不调用模型。")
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
        .background(Theme.washi)
        .task(id: loadToken) {
            guard isActive else { return }
            // Let the beige home frame commit before the first network call.
            await Task.yield()
            await load(force: false)
        }
        .refreshable { await load(force: true) }
        .onChange(of: path.count) { previous, next in
            guard isActive, next == 0, previous > 0 else { return }
            Task { await load(force: true) }
        }
    }

    private var loadToken: String {
        "\(isActive)-\(library.refreshGeneration)"
    }

    private func load(force: Bool) async {
        do {
            _ = try await library.loadHome(force: force)
            errorText = nil
        } catch {
            errorText = error.localizedDescription
        }
    }
}
