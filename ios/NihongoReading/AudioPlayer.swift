import AVFoundation
import Foundation

@MainActor
final class NoteAudioPlayer: NSObject, ObservableObject, AVSpeechSynthesizerDelegate {
    static let shared = NoteAudioPlayer()

    @Published private(set) var playingId: String?
    @Published var errorText: String?

    private var player: AVAudioPlayer?
    private let synthesizer = AVSpeechSynthesizer()

    override init() {
        super.init()
        synthesizer.delegate = self
    }

    func play(noteId: String?, fallbackText: String) async {
        errorText = nil
        synthesizer.stopSpeaking(at: .immediate)
        player?.stop()
        let playbackId = noteId ?? fallbackText
        if let noteId {
            do {
                try AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio)
                try AVAudioSession.sharedInstance().setActive(true)
                let data = try await APIClient.shared.noteAudio(id: noteId)
                player = try AVAudioPlayer(data: data)
                player?.prepareToPlay()
                playingId = playbackId
                player?.play()
                return
            } catch {
                speakFallback(playbackId: playbackId, text: fallbackText)
                return
            }
        }
        speakFallback(playbackId: playbackId, text: fallbackText)
    }

    private func speakFallback(playbackId: String, text: String) {
        let spoken = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !spoken.isEmpty else {
            playingId = nil
            errorText = "这条笔记还没有读音音频"
            return
        }
        let utterance = AVSpeechUtterance(string: spoken)
        utterance.voice = AVSpeechSynthesisVoice(language: "ja-JP")
        utterance.rate = 0.45
        playingId = playbackId
        synthesizer.speak(utterance)
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor in
            self.playingId = nil
        }
    }
}
