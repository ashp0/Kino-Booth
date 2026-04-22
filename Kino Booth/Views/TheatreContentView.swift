//
//  TheatreContentView.swift
//  Kino Booth
//
//  Created by Ashwin Paudel on 2026-04-22.
//

import SwiftUI

struct TheatreContentView: View {
    @ObservedObject var viewModel: TheatreSidebarViewModel

    var body: some View {
        if viewModel.isLoadingDetail {
            ProgressStateView(
                title: "Loading",
                message: "Fetching the videos and playlists for this selection."
            )
        } else if let error = viewModel.detailErrorMessage {
            EmptyStateView(
                icon: "exclamationmark.triangle",
                title: "Couldn’t load that item",
                message: error
            )
        } else if let detailContent = viewModel.detailContent {
            switch detailContent {
            case let .channel(state):
                ChannelDetailView(viewModel: viewModel, state: state)
            case let .playlist(state):
                PlaylistDetailView(viewModel: viewModel, state: state)
            case let .video(video):
                VideoDetailView(viewModel: viewModel, video: video)
            }
        } else {
            EmptyStateView(
                icon: "house",
                title: "Home",
                message: "Nothing is recommended here. Search for a channel, playlist, video, or paste a direct YouTube link when you already know what you want."
            )
        }
    }
}

private struct ChannelDetailView: View {
    @ObservedObject var viewModel: TheatreSidebarViewModel
    let state: ChannelBrowserState

    private var selection: LibrarySelection {
        LibrarySelection(kind: .channel, itemID: state.channel.id)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                HeroPanel(
                    title: state.channel.name,
                    subtitle: "\(state.channel.subscriberCount.formatted()) subscribers • \(state.channel.videoCount.formatted()) videos",
                    description: state.channel.description,
                    imageURL: state.channel.thumbnailURL,
                    imageShape: AnyShape(Circle()),
                    actions: {
                        HeroActionButton(
                            title: viewModel.isFavourite(selection) ? "Favourited" : "Favourite",
                            systemImage: viewModel.isFavourite(selection) ? "star.fill" : "star"
                        ) {
                            viewModel.toggleFavourite(for: selection)
                        }
                    }
                )

                DetailFilterField(
                    text: $viewModel.detailFilterText,
                    prompt: "Filter this channel"
                )

                if !viewModel.filteredChannelPlaylists.isEmpty {
                    SectionBlock(title: "Playlists", subtitle: "\(viewModel.filteredChannelPlaylists.count.formatted())") {
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 280), spacing: 14)], spacing: 14) {
                            ForEach(viewModel.filteredChannelPlaylists) { playlist in
                                PlaylistCardView(
                                    playlist: playlist,
                                    isFavourite: viewModel.isFavourite(.init(kind: .playlist, itemID: playlist.id)),
                                    onToggleFavourite: {
                                        viewModel.toggleFavourite(for: .init(kind: .playlist, itemID: playlist.id))
                                    },
                                    onOpen: {
                                        viewModel.openPlaylist(id: playlist.id)
                                    }
                                )
                            }
                        }
                    }
                }

                SectionBlock(title: "Uploads", subtitle: "\(viewModel.filteredChannelVideos.count.formatted())") {
                    if viewModel.filteredChannelVideos.isEmpty {
                        DetailEmptyBlock(
                            title: "No videos match this filter",
                            message: "Clear the filter or try fewer words."
                        )
                    } else {
                        LazyVStack(spacing: 12) {
                            ForEach(viewModel.filteredChannelVideos) { video in
                                VideoRowView(video: video)
                            }
                        }
                    }
                }
            }
            .padding(24)
        }
    }
}

private struct PlaylistDetailView: View {
    @ObservedObject var viewModel: TheatreSidebarViewModel
    let state: PlaylistBrowserState

    private var selection: LibrarySelection {
        LibrarySelection(kind: .playlist, itemID: state.playlist.id)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                HeroPanel(
                    title: state.playlist.title,
                    subtitle: "\(state.playlist.itemCount.formatted()) videos • \(state.playlist.channelTitle)",
                    description: state.playlist.description,
                    imageURL: state.playlist.thumbnailURL,
                    imageShape: AnyShape(RoundedRectangle(cornerRadius: 20)),
                    actions: {
                        HeroActionButton(
                            title: viewModel.isFavourite(selection) ? "Favourited" : "Favourite",
                            systemImage: viewModel.isFavourite(selection) ? "star.fill" : "star"
                        ) {
                            viewModel.toggleFavourite(for: selection)
                        }

                        if !state.playlist.channelId.isEmpty {
                            HeroActionButton(title: "Open Channel", systemImage: "person.crop.square") {
                                viewModel.openChannel(id: state.playlist.channelId)
                            }
                        }
                    }
                )

                DetailFilterField(
                    text: $viewModel.detailFilterText,
                    prompt: "Filter this playlist"
                )

                SectionBlock(title: "Videos", subtitle: "\(viewModel.filteredPlaylistVideos.count.formatted())") {
                    if viewModel.filteredPlaylistVideos.isEmpty {
                        DetailEmptyBlock(
                            title: "No videos match this filter",
                            message: "Clear the filter or try fewer words."
                        )
                    } else {
                        LazyVStack(spacing: 12) {
                            ForEach(viewModel.filteredPlaylistVideos) { video in
                                VideoRowView(video: video)
                            }
                        }
                    }
                }
            }
            .padding(24)
        }
    }
}

private struct VideoDetailView: View {
    @ObservedObject var viewModel: TheatreSidebarViewModel
    let video: YouTubeVideo

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 18) {
                    HStack(alignment: .top, spacing: 18) {
                        CachedAsyncImage(urlString: video.thumbnailURL) { image in
                            image.resizable().aspectRatio(contentMode: .fill)
                        } placeholder: {
                            RoundedRectangle(cornerRadius: 18)
                                .fill(.gray.opacity(0.16))
                        }
                        .frame(width: 360, height: 204)
                        .clipShape(RoundedRectangle(cornerRadius: 18))

                        VStack(alignment: .leading, spacing: 10) {
                            Text(video.title)
                                .font(.system(size: 30, weight: .semibold, design: .rounded))
                                .fixedSize(horizontal: false, vertical: true)

                            Text("\(video.channelTitle) • \(video.publishedAt.formatted(date: .abbreviated, time: .omitted))")
                                .font(.system(size: 14, weight: .medium))
                                .foregroundStyle(.secondary)

                            FlowLayout(spacing: 10) {
                                PlaybackButton(quality: .audioOnly, video: video)
                                PlaybackButton(quality: .fast, video: video)
                                PlaybackButton(quality: .high, video: video)
                            }

                            FlowLayout(spacing: 10) {
                                HeroActionButton(title: "Open Channel", systemImage: "person.crop.square") {
                                    viewModel.openChannel(id: video.channelId)
                                }

                                if let sourcePlaylistId = video.sourcePlaylistId {
                                    HeroActionButton(title: "Back to Playlist", systemImage: "rectangle.stack") {
                                        viewModel.openPlaylist(id: sourcePlaylistId)
                                    }
                                }
                            }
                        }

                        Spacer(minLength: 0)
                    }

                    if !video.description.isEmpty {
                        Text(video.description)
                            .font(.system(size: 14))
                            .foregroundStyle(.secondary)
                            .textSelection(.enabled)
                    }
                }
                .panelStyle()
            }
            .padding(24)
        }
    }
}

private struct HeroPanel<Actions: View>: View {
    let title: String
    let subtitle: String
    let description: String
    let imageURL: String
    let imageShape: AnyShape
    @ViewBuilder let actions: Actions

    var body: some View {
        HStack(alignment: .top, spacing: 18) {
            CachedAsyncImage(urlString: imageURL) { image in
                image.resizable().aspectRatio(contentMode: .fill)
            } placeholder: {
                RoundedRectangle(cornerRadius: 18)
                    .fill(.gray.opacity(0.16))
            }
            .frame(width: imageShape.isCircle ? 88 : 240, height: imageShape.isCircle ? 88 : 136)
            .clipShape(imageShape)

            VStack(alignment: .leading, spacing: 10) {
                Text(title)
                    .font(.system(size: 32, weight: .semibold, design: .rounded))

                Text(subtitle)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(.secondary)

                if !description.isEmpty {
                    Text(description)
                        .font(.system(size: 14))
                        .foregroundStyle(.secondary)
                        .lineLimit(3)
                }

                FlowLayout(spacing: 10) {
                    actions
                }
            }

            Spacer(minLength: 0)
        }
        .panelStyle()
    }
}

private struct PlaylistCardView: View {
    let playlist: YouTubePlaylist
    let isFavourite: Bool
    let onToggleFavourite: () -> Void
    let onOpen: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            CachedAsyncImage(urlString: playlist.thumbnailURL) { image in
                image.resizable().aspectRatio(contentMode: .fill)
            } placeholder: {
                RoundedRectangle(cornerRadius: 16)
                    .fill(.gray.opacity(0.16))
            }
            .frame(height: 156)
            .clipShape(RoundedRectangle(cornerRadius: 16))

            Text(playlist.title)
                .font(.system(size: 15, weight: .medium))
                .lineLimit(2)

            Text("\(playlist.itemCount.formatted()) videos • \(playlist.channelTitle)")
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .lineLimit(2)

            HStack(spacing: 10) {
                HeroActionButton(
                    title: isFavourite ? "Favourited" : "Favourite",
                    systemImage: isFavourite ? "star.fill" : "star"
                ) {
                    onToggleFavourite()
                }

                HeroActionButton(title: "Open", systemImage: "play.fill") {
                    onOpen()
                }
            }
        }
        .panelStyle()
    }
}

private struct SectionBlock<Content: View>: View {
    let title: String
    let subtitle: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text(title)
                    .font(.system(size: 22, weight: .semibold, design: .rounded))
                Spacer()
                Text(subtitle)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.secondary)
            }

            content
        }
    }
}

private struct DetailFilterField: View {
    @Binding var text: String
    let prompt: String

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "line.3.horizontal.decrease.circle")
                .foregroundStyle(.secondary)

            TextField(prompt, text: $text)
                .textFieldStyle(.plain)
                .font(.system(size: 14))

            if !text.isEmpty {
                Button {
                    text = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 11)
        .background(Color(nsColor: .controlBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .overlay {
            RoundedRectangle(cornerRadius: 14)
                .strokeBorder(Color.black.opacity(0.06), lineWidth: 1)
        }
    }
}

private struct DetailEmptyBlock: View {
    let title: String
    let message: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(size: 15, weight: .medium))
            Text(message)
                .font(.system(size: 13))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .panelStyle()
    }
}

private struct EmptyStateView: View {
    let icon: String
    let title: String
    let message: String

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 42))
                .foregroundStyle(.tertiary)
            Text(title)
                .font(.system(size: 28, weight: .semibold, design: .rounded))
            Text(message)
                .font(.system(size: 15))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 560)
        }
        .padding(36)
    }
}

private struct ProgressStateView: View {
    let title: String
    let message: String

    var body: some View {
        VStack(spacing: 12) {
            ProgressView()
            Text(title)
                .font(.system(size: 24, weight: .semibold, design: .rounded))
            Text(message)
                .font(.system(size: 14))
                .foregroundStyle(.secondary)
        }
        .padding(36)
    }
}

private struct HeroActionButton: View {
    let title: String
    let systemImage: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label(title, systemImage: systemImage)
                .font(.system(size: 13, weight: .medium))
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
        }
        .buttonStyle(.plain)
        .background(Color(nsColor: .controlBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay {
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(Color.black.opacity(0.06), lineWidth: 1)
        }
    }
}

private struct PlaybackButton: View {
    let quality: PlaybackQuality
    let video: YouTubeVideo

    var body: some View {
        HeroActionButton(title: title, systemImage: quality.systemImage) {
            MediaPlaybackLauncher.open(video: video, quality: quality)
        }
    }

    private var title: String {
        switch quality {
        case .audioOnly:
            return "Audio Only"
        case .fast:
            return "Fast Video"
        case .high:
            return "Best Video"
        }
    }
}

struct VideoRowView: View {
    let video: YouTubeVideo

    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            CachedAsyncImage(urlString: video.thumbnailURL) { image in
                image.resizable().aspectRatio(contentMode: .fill)
            } placeholder: {
                RoundedRectangle(cornerRadius: 16)
                    .fill(.gray.opacity(0.16))
            }
            .frame(width: 228, height: 128)
            .clipShape(RoundedRectangle(cornerRadius: 16))

            VStack(alignment: .leading, spacing: 8) {
                Text(video.title)
                    .font(.system(size: 19, weight: .medium))
                    .lineLimit(2)

                Text("\(video.channelTitle) • \(video.publishedAt.formatted(date: .abbreviated, time: .omitted))")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.secondary)

                if !video.description.isEmpty {
                    Text(video.description)
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                        .lineLimit(3)
                }

                FlowLayout(spacing: 10) {
                    PlaybackButton(quality: .audioOnly, video: video)
                    PlaybackButton(quality: .fast, video: video)
                    PlaybackButton(quality: .high, video: video)
                }
            }

            Spacer(minLength: 0)
        }
        .panelStyle()
        .contextMenu {
            Button("Audio Only") {
                MediaPlaybackLauncher.open(video: video, quality: .audioOnly)
            }
            Button("Fast Video") {
                MediaPlaybackLauncher.open(video: video, quality: .fast)
            }
            Button("Best Video") {
                MediaPlaybackLauncher.open(video: video, quality: .high)
            }
        }
    }
}

private enum MediaPlaybackLauncher {
    static func open(video: YouTubeVideo, quality: PlaybackQuality) {
        // You can use "open" or "weblink" as the host. The docs confirm both are handled identically.
        var components = URLComponents()
        components.scheme = "iina"
        components.host = "weblink"
        
        var queryItems = [
            URLQueryItem(name: "url", value: "https://www.youtube.com/watch?v=\(video.id)"),
            URLQueryItem(name: "mpv_ytdl-format", value: quality.ytdlFormat)
        ]
        
        switch quality {
        case .audioOnly:
            // Stripped to "vid"="no" by IINA's parsePendingURL.
            // This forces checkCurrentMediaIsAudio() to return .isAudio,
            // seamlessly triggering the Music Mode mini-player.
            queryItems.append(URLQueryItem(name: "mpv_vid", value: "no"))
            
        case .fast:
            // Passes directly to mpv to prioritize decoding speed over quality
            queryItems.append(URLQueryItem(name: "mpv_profile", value: "fast"))
            queryItems.append(URLQueryItem(name: "mpv_vd-lavc-fast", value: "yes"))
            
        default:
            break // Handle standard/high quality
        }
        
        components.queryItems = queryItems
        
        guard let url = components.url else {
            print("Failed to construct IINA URL")
            return
        }
        
        Task { @MainActor in
            NSWorkspace.shared.open(url)
        }
    }
}

private struct FlowLayout<Content: View>: View {
    let spacing: CGFloat
    @ViewBuilder let content: Content

    var body: some View {
        HStack(spacing: spacing) {
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .fixedSize(horizontal: false, vertical: true)
    }
}

private struct AnyShape: Shape {
    private let pathBuilder: @Sendable (CGRect) -> Path
    let isCircle: Bool

    init<S: Shape>(_ wrapped: S) {
        pathBuilder = { rect in
            wrapped.path(in: rect)
        }
        isCircle = wrapped is Circle
    }

    func path(in rect: CGRect) -> Path {
        pathBuilder(rect)
    }
}

private extension View {
    func panelStyle() -> some View {
        padding(18)
            .background(Color(nsColor: .windowBackgroundColor))
            .clipShape(RoundedRectangle(cornerRadius: 20))
            .overlay {
                RoundedRectangle(cornerRadius: 20)
                    .strokeBorder(Color.black.opacity(0.06), lineWidth: 1)
            }
    }
}
