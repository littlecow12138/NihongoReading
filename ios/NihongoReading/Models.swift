import Foundation

struct TokenSpan: Codable, Hashable {
    let text: String
    let reading: String?
}

struct Passage: Codable, Identifiable {
    let id: String
    let scene: String
    let body: String
    let bodyWithReadings: String
    let tokens: [TokenSpan]
    let difficulty: Int
    let setNumber: Int

    enum CodingKeys: String, CodingKey {
        case id, scene, body, tokens, difficulty
        case bodyWithReadings = "body_with_readings"
        case setNumber = "set_number"
    }
}

struct HomePayload: Codable {
    let dueCount: Int
    let notesCount: Int

    enum CodingKeys: String, CodingKey {
        case dueCount = "due_count"
        case notesCount = "notes_count"
    }
}

struct GradeSentence: Codable, Hashable {
    let source: String
    let comment: String
    let ok: Bool
}

struct NoteDraft: Codable, Hashable {
    let kind: String
    let jp: String
    let reading: String
    let meaning: String
    let example: String?
}

struct GradeResult: Codable {
    let score: Int
    let summary: String
    let sentences: [GradeSentence]
    let notes: [NoteDraft]
}

struct NoteItem: Codable, Identifiable, Hashable {
    let id: String
    let kind: String
    let jp: String
    let reading: String
    let meaning: String
    let example: String?
    let source: String?
    let addedAt: String
    let ease: Double
    let intervalDays: Int
    let due: String
    let lapses: Int
    let hasAudio: Bool
    let audioMime: String?

    enum CodingKeys: String, CodingKey {
        case id, kind, jp, reading, meaning, example, source, ease, due, lapses
        case addedAt = "added_at"
        case intervalDays = "interval_days"
        case hasAudio = "has_audio"
        case audioMime = "audio_mime"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        kind = try container.decode(String.self, forKey: .kind)
        jp = try container.decode(String.self, forKey: .jp)
        reading = try container.decode(String.self, forKey: .reading)
        meaning = try container.decode(String.self, forKey: .meaning)
        example = try container.decodeIfPresent(String.self, forKey: .example)
        source = try container.decodeIfPresent(String.self, forKey: .source)
        addedAt = try container.decode(String.self, forKey: .addedAt)
        ease = try container.decode(Double.self, forKey: .ease)
        intervalDays = try container.decode(Int.self, forKey: .intervalDays)
        due = try container.decode(String.self, forKey: .due)
        lapses = try container.decode(Int.self, forKey: .lapses)
        hasAudio = try container.decodeIfPresent(Bool.self, forKey: .hasAudio) ?? true
        audioMime = try container.decodeIfPresent(String.self, forKey: .audioMime)
    }

    var kindLabel: String {
        switch kind {
        case "word": return "生词"
        case "grammar": return "语法"
        case "phrase": return "搭配"
        default: return kind
        }
    }

    var spokenText: String {
        reading.isEmpty ? jp : reading
    }
}

struct AttemptResult: Codable {
    let id: String
    let passageId: String
    let status: String
    let score: Int?
    let grade: GradeResult?
    let newNotes: [NoteItem]

    enum CodingKeys: String, CodingKey {
        case id, status, score, grade
        case passageId = "passage_id"
        case newNotes = "new_notes"
    }
}

struct QuizItem: Codable, Identifiable {
    let id: String
    let itemType: String
    let prompt: String
    let promptWithReading: String
    let choices: [String]?
    let noteId: String?
    let reading: String?
    let jp: String?

    enum CodingKeys: String, CodingKey {
        case id, prompt, choices, reading, jp
        case itemType = "item_type"
        case promptWithReading = "prompt_with_reading"
        case noteId = "note_id"
    }

    /// Meaning questions show the Japanese word, so hearing it does not give away the answer.
    var showsJapanesePrompt: Bool {
        itemType == "meaning"
    }

    var spokenText: String {
        if let reading, !reading.isEmpty { return reading }
        if let jp, !jp.isEmpty { return jp }
        return prompt
    }
}

struct QuizPayload: Codable, Identifiable {
    let id: String
    let items: [QuizItem]
}

struct QuizSubmitResult: Codable {
    let id: String
    let quizId: String
    let score: Int
    let total: Int
    let detail: [QuizDetail]

    enum CodingKeys: String, CodingKey {
        case id, score, total, detail
        case quizId = "quiz_id"
    }
}

struct QuizDetail: Codable, Identifiable {
    let id: String
    let correct: Bool
    let expected: String
    let given: String
    let promptWithReading: String

    enum CodingKeys: String, CodingKey {
        case id, correct, expected, given
        case promptWithReading = "prompt_with_reading"
    }
}

struct APIErrorPayload: Codable {
    let detail: String
}
