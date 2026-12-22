import SwiftUI

struct PracticeView: View {
    @Binding var path: NavigationPath
    @EnvironmentObject private var settings: AppSettings
    @State private var passage: Passage?
    @State private var translation = ""
    @State private var marked: Set<String> = []
    @State private var loading = false
    @State private var grading = false
    @State private var errorText: String?
    @State private var submitFailed = false
    @State private var clientAttemptId = UUID().uuidString

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                if let passage {
                    Text("第 \(passage.setNumber) 组")
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.muted)
                    Text(passage.scene)
                        .font(.system(size: 28, weight: .bold))
                        .foregroundStyle(Theme.ink)

                    CardBlock {
                        Text(settings.showReadings ? passage.bodyWithReadings : passage.body)
                            .font(.system(size: 20))
                            .foregroundStyle(Theme.ink)
                            .lineSpacing(8)
                        Text("把短文译成中文。译不出的词可以点一下做记号，这里不显示意思。")
                            .font(.system(size: 13))
                            .foregroundStyle(Theme.muted)
                        FlexibleTokenRow(tokens: passage.tokens, showReadings: settings.showReadings, marked: $marked)
                    }

                    Text("中文翻译")
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.muted)
                    TextEditor(text: $translation)
                        .scrollContentBackground(.hidden)
                        .foregroundStyle(Theme.ink)
                        .padding(10)
                        .frame(minHeight: 120)
                        .background(Theme.card)
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.line, lineWidth: 1.5))

                    if grading {
                        Text("正在批改，通常十几秒。")
                            .font(.system(size: 13))
                            .foregroundStyle(Theme.muted)
                    }

                    AppButton(title: grading ? "还在批改" : "提交翻译") {
                        Task { await submit() }
                    }
                    .disabled(grading || translation.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                } else if loading {
                    Text("正在出题…").foregroundStyle(Theme.muted)
                }

                if let errorText {
                    Text(errorText).foregroundStyle(Theme.shu).font(.system(size: 13))
                    AppButton(title: "重试", kind: .secondary) {
                        Task {
                            if submitFailed {
                                await submit()
                            } else {
                                await load()
                            }
                        }
                    }
                }
            }
            .padding(16)
        }
        .task { await load() }
    }

    private func load() async {
        loading = true
        defer { loading = false }
        do {
            passage = try await APIClient.shared.nextPassage()
            clientAttemptId = UUID().uuidString
            errorText = nil
            submitFailed = false
        } catch {
            errorText = error.localizedDescription
            submitFailed = false
        }
    }

    private func submit() async {
        guard let passage else { return }
        grading = true
        defer { grading = false }
        do {
            let result = try await APIClient.shared.submitAttempt(
                passageId: passage.id,
                translation: translation,
                marked: Array(marked),
                clientId: clientAttemptId
            )
            path.append(Route.result(result))
            translation = ""
            marked = []
            submitFailed = false
            errorText = nil
        } catch {
            submitFailed = true
            errorText = "还在批改或请求失败。可以再点提交，不会重复入库。"
        }
    }
}

struct FlexibleTokenRow: View {
    let tokens: [TokenSpan]
    let showReadings: Bool
    @Binding var marked: Set<String>

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(tokens, id: \.self) { token in
                let label = showReadings && token.reading != nil ? "\(token.text)（\(token.reading!)）" : token.text
                Button {
                    if marked.contains(token.text) {
                        marked.remove(token.text)
                    } else {
                        marked.insert(token.text)
                    }
                } label: {
                    Text(label)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Theme.ink)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(marked.contains(token.text) ? Theme.mark : Theme.washi)
                        .overlay(
                            Capsule().stroke(marked.contains(token.text) ? Theme.shu : Theme.line, lineWidth: 1.5)
                        )
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
    }
}
