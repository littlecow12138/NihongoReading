import SwiftUI

struct QuizView: View {
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var library: LibraryStore
    @State private var quiz: QuizPayload?
    @State private var index = 0
    @State private var answers: [String: String] = [:]
    @State private var result: QuizSubmitResult?
    @State private var errorText: String?
    @State private var loading = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                if let result {
                    Text("测验结果")
                        .font(.system(size: 28, weight: .bold))
                        .foregroundStyle(Theme.ink)
                    CardBlock {
                        Text("本次得分").font(.system(size: 13)).foregroundStyle(Theme.muted)
                        Text("\(result.score) / \(result.total)")
                            .font(.system(size: 36, weight: .bold))
                            .foregroundStyle(Theme.shu)
                        ForEach(result.detail.filter { !$0.correct }) { item in
                            Text("\(item.promptWithReading) 应是 \(item.expected)")
                                .foregroundStyle(Theme.kincha)
                        }
                    }
                    AppButton(title: "再来一份", kind: .secondary) {
                        self.result = nil
                        quiz = nil
                        Task { await start() }
                    }
                } else if let quiz, index < quiz.items.count {
                    let item = quiz.items[index]
                    Text("阶段测验").font(.system(size: 12)).foregroundStyle(Theme.muted)
                    Text("第 \(index + 1) 题")
                        .font(.system(size: 28, weight: .bold))
                        .foregroundStyle(Theme.ink)
                    Text("共 \(quiz.items.count) 题 · 来自笔记")
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.muted)
                    if let choices = item.choices {
                        CardBlock {
                            HStack(alignment: .top, spacing: 8) {
                                Text(settings.showReadings ? item.promptWithReading : item.prompt)
                                    .foregroundStyle(Theme.ink)
                                Spacer(minLength: 8)
                                if item.showsJapanesePrompt {
                                    PlayAudioButton(noteId: item.noteId, fallbackText: item.spokenText)
                                }
                            }
                            ForEach(choices, id: \.self) { choice in
                                AppButton(
                                    title: choice,
                                    kind: answers[item.id] == choice ? .choiceOn : .choice
                                ) {
                                    answers[item.id] = choice
                                }
                            }
                        }
                        AppButton(title: index == quiz.items.count - 1 ? "提交答案" : "下一题") {
                            advance(from: item, typed: nil)
                        }
                    } else {
                        QuizTypedQuestion(
                            item: item,
                            showReadings: settings.showReadings,
                            isLast: index == quiz.items.count - 1
                        ) { typed in
                            advance(from: item, typed: typed)
                        }
                        .id(item.id)
                    }
                } else if loading {
                    Text("正在出题…").foregroundStyle(Theme.muted)
                } else {
                    Text("测验").font(.system(size: 28, weight: .bold)).foregroundStyle(Theme.ink)
                    AppButton(title: "开始测验") { Task { await start() } }
                }

                if let errorText {
                    Text(errorText).foregroundStyle(Theme.shu).font(.system(size: 13))
                }
            }
            .padding(16)
        }
        .scrollDismissesKeyboard(.interactively)
    }

    private func advance(from item: QuizItem, typed: String?) {
        if let typed {
            answers[item.id] = typed
        }
        if let quiz, index == quiz.items.count - 1 {
            Task { await submit() }
        } else {
            index += 1
        }
    }

    private func start() async {
        loading = true
        defer { loading = false }
        do {
            quiz = try await APIClient.shared.createQuiz()
            index = 0
            answers = [:]
            errorText = nil
        } catch {
            errorText = error.localizedDescription
        }
    }

    private func submit() async {
        guard let quiz else { return }
        do {
            result = try await APIClient.shared.submitQuiz(id: quiz.id, answers: answers)
            library.invalidate()
        } catch {
            errorText = error.localizedDescription
        }
    }
}

private struct QuizTypedQuestion: View {
    let item: QuizItem
    let showReadings: Bool
    let isLast: Bool
    let onAdvance: (String) -> Void

    @State private var typed = ""
    @FocusState private var answerFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            CardBlock {
                HStack(alignment: .top, spacing: 8) {
                    Text(showReadings ? item.promptWithReading : item.prompt)
                        .foregroundStyle(Theme.ink)
                    Spacer(minLength: 8)
                    if item.showsJapanesePrompt {
                        PlayAudioButton(noteId: item.noteId, fallbackText: item.spokenText)
                    }
                }
                TextField("写出答案", text: $typed)
                    .focused($answerFocused)
                    .foregroundStyle(Theme.ink)
                    .padding(10)
                    .background(Theme.card)
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.line, lineWidth: 1.5))
                    .onSubmit { answerFocused = false }
            }
            AppButton(title: isLast ? "提交答案" : "下一题") {
                answerFocused = false
                onAdvance(typed)
            }
        }
    }
}
