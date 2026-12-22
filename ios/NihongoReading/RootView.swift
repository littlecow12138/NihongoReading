import SwiftUI
import UIKit

enum TabItem: String, CaseIterable {
    case today = "今日"
    case notes = "笔记"
    case quiz = "测验"
}

struct RootView: View {
    @EnvironmentObject private var library: LibraryStore
    @Environment(\.scenePhase) private var scenePhase
    @State private var tab: TabItem = .today
    @State private var path = NavigationPath()
    @State private var keyboardVisible = false
    @State private var openedTabs: Set<TabItem> = [.today]
    @State private var hasBeenActive = false

    var body: some View {
        NavigationStack(path: $path) {
            VStack(spacing: 0) {
                ZStack {
                    if openedTabs.contains(.today) {
                        TodayView(path: $path, tab: $tab, isActive: tab == .today)
                            .opacity(tab == .today ? 1 : 0)
                            .allowsHitTesting(tab == .today)
                            .accessibilityHidden(tab != .today)
                            .zIndex(tab == .today ? 1 : 0)
                    }
                    if openedTabs.contains(.notes) {
                        NotesView(path: $path, isActive: tab == .notes)
                            .opacity(tab == .notes ? 1 : 0)
                            .allowsHitTesting(tab == .notes)
                            .accessibilityHidden(tab != .notes)
                            .zIndex(tab == .notes ? 1 : 0)
                    }
                    if openedTabs.contains(.quiz) {
                        QuizView()
                            .opacity(tab == .quiz ? 1 : 0)
                            .allowsHitTesting(tab == .quiz)
                            .accessibilityHidden(tab != .quiz)
                            .zIndex(tab == .quiz ? 1 : 0)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                if !keyboardVisible {
                    tabBar
                }
            }
            .background(Theme.washi.ignoresSafeArea())
            .navigationDestination(for: Route.self) { route in
                Group {
                    switch route {
                    case .settings:
                        SettingsView()
                    case .review:
                        ReviewView()
                    case .note(let item):
                        NoteDetailView(note: item)
                    }
                }
                .enableInteractivePopGesture()
            }
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in
                setKeyboardVisible(true)
            }
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
                setKeyboardVisible(false)
            }
        }
        .tint(Theme.shu)
        .background(Theme.washi.ignoresSafeArea())
        .onChange(of: tab) { previous, next in
            openedTabs.insert(next)
            if previous == .quiz && next != .quiz {
                library.invalidate()
            }
        }
        .onChange(of: scenePhase) { previous, next in
            if next == .active {
                if hasBeenActive && previous != .active {
                    library.invalidate()
                }
                hasBeenActive = true
            }
        }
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

    private func setKeyboardVisible(_ visible: Bool) {
        // Instantly drop the custom tab bar so it does not animate against the keyboard.
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) {
            keyboardVisible = visible
        }
    }
}

enum Route: Hashable {
    case settings
    case review
    case note(NoteItem)
}
