//
//  TheatreSidebarViewModel.swift
//  Kino Booth
//
//  Created by Ashwin Paudel on 2026-04-22.
//

import Combine
import Foundation
import SwiftUI

@MainActor
final class TheatreSidebarViewModel: ObservableObject {
    // MARK: - Search
    @Published var searchText = ""
    @Published private(set) var searchResults: [LibrarySearchResult] = []
    @Published var isLoadingSearch = false
    @Published var searchErrorMessage: String?

    // MARK: - Selection + Detail
    @Published var selectedItem: LibrarySelection?
    @Published var detailContent: DetailContent?
    @Published var detailFilterText = ""
    @Published var isLoadingDetail = false
    @Published var detailErrorMessage: String?

    // MARK: - Favourites
    @Published private(set) var favouriteItems: [LibraryFavourite] = []

    private let favouritesKey = "kinobooth.libraryFavourites"
    private var searchTask: Task<Void, Never>?
    private var detailTask: Task<Void, Never>?

    private var knownChannels: [String: YouTubeChannel] = [:]
    private var knownPlaylists: [String: YouTubePlaylist] = [:]
    private var knownVideos: [String: YouTubeVideo] = [:]
    private var knownChannelStates: [String: ChannelBrowserState] = [:]
    private var knownPlaylistStates: [String: PlaylistBrowserState] = [:]

    init() {
        loadFavourites()
    }

    // MARK: - Derived Sections
    var favouriteChannels: [LibraryFavourite] {
        favouriteItems.filter { $0.kind == .channel }
    }

    var favouritePlaylists: [LibraryFavourite] {
        favouriteItems.filter { $0.kind == .playlist }
    }

    var visibleSearchResults: [LibrarySearchResult] {
        let query = searchText.trimmed
        guard !query.isEmpty else { return [] }
        return searchResults.sorted {
            $0.relevanceScore(for: query) > $1.relevanceScore(for: query)
        }
    }

    var channelResults: [LibrarySearchResult] {
        visibleSearchResults.filter { $0.kind == .channel }
    }

    var playlistResults: [LibrarySearchResult] {
        visibleSearchResults.filter { $0.kind == .playlist }
    }

    var videoResults: [LibrarySearchResult] {
        visibleSearchResults.filter { $0.kind == .video }
    }

    // MARK: - Search
    func onSearchTextChanged(_ newValue: String) {
        searchTask?.cancel()
        searchErrorMessage = nil

        let query = newValue.trimmed
        guard !query.isEmpty else {
            searchResults = []
            isLoadingSearch = false
            return
        }

        searchTask = Task {
            try? await Task.sleep(nanoseconds: 300_000_000)
            guard !Task.isCancelled else { return }
            await performSearch(query: query)
        }
    }

    func performSearch(query: String) async {
        isLoadingSearch = true
        searchErrorMessage = nil
        defer { isLoadingSearch = false }

        do {
            let results = try await YouTubeService.shared.searchLibrary(query: query)
            searchResults = results
            cache(results: results)
        } catch {
            searchResults = []
            searchErrorMessage = userFacingMessage(for: error, fallback: "Search failed.")
        }
    }

    // MARK: - Selection
    func selectFavourite(_ favourite: LibraryFavourite) {
        select(selection: favourite.selection)
    }

    func selectSearchResult(_ result: LibrarySearchResult) {
        cache(results: [result])
        select(selection: result.selection)
    }

    func select(selection: LibrarySelection) {
        selectedItem = selection
        detailFilterText = ""
        loadSelectedItem()
    }

    func goHome() {
        searchTask?.cancel()
        detailTask?.cancel()
        searchText = ""
        searchResults = []
        selectedItem = nil
        detailContent = nil
        detailFilterText = ""
        searchErrorMessage = nil
        detailErrorMessage = nil
        isLoadingSearch = false
        isLoadingDetail = false
    }

    func loadSelectedItem() {
        detailTask?.cancel()
        detailErrorMessage = nil

        guard let selectedItem else {
            detailContent = nil
            isLoadingDetail = false
            return
        }

        detailTask = Task {
            await loadDetail(for: selectedItem)
        }
    }

    private func loadDetail(for selection: LibrarySelection) async {
        isLoadingDetail = true
        detailErrorMessage = nil
        defer { isLoadingDetail = false }

        do {
            switch selection.kind {
            case .channel:
                if let cachedState = knownChannelStates[selection.itemID] {
                    detailContent = .channel(cachedState)
                    return
                }

                let state = try await YouTubeService.shared.fetchChannelBrowseData(channelId: selection.itemID)
                knownChannels[state.channel.id] = state.channel
                state.playlists.forEach { knownPlaylists[$0.id] = $0 }
                state.videos.forEach { knownVideos[$0.id] = $0 }
                knownChannelStates[state.channel.id] = state
                guard !Task.isCancelled else { return }
                detailContent = .channel(state)

            case .playlist:
                if let cachedState = knownPlaylistStates[selection.itemID] {
                    detailContent = .playlist(cachedState)
                    return
                }

                let state = try await YouTubeService.shared.fetchPlaylistBrowseData(playlistId: selection.itemID)
                knownPlaylists[state.playlist.id] = state.playlist
                state.videos.forEach { knownVideos[$0.id] = $0 }
                knownPlaylistStates[state.playlist.id] = state
                guard !Task.isCancelled else { return }
                detailContent = .playlist(state)

            case .video:
                let video = try await resolveVideo(id: selection.itemID)
                knownVideos[video.id] = video
                guard !Task.isCancelled else { return }
                detailContent = .video(video)
            }
        } catch {
            guard !Task.isCancelled else { return }
            detailContent = nil
            detailErrorMessage = userFacingMessage(for: error, fallback: "Unable to load that item.")
        }
    }

    private func resolveVideo(id: String) async throws -> YouTubeVideo {
        if let cached = knownVideos[id] {
            return cached
        }

        let fetched = try await YouTubeService.shared.fetchVideo(videoId: id)
        knownVideos[id] = fetched
        return fetched
    }

    // MARK: - Favourites
    func isFavourite(_ selection: LibrarySelection) -> Bool {
        favouriteItems.contains(where: { $0.kind == selection.kind && $0.itemID == selection.itemID })
    }

    func toggleFavourite(for selection: LibrarySelection) {
        if let index = favouriteItems.firstIndex(where: { $0.kind == selection.kind && $0.itemID == selection.itemID }) {
            favouriteItems.remove(at: index)
            saveFavourites()
            return
        }

        guard let favourite = makeFavourite(from: selection) else { return }
        favouriteItems.insert(favourite, at: 0)
        saveFavourites()
    }

    func openChannel(id: String) {
        select(selection: LibrarySelection(kind: .channel, itemID: id))
    }

    func openPlaylist(id: String) {
        select(selection: LibrarySelection(kind: .playlist, itemID: id))
    }

    // MARK: - Filtered Detail Content
    var filteredChannelVideos: [YouTubeVideo] {
        guard case let .channel(state)? = detailContent else { return [] }
        return filterVideos(state.videos)
    }

    var filteredChannelPlaylists: [YouTubePlaylist] {
        guard case let .channel(state)? = detailContent else { return [] }
        return filterPlaylists(state.playlists)
    }

    var filteredPlaylistVideos: [YouTubeVideo] {
        guard case let .playlist(state)? = detailContent else { return [] }
        return filterVideos(state.videos)
    }

    private func filterVideos(_ videos: [YouTubeVideo]) -> [YouTubeVideo] {
        let query = detailFilterText.trimmed
        guard !query.isEmpty else { return videos }
        return videos.filter { $0.matches(query: query) }
    }

    private func filterPlaylists(_ playlists: [YouTubePlaylist]) -> [YouTubePlaylist] {
        let query = detailFilterText.trimmed
        guard !query.isEmpty else { return playlists }
        return playlists.filter { $0.matches(query: query) }
    }

    // MARK: - Persistence
    private func saveFavourites() {
        guard let data = try? JSONEncoder().encode(favouriteItems) else { return }
        UserDefaults.standard.set(data, forKey: favouritesKey)
    }

    private func loadFavourites() {
        guard let data = UserDefaults.standard.data(forKey: favouritesKey),
              let saved = try? JSONDecoder().decode([LibraryFavourite].self, from: data) else { return }
        favouriteItems = saved
    }

    // MARK: - Helpers
    private func cache(results: [LibrarySearchResult]) {
        for result in results {
            switch result.kind {
            case .channel:
                knownChannels[result.itemID] = YouTubeChannel(
                    id: result.itemID,
                    name: result.title,
                    description: result.description,
                    thumbnailURL: result.thumbnailURL,
                    videoCount: result.itemCount ?? 0,
                    subscriberCount: subscriberCount(from: result.subtitle),
                    uploadsPlaylistId: nil
                )
            case .playlist:
                knownPlaylists[result.itemID] = YouTubePlaylist(
                    id: result.itemID,
                    title: result.title,
                    description: result.description,
                    thumbnailURL: result.thumbnailURL,
                    itemCount: result.itemCount ?? 0,
                    channelId: result.channelId ?? "",
                    channelTitle: result.channelTitle ?? result.subtitle,
                    publishedAt: result.publishedAt
                )
            case .video:
                knownVideos[result.itemID] = YouTubeVideo(
                    id: result.itemID,
                    title: result.title,
                    description: result.description,
                    thumbnailURL: result.thumbnailURL,
                    publishedAt: result.publishedAt ?? .distantPast,
                    channelId: result.channelId ?? "",
                    channelTitle: result.channelTitle ?? result.subtitle,
                    sourcePlaylistId: nil
                )
            }
        }
    }

    private func makeFavourite(from selection: LibrarySelection) -> LibraryFavourite? {
        switch selection.kind {
        case .channel:
            guard let channel = knownChannels[selection.itemID] else { return nil }
            return LibraryFavourite(
                kind: .channel,
                itemID: channel.id,
                title: channel.name,
                subtitle: "\(channel.subscriberCount.formatted()) subscribers",
                thumbnailURL: channel.thumbnailURL
            )
        case .playlist:
            guard let playlist = knownPlaylists[selection.itemID] else { return nil }
            return LibraryFavourite(
                kind: .playlist,
                itemID: playlist.id,
                title: playlist.title,
                subtitle: "\(playlist.itemCount.formatted()) videos • \(playlist.channelTitle)",
                thumbnailURL: playlist.thumbnailURL
            )
        case .video:
            return nil
        }
    }

    private func subscriberCount(from subtitle: String) -> Int {
        let digits = subtitle.filter(\.isNumber)
        return Int(digits) ?? 0
    }

    private func userFacingMessage(for error: Error, fallback: String) -> String {
        let description = error.localizedDescription
        guard !description.isEmpty else { return fallback }
        return description
    }
}

private extension String {
    var trimmed: String {
        trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var normalizedForSearch: String {
        folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
    }

    func looselyMatches(_ query: String) -> Bool {
        let normalizedSource = normalizedForSearch
        let normalizedQuery = query.normalizedForSearch

        if normalizedQuery.isEmpty {
            return true
        }

        if normalizedSource.contains(normalizedQuery) {
            return true
        }

        let tokens = normalizedQuery
            .split(whereSeparator: \.isWhitespace)
            .map(String.init)
            .filter { !$0.isEmpty }

        if !tokens.isEmpty, tokens.allSatisfy(normalizedSource.contains) {
            return true
        }

        var searchStart = normalizedSource.startIndex
        let compactQuery = normalizedQuery.replacingOccurrences(of: " ", with: "")
        for character in compactQuery {
            guard let match = normalizedSource[searchStart...].firstIndex(of: character) else {
                return false
            }
            searchStart = normalizedSource.index(after: match)
        }

        return true
    }
}

private extension LibrarySearchResult {
    func matches(query: String) -> Bool {
        [title, subtitle, description]
            .contains(where: { $0.looselyMatches(query) })
    }

    func relevanceScore(for query: String) -> Int {
        score(for: title, query: query) * 4
            + score(for: subtitle, query: query) * 2
            + score(for: description, query: query)
    }

    private func score(for text: String, query: String) -> Int {
        let normalizedText = text.normalizedForSearch
        let normalizedQuery = query.normalizedForSearch

        if normalizedText == normalizedQuery {
            return 1000
        }

        if normalizedText.contains(normalizedQuery) {
            return 250
        }

        let tokens = normalizedQuery
            .split(whereSeparator: \.isWhitespace)
            .map(String.init)
            .filter { !$0.isEmpty }

        let tokenHits = tokens.reduce(into: 0) { partialResult, token in
            if normalizedText.contains(token) {
                partialResult += 30
            }
        }

        if text.looselyMatches(query) {
            return max(60, tokenHits)
        }

        return tokenHits
    }
}

private extension YouTubeVideo {
    func matches(query: String) -> Bool {
        [title, description, channelTitle]
            .contains(where: { $0.looselyMatches(query) })
    }
}

private extension YouTubePlaylist {
    func matches(query: String) -> Bool {
        [title, description, channelTitle]
            .contains(where: { $0.looselyMatches(query) })
    }
}
