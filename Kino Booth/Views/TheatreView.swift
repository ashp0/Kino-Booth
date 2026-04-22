//
//  TheatreView.swift
//  Kino Booth
//
//  Created by Ashwin Paudel on 2026-04-22.
//
import SwiftUI

struct TheatreView: View {
    @StateObject private var viewModel = TheatreSidebarViewModel()

    var body: some View {
        NavigationSplitView {
            TheatreSidebar(viewModel: viewModel)
        } detail: {
            TheatreContentView(viewModel: viewModel)
        }
        .navigationTitle("Kino Booth")
        .navigationSplitViewStyle(.balanced)
    }
}
