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
    let setNumber: Int
    let currentPassage: Passage?

    enum CodingKeys: String, CodingKey {
        case dueCount = "due_count"
        case notesCount = "notes_count"
        case setNumber = "set_number"
        case currentPassage = "current_passage"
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

    enum CodingKeys: String, CodingKey {
        case id, kind, jp, reading, meaning, example, source, ease, due, lapses
        case addedAt = "added_at"
        case intervalDays = "interval_days"
    }

    var kindLabel: String {
        switch kind {
        case "word": return "生词"
        case "grammar": return "语法"
        case "phrase": return "搭配"
        default: return kind
        }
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

    enum CodingKeys: String, CodingKey {
        case id, prompt, choices
        case itemType = "item_type"
        case promptWithReading = "prompt_with_reading"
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
