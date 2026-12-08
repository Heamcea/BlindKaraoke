//
//  GameResultsView.swift
//  BlindKaraoke
//
//  Created by Hamza Ahmad
//

import SwiftUI

struct GameResultsView: View {
    let players: [Player]
    let playedSongs: [PlayedSongResult]
    let numberOfRounds: Int?
    let onPlayAgain: () -> Void

    private var playedRounds: Int {
        guard !players.isEmpty, !playedSongs.isEmpty else { return 0 }
        // Auch eine angefangene Runde zählt hier als gespielt.
        return (playedSongs.count + players.count - 1) / players.count
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                Image(systemName: "trophy.fill").font(.system(size: 60))
                Text("Results").font(.largeTitle).bold()
                Text(playedRounds == 1 ? "1 Round played" : "\(playedRounds) Rounds played")
                    .font(.headline).foregroundStyle(.secondary)

                if players.count == 1 {
                    singlePlayerResults
                } else {
                    multiplayerResults
                }

                if numberOfRounds == nil {
                    if players.count > 1 && playedSongs.count % players.count != 0 {
                        Text("Only completed rounds count toward the leaderboard.")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    NavigationLink {
                        LeaderboardView()
                    } label: {
                        Label("View Leaderboard", systemImage: "trophy")
                    }
                    .buttonStyle(.bordered)
                }

                Button(action: onPlayAgain) {
                    Label("Play Again", systemImage: "arrow.counterclockwise")
                        .frame(maxWidth: .infinity).padding()
                }
                .buttonStyle(.borderedProminent)
            }
            .padding()
        }
    }

    private var singlePlayerResults: some View {
        VStack(spacing: 20) {
            Text("\(players[0].score) of \(playedSongs.count) correct").font(.title2).bold()
            VStack(spacing: 10) {
                ForEach(playedSongs) { result in
                    HStack(spacing: 12) {
                        Image(systemName: result.wasCorrect ? "checkmark.circle.fill" : "xmark.circle.fill")
                        VStack(alignment: .leading, spacing: 3) {
                            Text(result.song.title).font(.headline)
                            Text(result.song.artist).font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                    }
                    .padding().background(.secondary.opacity(0.1))
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                }
            }
        }
    }

    private var multiplayerResults: some View {
        VStack(spacing: 12) {
            ForEach(players.sorted { $0.score > $1.score }) { player in
                HStack {
                    Text(player.name).font(.headline)
                    Spacer()
                    Text(player.score == 1 ? "1 Point" : "\(player.score) Points").bold()
                }
                .padding().background(.secondary.opacity(0.1))
                .clipShape(RoundedRectangle(cornerRadius: 12))
            }
        }
    }
}
