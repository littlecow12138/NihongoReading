import SwiftUI

enum Theme {
    static let washi = Color(red: 243 / 255, green: 235 / 255, blue: 221 / 255)
    static let card = Color(red: 255 / 255, green: 248 / 255, blue: 238 / 255)
    static let ink = Color(red: 42 / 255, green: 36 / 255, blue: 28 / 255)
    static let muted = Color(red: 111 / 255, green: 101 / 255, blue: 90 / 255)
    static let line = Color(red: 226 / 255, green: 213 / 255, blue: 195 / 255)
    static let shu = Color(red: 194 / 255, green: 69 / 255, blue: 45 / 255)
    static let shuInk = Color(red: 255 / 255, green: 248 / 255, blue: 238 / 255)
    static let ai = Color(red: 47 / 255, green: 74 / 255, blue: 110 / 255)
    static let matcha = Color(red: 63 / 255, green: 107 / 255, blue: 78 / 255)
    static let kincha = Color(red: 168 / 255, green: 116 / 255, blue: 42 / 255)
    static let mark = Color(red: 243 / 255, green: 210 / 255, blue: 200 / 255)
}

enum AppButtonKind {
    case primary, secondary, ghost, forgot, fuzzy, known, choice, choiceOn
}

struct AppButton: View {
    let title: String
    var kind: AppButtonKind = .primary
    var compact = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 15, weight: .semibold))
                .frame(maxWidth: compact ? nil : .infinity)
                .frame(minHeight: kind == .ghost ? 36 : 46)
                .padding(.horizontal, compact ? 12 : 16)
                .foregroundStyle(foreground)
                .background(background)
                .overlay(
                    RoundedRectangle(cornerRadius: kind == .ghost ? 999 : 14)
                        .stroke(border, lineWidth: 1.5)
                )
                .clipShape(RoundedRectangle(cornerRadius: kind == .ghost ? 999 : 14))
        }
        .buttonStyle(.plain)
    }

    private var foreground: Color {
        switch kind {
        case .primary, .known: return Theme.shuInk
        case .secondary, .ghost: return Theme.ai
        case .forgot, .choiceOn: return Theme.shu
        case .fuzzy: return Theme.kincha
        case .choice: return Theme.ink
        }
    }

    private var background: Color {
        switch kind {
        case .primary: return Theme.shu
        case .known: return Theme.matcha
        case .choice, .choiceOn: return Theme.card
        default: return .clear
        }
    }

    private var border: Color {
        switch kind {
        case .primary: return Theme.shu
        case .secondary: return Theme.ai
        case .ghost: return .clear
        case .forgot: return Theme.shu
        case .fuzzy: return Theme.kincha
        case .known: return Theme.matcha
        case .choice: return Theme.line
        case .choiceOn: return Theme.shu
        }
    }
}

struct CardBlock<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            content
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.card)
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(Theme.line, lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 18))
    }
}

struct PlayAudioButton: View {
    var noteId: String?
    var fallbackText: String
    @ObservedObject private var player = NoteAudioPlayer.shared

    private var playbackId: String {
        noteId ?? fallbackText
    }

    var body: some View {
        Button {
            Task { await player.play(noteId: noteId, fallbackText: fallbackText) }
        } label: {
            Image(systemName: player.playingId == playbackId ? "speaker.wave.2.fill" : "speaker.wave.2")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(Theme.ai)
                .frame(width: 36, height: 36)
                .background(Theme.card)
                .overlay(Circle().stroke(Theme.line, lineWidth: 1.5))
                .clipShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("播放读音")
    }
}

struct BackButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "chevron.left")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(Theme.ai)
                .frame(width: 36, height: 36)
                .background(Theme.card)
                .overlay(Circle().stroke(Theme.line, lineWidth: 1.5))
                .clipShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("返回")
    }
}
