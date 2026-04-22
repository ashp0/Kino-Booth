//
//  ProviderData.swift
//  Kino Booth
//
//  Created by Ashwin Paudel on 2026-04-22.
//

import Foundation

// MARK: - Search Response
struct YouTubeSearchResponse: Codable {
    let items: [YouTubeSearchItem]
}

struct YouTubeSearchItem: Codable {
    let id: SearchItemId
    let snippet: SearchSnippet
}

struct SearchItemId: Codable {
    let kind: String
    let channelId: String?
    let videoId: String?
    let playlistId: String?
}

struct SearchSnippet: Codable {
    let title: String
    let description: String
    let channelId: String?
    let channelTitle: String?
    let publishedAt: String?
    let thumbnails: SearchThumbnails
}

struct SearchThumbnails: Codable {
    let `default`: ThumbnailURL?
    let medium: ThumbnailURL?
    let high: ThumbnailURL?

    var bestURL: String? {
        high?.url ?? medium?.url ?? `default`?.url
    }
}

struct ThumbnailURL: Codable {
    let url: String
}

// MARK: - Channel Response
struct YouTubeChannelResponse: Codable {
    let items: [YouTubeChannelDetail]
}

struct YouTubeChannelDetail: Codable {
    let id: String
    let snippet: ChannelSnippet
    let statistics: ChannelStatistics?
    let contentDetails: ChannelContentDetails?
}

struct ChannelSnippet: Codable {
    let title: String
    let description: String
    let thumbnails: SearchThumbnails
}

struct ChannelStatistics: Codable {
    let videoCount: String?
    let subscriberCount: String?
    let viewCount: String?
}

struct ChannelContentDetails: Codable {
    let relatedPlaylists: RelatedPlaylists
}

struct RelatedPlaylists: Codable {
    let uploads: String?
}

// MARK: - Playlist Response
struct YouTubePlaylistsResponse: Codable {
    let items: [YouTubePlaylistDetail]
    let nextPageToken: String?
}

struct YouTubePlaylistDetail: Codable {
    let id: String
    let snippet: PlaylistSnippet
    let contentDetails: PlaylistContentDetails?
}

struct PlaylistSnippet: Codable {
    let title: String
    let description: String
    let thumbnails: SearchThumbnails
    let channelId: String?
    let channelTitle: String?
    let publishedAt: String?
}

struct PlaylistContentDetails: Codable {
    let itemCount: Int?
}

// MARK: - Playlist Items Response
struct YouTubePlaylistItemsResponse: Codable {
    let items: [PlaylistItem]
    let nextPageToken: String?
}

struct PlaylistItem: Codable {
    let snippet: PlaylistItemSnippet
}

struct PlaylistItemSnippet: Codable {
    let title: String
    let description: String?
    let thumbnails: SearchThumbnails
    let resourceId: ResourceId
    let publishedAt: String
    let videoOwnerChannelId: String?
    let videoOwnerChannelTitle: String?
}

struct ResourceId: Codable {
    let videoId: String?
}

// MARK: - Video Response
struct YouTubeVideoResponse: Codable {
    let items: [YouTubeVideoDetail]
}

struct YouTubeVideoDetail: Codable {
    let id: String
    let snippet: VideoSnippet
}

struct VideoSnippet: Codable {
    let title: String
    let description: String
    let thumbnails: SearchThumbnails
    let channelId: String
    let channelTitle: String
    let publishedAt: String
}

// MARK: - Library Models
enum LibraryItemKind: String, Codable, Hashable, CaseIterable {
    case channel
    case playlist
    case video

    var label: String {
        switch self {
        case .channel: return "Channel"
        case .playlist: return "Playlist"
        case .video: return "Video"
        }
    }

    var iconName: String {
        switch self {
        case .channel: return "person.crop.square"
        case .playlist: return "text.badge.plus"
        case .video: return "play.rectangle"
        }
    }
}

struct YouTubeChannel: Identifiable, Hashable, Codable {
    let id: String
    let name: String
    let description: String
    let thumbnailURL: String
    let videoCount: Int
    let subscriberCount: Int
    let uploadsPlaylistId: String?
}

struct YouTubePlaylist: Identifiable, Hashable, Codable {
    let id: String
    let title: String
    let description: String
    let thumbnailURL: String
    let itemCount: Int
    let channelId: String
    let channelTitle: String
    let publishedAt: Date?
}

struct YouTubeVideo: Identifiable, Hashable, Codable {
    let id: String
    let title: String
    let description: String
    let thumbnailURL: String
    let publishedAt: Date
    let channelId: String
    let channelTitle: String
    let sourcePlaylistId: String?
}

struct LibrarySearchResult: Identifiable, Hashable {
    let kind: LibraryItemKind
    let itemID: String
    let title: String
    let subtitle: String
    let description: String
    let thumbnailURL: String
    let publishedAt: Date?
    let itemCount: Int?
    let channelId: String?
    let channelTitle: String?

    var id: String { "\(kind.rawValue):\(itemID)" }

    var selection: LibrarySelection {
        LibrarySelection(kind: kind, itemID: itemID)
    }
}

struct LibraryFavourite: Identifiable, Hashable, Codable {
    let kind: LibraryItemKind
    let itemID: String
    let title: String
    let subtitle: String
    let thumbnailURL: String

    var id: String { "\(kind.rawValue):\(itemID)" }

    var selection: LibrarySelection {
        LibrarySelection(kind: kind, itemID: itemID)
    }
}

struct LibrarySelection: Identifiable, Hashable, Codable {
    let kind: LibraryItemKind
    let itemID: String

    var id: String { "\(kind.rawValue):\(itemID)" }
}

struct ChannelBrowserState {
    let channel: YouTubeChannel
    let videos: [YouTubeVideo]
    let playlists: [YouTubePlaylist]
}

struct PlaylistBrowserState {
    let playlist: YouTubePlaylist
    let videos: [YouTubeVideo]
}

enum DetailContent {
    case channel(ChannelBrowserState)
    case playlist(PlaylistBrowserState)
    case video(YouTubeVideo)
}

// MARK: - Playback Quality
enum PlaybackQuality: Sendable {
    case audioOnly
    case fast
    case high

    nonisolated var ytdlFormat: String {
        switch self {
        case .audioOnly:
            return "bestaudio[ext=m4a]/bestaudio"
        case .fast:
            return "best[height<=480][ext=mp4]/best[height<=480]/best[ext=mp4]/best"
        case .high:
            return "best[ext=mp4]/best"
        }
    }

    nonisolated var buttonTitle: String {
        switch self {
        case .audioOnly: return "Audio Only"
        case .fast: return "Play Fast"
        case .high: return "Play Best Quality"
        }
    }

    nonisolated var systemImage: String {
        switch self {
        case .audioOnly: return "waveform"
        case .fast: return "bolt.fill"
        case .high: return "sparkles.tv"
        }
    }
}
