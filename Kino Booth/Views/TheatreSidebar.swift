//
//  TheatreSidebar.swift
//  Kino Booth
//
//  Created by Ashwin Paudel on 2026-04-22.
//

import SwiftUI

struct TheatreSidebar: View {
    @ObservedObject var viewModel: TheatreSidebarViewModel

    var body: some View {
        VStack(spacing: 0) {
            header

            Divider()

            if viewModel.isLoadingSearch && !viewModel.searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                loadingView
            } else if let error = viewModel.searchErrorMessage {
                sidebarMessage(
                    icon: "exclamationmark.triangle",
                    title: "Search unavailable",
                    message: error
                )
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 18) {
                        if !viewModel.favouritePlaylists.isEmpty || !viewModel.favouriteChannels.isEmpty {
                            librarySection
                        }

                        if !viewModel.searchText.isEmpty {
                            resultsSection(title: "Playlists", results: viewModel.playlistResults)
                            resultsSection(title: "Channels", results: viewModel.channelResults)
                            resultsSection(title: "Videos", results: viewModel.videoResults)

                            if viewModel.visibleSearchResults.isEmpty {
                                compactMessage(
                                    title: "No matches yet",
                                    message: "Try a broader title, channel name, or paste a YouTube link."
                                )
                            }
                        } else if viewModel.favouriteItems.isEmpty {
                            compactMessage(
                                title: "Home",
                                message: "Search when you know what you want. Nothing is promoted here."
                            )
                        }
                    }
                    .padding(18)
                }
            }
        }
        .frame(minWidth: 320, idealWidth: 348)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Kino Booth")
                    .font(.system(size: 24, weight: .semibold, design: .rounded))

                Spacer()

                Button {
                    viewModel.goHome()
                } label: {
                    Label("Home", systemImage: "house")
                        .labelStyle(.iconOnly)
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .help("Home")
            }

            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)

                TextField("Search YouTube or paste a link", text: $viewModel.searchText)
                    .textFieldStyle(.plain)
                    .font(.system(size: 14))
                    .onChange(of: viewModel.searchText) { _, newValue in
                        viewModel.onSearchTextChanged(newValue)
                    }

                if !viewModel.searchText.isEmpty {
                    Button {
                        viewModel.goHome()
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
        .padding(18)
    }

    private var librarySection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle("Library")

            ForEach(viewModel.favouritePlaylists) { favourite in
                FavouriteRow(
                    favourite: favourite,
                    isSelected: viewModel.selectedItem == favourite.selection
                )
                .onTapGesture {
                    viewModel.selectFavourite(favourite)
                }
                .contextMenu {
                    Button("Open Playlist") {
                        viewModel.selectFavourite(favourite)
                    }
                    Button("Remove Favourite", role: .destructive) {
                        viewModel.toggleFavourite(for: favourite.selection)
                    }
                }
            }

            ForEach(viewModel.favouriteChannels) { favourite in
                FavouriteRow(
                    favourite: favourite,
                    isSelected: viewModel.selectedItem == favourite.selection
                )
                .onTapGesture {
                    viewModel.selectFavourite(favourite)
                }
                .contextMenu {
                    Button("Open Channel") {
                        viewModel.selectFavourite(favourite)
                    }
                    Button("Remove Favourite", role: .destructive) {
                        viewModel.toggleFavourite(for: favourite.selection)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func resultsSection(title: String, results: [LibrarySearchResult]) -> some View {
        if !results.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                sectionTitle(title)

                ForEach(results) { result in
                    SearchResultRow(
                        result: result,
                        isSelected: viewModel.selectedItem == result.selection
                    )
                    .onTapGesture {
                        viewModel.selectSearchResult(result)
                    }
                    .contextMenu {
                        Button("Open \(result.kind.label)") {
                            viewModel.selectSearchResult(result)
                        }

                        if result.kind != .video {
                            Button(viewModel.isFavourite(result.selection) ? "Remove Favourite" : "Add Favourite") {
                                viewModel.toggleFavourite(for: result.selection)
                            }
                        }
                    }
                }
            }
        }
    }

    private func sectionTitle(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 12, weight: .semibold, design: .rounded))
            .foregroundStyle(.secondary)
            .textCase(.uppercase)
            .tracking(0.9)
    }

    private var loadingView: some View {
        VStack(spacing: 10) {
            Spacer()
            ProgressView()
            Text("Searching…")
                .font(.system(size: 13))
                .foregroundStyle(.secondary)
            Spacer()
        }
    }

    private func sidebarMessage(icon: String, title: String, message: String) -> some View {
        VStack(spacing: 10) {
            Spacer()
            Image(systemName: icon)
                .font(.system(size: 24))
                .foregroundStyle(.tertiary)
            Text(title)
                .font(.headline)
            Text(message)
                .font(.system(size: 13))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 260)
            Spacer()
        }
        .padding(24)
    }

    private func compactMessage(title: String, message: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.system(size: 15, weight: .semibold))
            Text(message)
                .font(.system(size: 13))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(nsColor: .controlBackgroundColor).opacity(0.72))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }
}

private struct SearchResultRow: View {
    let result: LibrarySearchResult
    let isSelected: Bool

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            CachedAsyncImage(urlString: result.thumbnailURL) { image in
                image.resizable().aspectRatio(contentMode: .fill)
            } placeholder: {
                RoundedRectangle(cornerRadius: 10)
                    .fill(.gray.opacity(0.14))
            }
            .frame(width: 60, height: 60)
            .clipShape(RoundedRectangle(cornerRadius: 10))

            VStack(alignment: .leading, spacing: 4) {
                Text(result.title)
                    .font(.system(size: 14, weight: .medium))
                    .lineLimit(2)

                Text(result.subtitle)
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)

                HStack(spacing: 6) {
                    Text(result.kind.label)
                    if let publishedAt = result.publishedAt {
                        Text("•")
                        Text(publishedAt.formatted(date: .abbreviated, time: .omitted))
                    }
                }
                .font(.system(size: 11))
                .foregroundStyle(.tertiary)
            }

            Spacer(minLength: 0)
        }
        .padding(12)
        .background(isSelected ? Color.accentColor.opacity(0.10) : Color(nsColor: .controlBackgroundColor).opacity(0.50))
        .overlay {
            RoundedRectangle(cornerRadius: 16)
                .strokeBorder(isSelected ? Color.accentColor.opacity(0.22) : Color.black.opacity(0.05), lineWidth: 1)
        }
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }
}

private struct FavouriteRow: View {
    let favourite: LibraryFavourite
    let isSelected: Bool

    var body: some View {
        HStack(spacing: 12) {
            CachedAsyncImage(urlString: favourite.thumbnailURL) { image in
                image.resizable().aspectRatio(contentMode: .fill)
            } placeholder: {
                RoundedRectangle(cornerRadius: 10)
                    .fill(.gray.opacity(0.14))
            }
            .frame(width: 52, height: 52)
            .clipShape(RoundedRectangle(cornerRadius: 10))

            VStack(alignment: .leading, spacing: 4) {
                Text(favourite.title)
                    .font(.system(size: 14, weight: .medium))
                    .lineLimit(2)
                Text(favourite.subtitle)
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }

            Spacer(minLength: 0)
        }
        .padding(12)
        .background(isSelected ? Color.accentColor.opacity(0.10) : Color(nsColor: .controlBackgroundColor).opacity(0.50))
        .overlay {
            RoundedRectangle(cornerRadius: 16)
                .strokeBorder(isSelected ? Color.accentColor.opacity(0.22) : Color.black.opacity(0.05), lineWidth: 1)
        }
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }
}
