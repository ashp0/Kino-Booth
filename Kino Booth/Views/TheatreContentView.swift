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
        if let channel = viewModel.selectedChannel {
            VStack(spacing: 0) {
                // Channel header
                HStack {
                    AsyncImage(url: URL(string: channel.thumbnailURL)) { image in
                        image.resizable().aspectRatio(contentMode: .fill)
                    } placeholder: {
                        Rectangle().fill(.gray.opacity(0.3))
                    }
                    .frame(width: 48, height: 48)
                    .clipShape(Circle())
                    
                    VStack(alignment: .leading) {
                        Text(channel.name)
                            .font(.title2.bold())
                        Text("\(channel.videoCount.formatted()) videos • \(channel.subscriberCount.formatted()) subscribers")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                }
                .padding()
                .background(.regularMaterial)
                
                // Video list
                if viewModel.isLoadingVideos {
                    Spacer()
                    ProgressView("Loading videos...")
                        .font(.system(size: 14))
                    Spacer()
                } else if let error = viewModel.videoErrorMessage {
                    Spacer()
                    VStack(spacing: 12) {
                        Image(systemName: "exclamationmark.triangle")
                            .font(.largeTitle)
                            .foregroundStyle(.orange)
                        Text(error)
                            .multilineTextAlignment(.center)
                    }
                    .foregroundStyle(.secondary)
                    Spacer()
                } else if viewModel.videos.isEmpty {
                    Spacer()
                    Text("No videos available")
                        .foregroundStyle(.secondary)
                    Spacer()
                } else {
                    List(viewModel.videos) { video in
                        VideoRowView(video: video)
                    }
                    .listStyle(.plain)
                }
            }
        } else {
            // Placeholder when nothing is selected
            VStack(spacing: 20) {
                Image(systemName: "play.rectangle.on.rectangle")
                    .font(.system(size: 80))
                    .foregroundStyle(.tertiary)
                Text("Select a channel\nfrom the sidebar")
                    .font(.title3)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

// MARK: - Video Row
struct VideoRowView: View {
    let video: YouTubeVideo
    
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            // Thumbnail
            AsyncImage(url: URL(string: video.thumbnailURL)) { image in
                image.resizable()
                    .aspectRatio(contentMode: .fill)
            } placeholder: {
                Rectangle()
                    .fill(.gray.opacity(0.3))
                    .overlay {
                        ProgressView()
                    }
            }
            .frame(width: 160, height: 90)
            .clipShape(RoundedRectangle(cornerRadius: 8))
            
            // Info
            VStack(alignment: .leading, spacing: 6) {
                Text(video.title)
                    .font(.headline)
                    .lineLimit(2)
                
                Text(video.publishedAt.formatted(date: .abbreviated, time: .omitted))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                
                if !video.description.isEmpty {
                    Text(video.description)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
                
                Spacer()
            }
            
            Spacer()
        }
        .padding(.vertical, 6)
    }
}

//#Preview {
//    TheatreContentView()
//}
