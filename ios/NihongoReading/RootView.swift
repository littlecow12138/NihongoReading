import SwiftUI

enum TabItem: String, CaseIterable {
    case today = "今日"
    case practice = "练习"
    case notes = "笔记"
    case quiz = "测验"
}

struct RootView: View {
    @State private var tab: TabItem = .today
    @State private var path = NavigationPath()

    var body: some View {
        NavigationStack(path: $path) {
            VStack(spacing: 0) {
                Group {
                    switch tab {
                    case .today:
                        TodayView(path: $path, tab: $tab)
                    case .practice:
                        PracticeView(path: $path)
                    case .notes:
                        NotesView(path: $path)
                    case .quiz:
                        QuizView()
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                tabBar
            }
            .background(Theme.washi.ignoresSafeArea())
            .navigationDestination(for: Route.self) { route in
                switch route {
                case .settings:
                    SettingsView()
                case .review:
                    ReviewView()
                case .note(let item):
                    NoteDetailView(note: item)
                case .result(let result):
                    ResultView(result: result, path: $path, tab: $tab)
                }
            }
        }
        .tint(Theme.shu)
    }

    private var tabBar: some View {
        HStack {
            ForEach(TabItem.allCases, id: \.self) { item in
                Button {
                    tab = item
                    path = NavigationPath()
                } label: {
                    VStack(spacing: 4) {
                        Text(item.rawValue)
                            .font(.system(size: 13, weight: tab == item ? .semibold : .regular))
                            .foregroundStyle(tab == item ? Theme.shu : Theme.muted)
                        Capsule()
                            .fill(tab == item ? Theme.shu : Color.clear)
                            .frame(width: 18, height: 3)
                    }
                    .frame(maxWidth: .infinity, minHeight: 54)
                }
                .buttonStyle(.plain)
            }
        }
        .background(Theme.card)
        .overlay(alignment: .top) { Rectangle().fill(Theme.line).frame(height: 1) }
    }
}

enum Route: Hashable {
    case settings
    case review
    case note(NoteItem)
    case result(AttemptResult)
}

extension AttemptResult: Hashable {
    static func == (lhs: AttemptResult, rhs: AttemptResult) -> Bool { lhs.id == rhs.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}
