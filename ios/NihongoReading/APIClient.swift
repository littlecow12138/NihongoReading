import Foundation

enum APIError: LocalizedError {
    case message(String)

    var errorDescription: String? {
        switch self {
        case .message(let text): return text
        }
    }
}

final class APIClient {
    static let shared = APIClient()

    private let decoder = JSONDecoder()
    private let encoder = JSONEncoder()

    func home() async throws -> HomePayload {
        try await get("/v1/home")
    }

    func nextPassage() async throws -> Passage {
        try await post("/v1/passages/next", body: Optional<String>.none)
    }

    func submitAttempt(passageId: String, translation: String, marked: [String], clientId: String) async throws -> AttemptResult {
        struct Body: Encodable {
            let passage_id: String
            let translation: String
            let marked_words: [String]
            let client_attempt_id: String
        }
        return try await post("/v1/attempts", body: Body(
            passage_id: passageId,
            translation: translation,
            marked_words: marked,
            client_attempt_id: clientId
        ))
    }

    func notes(kind: String?, query: String?) async throws -> [NoteItem] {
        var items: [URLQueryItem] = []
        if let kind, kind != "all" { items.append(URLQueryItem(name: "kind", value: kind)) }
        if let query, !query.isEmpty { items.append(URLQueryItem(name: "q", value: query)) }
        return try await get("/v1/notes", query: items)
    }

    func reviewsToday() async throws -> [NoteItem] {
        try await get("/v1/reviews/today")
    }

    func rateReview(id: String, rating: String) async throws -> NoteItem {
        struct Body: Encodable { let rating: String }
        return try await post("/v1/reviews/\(id)", body: Body(rating: rating))
    }

    func createQuiz() async throws -> QuizPayload {
        try await post("/v1/quizzes", body: Optional<String>.none)
    }

    func submitQuiz(id: String, answers: [String: String]) async throws -> QuizSubmitResult {
        struct Body: Encodable { let answers: [String: String] }
        return try await post("/v1/quizzes/\(id)/submit", body: Body(answers: answers))
    }

    private func get<T: Decodable>(_ path: String, query: [URLQueryItem] = []) async throws -> T {
        var components = URLComponents(url: AppConfig.baseURL.appending(path: path), resolvingAgainstBaseURL: false)!
        if !query.isEmpty { components.queryItems = query }
        var request = URLRequest(url: components.url!)
        request.httpMethod = "GET"
        return try await send(request)
    }

    private func post<T: Decodable, B: Encodable>(_ path: String, body: B?) async throws -> T {
        var request = URLRequest(url: AppConfig.baseURL.appending(path: path))
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if let body {
            request.httpBody = try encoder.encode(body)
        }
        return try await send(request)
    }

    private func send<T: Decodable>(_ request: URLRequest) async throws -> T {
        var request = request
        request.setValue("Bearer \(AppConfig.accessToken)", forHTTPHeaderField: "Authorization")
        request.timeoutInterval = 70
        let (data, response) = try await URLSession.shared.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        if status >= 400 {
            if let payload = try? decoder.decode(APIErrorPayload.self, from: data) {
                throw APIError.message(payload.detail)
            }
            throw APIError.message("请求失败，请稍后重试")
        }
        return try decoder.decode(T.self, from: data)
    }
}
