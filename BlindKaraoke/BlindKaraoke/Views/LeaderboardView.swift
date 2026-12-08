//
//  LeaderboardView.swift
//  BlindKaraoke
//
//  Created by Hamza Ahmad
//

import SwiftUI

struct LeaderboardView: View {
    @State private var gameMode: GameMode = .singlePlayer
    @State private var entries: [LeaderboardEntry] = []

    private let leaderboardManager = LeaderboardManager()

    var body: some View {
        VStack(spacing: 16) {

            Picker("Game Mode", selection: $gameMode) {
                Text("Single Player").tag(GameMode.singlePlayer)
                Text("Multiplayer").tag(GameMode.multiplayer)
            }
            .pickerStyle(.segmented)
            .padding(.horizontal)

            if entries.isEmpty {
                ContentUnavailableView(
                    "No Highscores Yet",
                    systemImage: "trophy",
                    description: Text("Finish an Unlimited game to enter the leaderboard.")
                )
            } else {
                List {
                    Section {
                        ForEach(Array(entries.enumerated()), id: \.element.id) { index, entry in
                            HStack(spacing: 12) {
                                Text("\(rank(for: index)).")
                                    .font(.headline.monospacedDigit())
                                    .frame(minWidth: 32, alignment: .leading)

                                Text(entry.name)
                                    .font(.headline)

                                Spacer()

                                VStack(alignment: .trailing, spacing: 4) {
                                    Text("\(entry.correct) / \(entry.total)")
                                        .font(.headline.monospacedDigit())
                                    Text(entry.accuracy.formatted(.percent.precision(.fractionLength(1))))
                                        .font(.caption.monospacedDigit())
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .accessibilityElement(children: .combine)
                        }
                    } header: {
                        HStack {
                            Text("Player")
                            Spacer()
                            Text("Correct / Songs")
                        }
                    }
                }
            }
        }
        .padding(.top)
        .navigationTitle("Leaderboard")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { loadHighscores() }
        .onChange(of: gameMode) { _, _ in loadHighscores() }
    }

    private func loadHighscores() {
        entries = leaderboardManager.highscores(for: gameMode)
    }

    private func rank(for index: Int) -> Int {
        let entry = entries[index]
        let first = entries.firstIndex {
            $0.correct == entry.correct && $0.accuracy == entry.accuracy
        }
        return (first ?? index) + 1
    }
}
