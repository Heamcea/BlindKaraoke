//
//  BlindKaraokeApp.swift
//  BlindKaraoke
//
//  Created by Hamza Ahmad
//

import SwiftUI

@main
struct BlindKaraokeApp: App {
    var body: some Scene {
        WindowGroup {
            NavigationStack {
                HomeView()
            }
            .preferredColorScheme(.dark)
        }
    }
}
