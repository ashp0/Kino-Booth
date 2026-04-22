//
//  ProviderService.swift
//  Kino Booth
//
//  Created by Ashwin Paudel on 2026-04-22.
//

import Foundation

final class YouTubeService {
    static let shared = YouTubeService()

    private let apiKey = "ENTER YOUR KEY"
    private let baseURL = "https://www.googleapis.com/youtube/v3"
    private let decoder = JSONDecoder()

    private init() {}

    // MARK: - Search
    func searchLibrary(query: String, maxResults: Int = 25) async throws -> [LibrarySearchResult] {
        if let directSelection = try await resolveDirectSelection(query: query) {
            return [directSelection]
        }

        let response: YouTubeSearchResponse = try await request(
            path: "search",
            queryItems: [
                URLQueryItem(name: "part", value: "snippet"),
                URLQueryItem(name: "type", value: "channel,playlist,video"),
                URLQueryItem(name: "maxResults", value: String(maxResults)),
                URLQueryItem(name: "q", value: query)
            ]
        )

        return response.items.compactMap { item in
            switch item.id.kind {
            case "youtube#channel":
                guard let channelID = item.id.channelId else { return nil }
                return LibrarySearchResult(
                    kind: .channel,
                    itemID: channelID,
                    title: item.snippet.title,
                    subtitle: "Channel",
                    description: item.snippet.description,
                    thumbnailURL: item.snippet.thumbnails.bestURL ?? "",
                    publishedAt: nil,
                    itemCount: nil,
                    channelId: channelID,
                    channelTitle: item.snippet.title
                )

            case "youtube#playlist":
                guard let playlistID = item.id.playlistId else { return nil }
                return LibrarySearchResult(
                    kind: .playlist,
                    itemID: playlistID,
                    title: item.snippet.title,
                    subtitle: item.snippet.channelTitle ?? "Playlist",
                    description: item.snippet.description,
                    thumbnailURL: item.snippet.thumbnails.bestURL ?? "",
                    publishedAt: Self.iso8601.date(from: item.snippet.publishedAt ?? ""),
                    itemCount: nil,
                    channelId: item.snippet.channelId,
                    channelTitle: item.snippet.channelTitle
                )

            case "youtube#video":
                guard let videoID = item.id.videoId else { return nil }
                let publishedAt = Self.iso8601.date(from: item.snippet.publishedAt ?? "") ?? Date.distantPast
                return LibrarySearchResult(
                    kind: .video,
                    itemID: videoID,
                    title: item.snippet.title,
                    subtitle: item.snippet.channelTitle ?? "Video",
                    description: item.snippet.description,
                    thumbnailURL: item.snippet.thumbnails.bestURL ?? "",
                    publishedAt: publishedAt,
                    itemCount: nil,
                    channelId: item.snippet.channelId,
                    channelTitle: item.snippet.channelTitle
                )

            default:
                return nil
            }
        }
    }

    // MARK: - Browse Data
    func fetchChannelBrowseData(channelId: String) async throws -> ChannelBrowserState {
        let channel = try await fetchSingleChannel(channelId: channelId)
        async let playlistsTask = fetchChannelPlaylists(channelId: channelId)
        async let videosTask: [YouTubeVideo] = {
            guard let uploadsPlaylistId = channel.uploadsPlaylistId else { return [] }
            return try await fetchPlaylistVideos(playlistId: uploadsPlaylistId)
        }()

        return try await ChannelBrowserState(
            channel: channel,
            videos: videosTask,
            playlists: playlistsTask
        )
    }

    func fetchPlaylistBrowseData(playlistId: String) async throws -> PlaylistBrowserState {
        async let playlistTask = fetchSinglePlaylist(playlistId: playlistId)
        async let videosTask = fetchPlaylistVideos(playlistId: playlistId)

        return try await PlaylistBrowserState(
            playlist: playlistTask,
            videos: videosTask
        )
    }

    func fetchVideo(videoId: String) async throws -> YouTubeVideo {
        let response: YouTubeVideoResponse = try await request(
            path: "videos",
            queryItems: [
                URLQueryItem(name: "part", value: "snippet"),
                URLQueryItem(name: "id", value: videoId)
            ]
        )

        guard let item = response.items.first else {
            throw NSError(
                domain: "YouTubeService",
                code: 404,
                userInfo: [NSLocalizedDescriptionKey: "That video could not be found."]
            )
        }

        return makeVideo(from: item)
    }

    // MARK: - Channels
    func fetchChannelDetails(channelIds: [String]) async throws -> [YouTubeChannel] {
        let uniqueIDs = Array(Set(channelIds)).sorted()
        guard !uniqueIDs.isEmpty else { return [] }

        let response: YouTubeChannelResponse = try await request(
            path: "channels",
            queryItems: [
                URLQueryItem(name: "part", value: "snippet,statistics,contentDetails"),
                URLQueryItem(name: "id", value: uniqueIDs.joined(separator: ","))
            ]
        )

        return response.items.map(makeChannel(from:))
    }

    func fetchChannelVideos(channelId: String) async throws -> [YouTubeVideo] {
        let channel = try await fetchSingleChannel(channelId: channelId)
        guard let uploadsPlaylistId = channel.uploadsPlaylistId else {
            return []
        }
        return try await fetchPlaylistVideos(playlistId: uploadsPlaylistId)
    }

    func fetchChannelPlaylists(channelId: String) async throws -> [YouTubePlaylist] {
        var nextPageToken: String?
        var collected: [YouTubePlaylist] = []

        repeat {
            var queryItems = [
                URLQueryItem(name: "part", value: "snippet,contentDetails"),
                URLQueryItem(name: "channelId", value: channelId),
                URLQueryItem(name: "maxResults", value: "50")
            ]

            if let nextPageToken {
                queryItems.append(URLQueryItem(name: "pageToken", value: nextPageToken))
            }

            let response: YouTubePlaylistsResponse = try await request(path: "playlists", queryItems: queryItems)
            collected.append(contentsOf: response.items.map(makePlaylist(from:)))
            nextPageToken = response.nextPageToken
        } while nextPageToken != nil

        return collected
    }

    // MARK: - Playlists
    func fetchPlaylistDetails(playlistIds: [String]) async throws -> [YouTubePlaylist] {
        let uniqueIDs = Array(Set(playlistIds)).sorted()
        guard !uniqueIDs.isEmpty else { return [] }

        let response: YouTubePlaylistsResponse = try await request(
            path: "playlists",
            queryItems: [
                URLQueryItem(name: "part", value: "snippet,contentDetails"),
                URLQueryItem(name: "id", value: uniqueIDs.joined(separator: ","))
            ]
        )

        return response.items.map(makePlaylist(from:))
    }

    func fetchPlaylistVideos(playlistId: String) async throws -> [YouTubeVideo] {
        var nextPageToken: String?
        var collected: [YouTubeVideo] = []

        repeat {
            var queryItems = [
                URLQueryItem(name: "part", value: "snippet"),
                URLQueryItem(name: "playlistId", value: playlistId),
                URLQueryItem(name: "maxResults", value: "50")
            ]

            if let nextPageToken {
                queryItems.append(URLQueryItem(name: "pageToken", value: nextPageToken))
            }

            let response: YouTubePlaylistItemsResponse = try await request(path: "playlistItems", queryItems: queryItems)
            let videos = response.items.compactMap { makeVideo(from: $0, sourcePlaylistId: playlistId) }
            collected.append(contentsOf: videos)
            nextPageToken = response.nextPageToken
        } while nextPageToken != nil

        return collected
    }

    // MARK: - Private
    private func fetchSingleChannel(channelId: String) async throws -> YouTubeChannel {
        guard let channel = try await fetchChannelDetails(channelIds: [channelId]).first else {
            throw NSError(
                domain: "YouTubeService",
                code: 404,
                userInfo: [NSLocalizedDescriptionKey: "That channel could not be found."]
            )
        }

        return channel
    }

    private func fetchSinglePlaylist(playlistId: String) async throws -> YouTubePlaylist {
        guard let playlist = try await fetchPlaylistDetails(playlistIds: [playlistId]).first else {
            throw NSError(
                domain: "YouTubeService",
                code: 404,
                userInfo: [NSLocalizedDescriptionKey: "That playlist could not be found."]
            )
        }

        return playlist
    }

    private func request<Response: Decodable>(
        path: String,
        queryItems: [URLQueryItem]
    ) async throws -> Response {
        var components = URLComponents(string: "\(baseURL)/\(path)")
        components?.queryItems = queryItems + [URLQueryItem(name: "key", value: apiKey)]

        guard let url = components?.url else {
            throw URLError(.badURL)
        }

        if let cachedData = await APIResponseCache.shared.cachedData(for: url.absoluteString) {
            return try decoder.decode(Response.self, from: cachedData)
        }

        let (data, response) = try await URLSession.shared.data(from: url)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw URLError(.badServerResponse)
        }

        guard httpResponse.statusCode == 200 else {
            let apiMessage = String(data: data, encoding: .utf8) ?? "Unknown response."
            throw NSError(
                domain: "YouTubeService",
                code: httpResponse.statusCode,
                userInfo: [NSLocalizedDescriptionKey: apiMessage]
            )
        }

        await APIResponseCache.shared.store(data, for: url.absoluteString, ttl: cacheTTL(for: path))
        return try decoder.decode(Response.self, from: data)
    }

    private func makeChannel(from detail: YouTubeChannelDetail) -> YouTubeChannel {
        YouTubeChannel(
            id: detail.id,
            name: detail.snippet.title,
            description: detail.snippet.description,
            thumbnailURL: detail.snippet.thumbnails.bestURL ?? "",
            videoCount: Int(detail.statistics?.videoCount ?? "0") ?? 0,
            subscriberCount: Int(detail.statistics?.subscriberCount ?? "0") ?? 0,
            uploadsPlaylistId: detail.contentDetails?.relatedPlaylists.uploads
        )
    }

    private func makePlaylist(from detail: YouTubePlaylistDetail) -> YouTubePlaylist {
        YouTubePlaylist(
            id: detail.id,
            title: detail.snippet.title,
            description: detail.snippet.description,
            thumbnailURL: detail.snippet.thumbnails.bestURL ?? "",
            itemCount: detail.contentDetails?.itemCount ?? 0,
            channelId: detail.snippet.channelId ?? "",
            channelTitle: detail.snippet.channelTitle ?? "Unknown Channel",
            publishedAt: Self.iso8601.date(from: detail.snippet.publishedAt ?? "")
        )
    }

    private func makeVideo(from detail: YouTubeVideoDetail) -> YouTubeVideo {
        YouTubeVideo(
            id: detail.id,
            title: detail.snippet.title,
            description: detail.snippet.description,
            thumbnailURL: detail.snippet.thumbnails.bestURL ?? "",
            publishedAt: Self.iso8601.date(from: detail.snippet.publishedAt) ?? Date.distantPast,
            channelId: detail.snippet.channelId,
            channelTitle: detail.snippet.channelTitle,
            sourcePlaylistId: nil
        )
    }

    private func makeVideo(from item: PlaylistItem, sourcePlaylistId: String?) -> YouTubeVideo? {
        guard let videoId = item.snippet.resourceId.videoId else { return nil }

        return YouTubeVideo(
            id: videoId,
            title: item.snippet.title,
            description: item.snippet.description ?? "",
            thumbnailURL: item.snippet.thumbnails.bestURL ?? "",
            publishedAt: Self.iso8601.date(from: item.snippet.publishedAt) ?? Date.distantPast,
            channelId: item.snippet.videoOwnerChannelId ?? "",
            channelTitle: item.snippet.videoOwnerChannelTitle ?? "Unknown Channel",
            sourcePlaylistId: sourcePlaylistId
        )
    }

    private func resolveDirectSelection(query: String) async throws -> LibrarySearchResult? {
        let trimmedQuery = query.trimmingCharacters(in: .whitespacesAndNewlines)

        if let videoID = extractYouTubeVideoID(from: trimmedQuery) {
            let video = try await fetchVideo(videoId: videoID)
            return makeSearchResult(from: video)
        }

        if let playlistID = extractYouTubePlaylistID(from: trimmedQuery) {
            let playlist = try await fetchSinglePlaylist(playlistId: playlistID)
            return makeSearchResult(from: playlist)
        }

        if let channelID = extractYouTubeChannelID(from: trimmedQuery) {
            let channel = try await fetchSingleChannel(channelId: channelID)
            return makeSearchResult(from: channel)
        }

        return nil
    }

    private func makeSearchResult(from channel: YouTubeChannel) -> LibrarySearchResult {
        LibrarySearchResult(
            kind: .channel,
            itemID: channel.id,
            title: channel.name,
            subtitle: "\(channel.subscriberCount.formatted()) subscribers",
            description: channel.description,
            thumbnailURL: channel.thumbnailURL,
            publishedAt: nil,
            itemCount: channel.videoCount,
            channelId: channel.id,
            channelTitle: channel.name
        )
    }

    private func makeSearchResult(from playlist: YouTubePlaylist) -> LibrarySearchResult {
        LibrarySearchResult(
            kind: .playlist,
            itemID: playlist.id,
            title: playlist.title,
            subtitle: "\(playlist.itemCount.formatted()) videos • \(playlist.channelTitle)",
            description: playlist.description,
            thumbnailURL: playlist.thumbnailURL,
            publishedAt: playlist.publishedAt,
            itemCount: playlist.itemCount,
            channelId: playlist.channelId,
            channelTitle: playlist.channelTitle
        )
    }

    private func makeSearchResult(from video: YouTubeVideo) -> LibrarySearchResult {
        LibrarySearchResult(
            kind: .video,
            itemID: video.id,
            title: video.title,
            subtitle: video.channelTitle,
            description: video.description,
            thumbnailURL: video.thumbnailURL,
            publishedAt: video.publishedAt,
            itemCount: nil,
            channelId: video.channelId,
            channelTitle: video.channelTitle
        )
    }

    private func extractYouTubeVideoID(from query: String) -> String? {
        if isLikelyVideoID(query) {
            return query
        }

        guard let components = URLComponents(string: query) else { return nil }

        if let host = components.host?.lowercased() {
            if host.contains("youtu.be") {
                let path = components.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
                return isLikelyVideoID(path) ? path : nil
            }

            if host.contains("youtube.com") || host.contains("youtube-nocookie.com") {
                if let value = components.queryItems?.first(where: { $0.name == "v" })?.value,
                   isLikelyVideoID(value) {
                    return value
                }

                let pathComponents = components.path.split(separator: "/").map(String.init)
                if pathComponents.count >= 2 && pathComponents[0] == "shorts" {
                    let candidate = pathComponents[1]
                    return isLikelyVideoID(candidate) ? candidate : nil
                }
            }
        }

        return nil
    }

    private func extractYouTubePlaylistID(from query: String) -> String? {
        guard let components = URLComponents(string: query) else { return nil }
        return components.queryItems?.first(where: { $0.name == "list" })?.value
    }

    private func extractYouTubeChannelID(from query: String) -> String? {
        if query.hasPrefix("UC"), query.count == 24 {
            return query
        }

        guard let components = URLComponents(string: query),
              let host = components.host?.lowercased(),
              host.contains("youtube.com") else {
            return nil
        }

        let pathComponents = components.path.split(separator: "/").map(String.init)
        guard pathComponents.count >= 2, pathComponents[0] == "channel" else { return nil }
        let channelID = pathComponents[1]
        return channelID.hasPrefix("UC") ? channelID : nil
    }

    private func isLikelyVideoID(_ candidate: String) -> Bool {
        let pattern = #"^[A-Za-z0-9_-]{11}$"#
        return candidate.range(of: pattern, options: .regularExpression) != nil
    }

    private func cacheTTL(for path: String) -> TimeInterval {
        switch path {
        case "search":
            return 60 * 10
        case "playlistItems":
            return 60 * 30
        case "channels", "playlists", "videos":
            return 60 * 60 * 6
        default:
            return 60 * 30
        }
    }

    private static let iso8601 = ISO8601DateFormatter()
}
