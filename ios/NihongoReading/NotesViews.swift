import SwiftUI

struct NotesView: View {
    @Binding var path: NavigationPath
    var isActive: Bool
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var library: LibraryStore
    @State private var filter = "all"
    @State private var query = ""
    @State private var notes: [NoteItem] = []
    @State private var errorText: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text("笔记")
                    .font(.system(size: 28, weight: .bold))
                    .foregroundStyle(Theme.ink)

                HStack {
                    ForEach([("all", "全部"), ("word", "生词"), ("grammar", "语法"), ("phrase", "搭配")], id: \.0) { item in
                        Button(item.1) {
                            filter = item.0
                            applyCachedNotes()
                            Task { await load(force: true) }
                        }
                        .font(.system(size: 13, weight: .semibold))
                        .padding(.horizontal, 12)
                        .frame(minHeight: 32)
                        .foregroundStyle(filter == item.0 ? Theme.shuInk : Theme.ink)
                        .background(filter == item.0 ? Theme.ai : Theme.card)
                        .overlay(Capsule().stroke(filter == item.0 ? Theme.ai : Theme.line, lineWidth: 1.5))
                        .clipShape(Capsule())
                    }
                }

                TextField("冷たい", text: $query)
                    .foregroundStyle(Theme.ink)
                    .padding(10)
                    .background(Theme.card)
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.line, lineWidth: 1.5))
                    .onSubmit {
                        applyCachedNotes()
                        Task { await load(force: true) }
                    }

                ForEach(notes) { note in
                    CardBlock {
                        HStack(alignment: .top, spacing: 8) {
                            Button {
                                path.append(Route.note(note))
                            } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(note.jp).font(.system(size: 16, weight: .bold)).foregroundStyle(Theme.ink)
                                        Text(settings.showReadings ? "\(note.reading) · \(note.meaning)" : note.meaning)
                                            .font(.system(size: 12))
                                            .foregroundStyle(Theme.muted)
                                    }
                                    Spacer()
                                    Text(note.due).font(.system(size: 12)).foregroundStyle(Theme.shu)
                                }
                            }
                            .buttonStyle(.plain)
                            PlayAudioButton(noteId: note.id, fallbackText: note.spokenText)
                        }
                    }
                }

                if let errorText {
                    Text(errorText).foregroundStyle(Theme.shu).font(.system(size: 13))
                }
            }
            .padding(16)
        }
        .task(id: loadToken) {
            guard isActive else { return }
            applyCachedNotes()
            await load(force: false)
        }
        .refreshable { await load(force: true) }
        .onAppear { applyCachedNotes() }
    }

    private var loadToken: String {
        "\(isActive)-\(library.refreshGeneration)"
    }

    private func applyCachedNotes() {
        if let cached = library.notes(kind: filter, query: query) {
            notes = cached
        }
    }

    private func load(force: Bool) async {
        applyCachedNotes()
        do {
            notes = try await library.loadNotes(kind: filter, query: query, force: force)
            errorText = nil
        } catch {
            errorText = error.localizedDescription
        }
    }
}

struct NoteDetailView: View {
    let note: NoteItem
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var settings: AppSettings
    @ObservedObject private var player = NoteAudioPlayer.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                BackButton { dismiss() }
                Spacer()
            }
            CardBlock {
                HStack(alignment: .top) {
                    Text(note.kindLabel).font(.system(size: 12)).foregroundStyle(Theme.ai)
                    Spacer()
                    PlayAudioButton(noteId: note.id, fallbackText: note.spokenText)
                }
                Text(note.jp).font(.system(size: 28, weight: .bold)).foregroundStyle(Theme.ink)
                if settings.showReadings {
                    Text(note.reading).foregroundStyle(Theme.ai)
                }
                Text(note.meaning).foregroundStyle(Theme.ink)
                if let example = note.example {
                    Text("原句：\(example)").font(.system(size: 13)).foregroundStyle(Theme.muted)
                }
                if let source = note.source {
                    Text("出处：\(source)").font(.system(size: 13)).foregroundStyle(Theme.muted)
                }
                Text("下次复习：\(note.due) · 答错 \(note.lapses) 次")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.muted)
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
    }
}
