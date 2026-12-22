import Foundation
import SwiftUI

@MainActor
final class LibraryStore: ObservableObject {
    static let freshnessInterval: TimeInterval = 45

    @Published private(set) var home: HomePayload?
    @Published private(set) var notesByQuery: [String: [NoteItem]] = [:]
    @Published private(set) var refreshGeneration = 0

    private var homeLoadedAt: Date?
    private var notesLoadedAt: [String: Date] = [:]
    private var homeNeedsRefresh = true
    private var notesNeedRefresh = true
    private var homeInFlight: Task<HomePayload, Error>?
    private var notesInFlight: [String: Task<[NoteItem], Error>] = [:]

    func notes(kind: String, query: String) -> [NoteItem]? {
        notesByQuery[Self.notesKey(kind: kind, query: query)]
    }

    func isHomeFresh() -> Bool {
        guard !homeNeedsRefresh, home != nil, let homeLoadedAt else { return false }
        return Date().timeIntervalSince(homeLoadedAt) < Self.freshnessInterval
    }

    func isNotesFresh(kind: String, query: String) -> Bool {
        let key = Self.notesKey(kind: kind, query: query)
        guard !notesNeedRefresh, notesByQuery[key] != nil, let loadedAt = notesLoadedAt[key] else {
            return false
        }
        return Date().timeIntervalSince(loadedAt) < Self.freshnessInterval
    }

    func invalidate() {
        homeNeedsRefresh = true
        notesNeedRefresh = true
        refreshGeneration += 1
    }

    func loadHome(force: Bool) async throws -> HomePayload {
        if !force, isHomeFresh(), let home {
            return home
        }
        if let homeInFlight {
            return try await homeInFlight.value
        }
        let task = Task { try await APIClient.shared.home() }
        homeInFlight = task
        defer { homeInFlight = nil }
        let payload = try await task.value
        home = payload
        homeLoadedAt = Date()
        homeNeedsRefresh = false
        return payload
    }

    func loadNotes(kind: String, query: String, force: Bool) async throws -> [NoteItem] {
        let key = Self.notesKey(kind: kind, query: query)
        if !force, isNotesFresh(kind: kind, query: query), let cached = notesByQuery[key] {
            return cached
        }
        if let existing = notesInFlight[key] {
            return try await existing.value
        }
        let task = Task { try await APIClient.shared.notes(kind: kind, query: query) }
        notesInFlight[key] = task
        defer { notesInFlight[key] = nil }
        let items = try await task.value
        notesByQuery[key] = items
        notesLoadedAt[key] = Date()
        notesNeedRefresh = false
        return items
    }

    static func notesKey(kind: String, query: String) -> String {
        "\(kind)\u{1e}\(query)"
    }
}
