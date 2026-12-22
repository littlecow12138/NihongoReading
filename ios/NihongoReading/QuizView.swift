import SwiftUI

struct QuizView: View {
    @EnvironmentObject private var settings: AppSettings
    @State private var quiz: QuizPayload?
    @State private var index = 0
    @State private var answers: [String: String] = [:]
    @State private var typed = ""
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
                    CardBlock {
                        Text(settings.showReadings ? item.promptWithReading : item.prompt)
                            .foregroundStyle(Theme.ink)
                        if let choices = item.choices {
                            ForEach(choices, id: \.self) { choice in
                                AppButton(
                                    title: choice,
                                    kind: answers[item.id] == choice ? .choiceOn : .choice
                                ) {
                                    answers[item.id] = choice
                                }
                            }
                        } else {
                            TextField("写出答案", text: $typed)
                                .foregroundStyle(Theme.ink)
                                .padding(10)
                                .background(Theme.card)
                                .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.line, lineWidth: 1.5))
                        }
                    }
                    AppButton(title: index == quiz.items.count - 1 ? "提交答案" : "下一题") {
                        if item.choices == nil { answers[item.id] = typed }
                        typed = ""
                        if index == quiz.items.count - 1 {
                            Task { await submit() }
                        } else {
                            index += 1
                        }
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
        } catch {
            errorText = error.localizedDescription
        }
    }
}
