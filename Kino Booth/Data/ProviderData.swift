//
//  ServiceProvider.swift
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
    let channelId: String
}

struct SearchSnippet: Codable {
    let title: String
    let description: String
    let thumbnails: SearchThumbnails
}

struct SearchThumbnails: Codable {
    let `default`: ThumbnailURL
    let medium: ThumbnailURL?
}

struct ThumbnailURL: Codable {
    let url: String
}

// MARK: - Channel Details Response
struct YouTubeChannelResponse: Codable {
    let items: [YouTubeChannelDetail]
}

struct YouTubeChannelDetail: Codable {
    let id: String
    let snippet: ChannelSnippet
    let statistics: ChannelStatistics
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

// MARK: - App Model (what we display)
struct YouTubeChannel: Identifiable, Hashable {
    let id: String          // channelId
    let name: String
    let description: String
    let thumbnailURL: String
    let videoCount: Int
    let subscriberCount: Int
}
