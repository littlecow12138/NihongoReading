import SwiftUI

struct ReviewView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var library: LibraryStore
    @State private var items: [NoteItem] = []
    @State private var index = 0
    @State private var flipped = false
    @State private var errorText: String?
    @ObservedObject private var player = NoteAudioPlayer.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                BackButton { dismiss() }
                Spacer()
                Text(items.isEmpty ? "0 / 0" : "\(min(index + 1, items.count)) / \(items.count)")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.muted)
            }

            if items.isEmpty {
                CardBlock {
                    Text("今天没有到期生词。在 Cursor 里练完一组后，新笔记会出现在这里。")
                        .foregroundStyle(Theme.ink)
                }
            } else if index < items.count {
                let item = items[index]
                ZStack(alignment: .topTrailing) {
                    CardBlock {
                        VStack(spacing: 8) {
                            if flipped {
                                Text(item.meaning)
                                    .font(.system(size: 36, weight: .bold))
                                Text(settings.showReadings ? "\(item.jp)（\(item.reading)）" : item.jp)
                                    .foregroundStyle(Theme.ai)
                                if let example = item.example {
                                    Text(example).font(.system(size: 13)).foregroundStyle(Theme.muted)
                                }
                            } else {
                                Text(item.jp).font(.system(size: 40, weight: .bold))
                                if settings.showReadings {
                                    Text(item.reading).foregroundStyle(Theme.ai)
                                }
                                Text("先想中文，再点卡片翻面")
                                    .font(.system(size: 13))
                                    .foregroundStyle(Theme.muted)
                            }
                        }
                        .foregroundStyle(Theme.ink)
                        .frame(maxWidth: .infinity, minHeight: 240)
                        .padding(.top, 28)
                    }
                    .contentShape(RoundedRectangle(cornerRadius: 18))
                    .onTapGesture {
                        flipped = true
                    }
                    .accessibilityLabel(flipped ? "卡片背面" : "点卡片翻面")
                    .accessibilityAddTraits(.isButton)
                    .accessibilityAction {
                        flipped = true
                    }

                    PlayAudioButton(noteId: item.id, fallbackText: item.spokenText)
                        .padding(10)
                }

                if flipped {
                    HStack(spacing: 8) {
                        AppButton(title: "忘了", kind: .forgot) { Task { await rate("forgot") } }
                        AppButton(title: "模糊", kind: .fuzzy) { Task { await rate("fuzzy") } }
                        AppButton(title: "记得", kind: .known) { Task { await rate("known") } }
                    }
                }
            } else {
                CardBlock {
                    Text("今日复习完成。")
                        .foregroundStyle(Theme.ink)
                    AppButton(title: "回到今日") { dismiss() }
                }
            }

            if let errorText {
                Text(errorText).foregroundStyle(Theme.shu).font(.system(size: 13))
            }
            if let audioError = player.errorText {
                Text(audioError).foregroundStyle(Theme.shu).font(.system(size: 13))
            }
            Spacer()
        }
        .padding(16)
        .background(Theme.washi.ignoresSafeArea())
        .navigationBarBackButtonHidden(true)
        .edgeSwipeBack()
        .task { await load() }
        .onDisappear { library.invalidate() }
    }

    private func load() async {
        do {
            items = try await APIClient.shared.reviewsToday()
            index = 0
            flipped = false
        } catch {
            errorText = error.localizedDescription
        }
    }

    private func rate(_ rating: String) async {
        guard index < items.count else { return }
        do {
            _ = try await APIClient.shared.rateReview(id: items[index].id, rating: rating)
            index += 1
            flipped = false
        } catch {
            errorText = error.localizedDescription
        }
    }
}
