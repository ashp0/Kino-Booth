//
//  ImageCache.swift
//  Kino Booth
//
//  Created by Ashwin Paudel on 2026-04-22.
//

import SwiftUI

/// Thread-safe NSImage cache backed by NSCache.
/// NSCache automatically evicts entries under memory pressure — zero manual management needed.
final class ImageCache: @unchecked Sendable {
    static let shared = ImageCache()

    private let cache: NSCache<NSString, NSImage> = {
        let c = NSCache<NSString, NSImage>()
        c.countLimit        = 150          // max 150 thumbnails in RAM
        c.totalCostLimit    = 40_000_000   // ~40 MB ceiling
        return c
    }()

    private init() {}

    func image(for urlString: String) -> NSImage? {
        cache.object(forKey: urlString as NSString)
    }

    func store(_ image: NSImage, for urlString: String) {
        // cost ≈ pixel count × 4 bytes (RGBA)
        let cost = Int(image.size.width * image.size.height * 4)
        cache.setObject(image, forKey: urlString as NSString, cost: cost)
    }
}

/// Drop-in replacement for AsyncImage that hits NSCache first, then the network.
/// Images load on a .utility Task (background QoS) so they don't compete with
/// UI work on the main thread and the OS can park them on battery.
struct CachedAsyncImage<Content: View, Placeholder: View>: View {
    let urlString: String
    @ViewBuilder let content: (Image) -> Content
    @ViewBuilder let placeholder: () -> Placeholder

    @State private var nsImage: NSImage? = nil
    @State private var loadTask: Task<Void, Never>? = nil

    var body: some View {
        Group {
            if let nsImage {
                content(Image(nsImage: nsImage))
            } else {
                placeholder()
            }
        }
        .onAppear(perform: load)
        .onDisappear { loadTask?.cancel() }
    }

    private func load() {
        // Already cached — free and synchronous
        if let hit = ImageCache.shared.image(for: urlString) {
            nsImage = hit
            return
        }
        guard let url = URL(string: urlString) else { return }

        loadTask = Task(priority: .utility) {          // low-priority, battery-friendly
            guard let (data, _) = try? await URLSession.shared.data(from: url),
                  !Task.isCancelled,
                  let img = NSImage(data: data) else { return }
            ImageCache.shared.store(img, for: urlString)
            await MainActor.run { nsImage = img }
        }
    }
}
