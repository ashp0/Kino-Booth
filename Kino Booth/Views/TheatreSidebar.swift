//
//  TheatreSidebar.swift
//  Kino Booth
//
//  Created by Ashwin Paudel on 2026-04-22.
//

import SwiftUI

struct TheatreSidebar: View {
    var body: some View {
        List {
            ForEach(0..<100) {
                Text("\($0)")
                    .padding(.vertical, 8)
            }
        }
    }
}

#Preview {
    TheatreSidebar()
}
