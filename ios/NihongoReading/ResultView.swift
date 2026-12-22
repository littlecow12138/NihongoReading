import SwiftUI

struct ResultView: View {
    let result: AttemptResult
    @Binding var path: NavigationPath
    @Binding var tab: TabItem
    @EnvironmentObject private var settings: AppSettings

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    BackButton { path.removeLast() }
                    Text("批改")
                        .font(.system(size: 22, weight: .bold))
                        .foregroundStyle(Theme.ink)
                }

                CardBlock {
                    Text("本组得分").font(.system(size: 13)).foregroundStyle(Theme.muted)
                    Text("\(result.score ?? 0)")
                        .font(.system(size: 36, weight: .bold))
                        .foregroundStyle(Theme.shu)
                    if let summary = result.grade?.summary {
                        Text(summary).foregroundStyle(Theme.ink)
                    }
                    ForEach(result.grade?.sentences ?? [], id: \.self) { sentence in
                        Text(sentence.comment)
                            .foregroundStyle(sentence.ok ? Theme.matcha : Theme.kincha)
                    }
                }

                CardBlock {
                    Text("本轮新笔记").font(.system(size: 16, weight: .bold)).foregroundStyle(Theme.ink)
                    ForEach(result.newNotes) { note in
                        Text("\(note.kindLabel) \(settings.showReadings ? "\(note.jp)（\(note.reading)）" : note.jp) \(note.meaning)")
                            .foregroundStyle(Theme.ink)
                    }
                }

                AppButton(title: "回到今日") {
                    path = NavigationPath()
                    tab = .today
                }
            }
            .padding(16)
        }
        .background(Theme.washi.ignoresSafeArea())
        .navigationBarBackButtonHidden(true)
    }
}
