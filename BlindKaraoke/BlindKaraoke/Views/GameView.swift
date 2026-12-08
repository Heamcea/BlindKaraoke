//
//  GameView.swift
//  BlindKaraoke
//
//  Created by Hamza Ahmad
//

import SwiftUI

struct GameView: View {
    // Das Spiel kann immer nur in einer dieser Phasen sein
    private enum GamePhase: Equatable {
        case loading
        case preparingSong
        case ready
        case revealed
        case finished
        case failed(String)
    }

    @Environment(\.dismiss) private var dismiss // zum beenden navigation

    let categories: [MusicCategory]
    let numberOfRounds: Int?

    @State private var game: GameState
    @State private var allLyrics: [String: String] = [:]
    @State private var phase: GamePhase = .loading
    @State private var preparationTask: Task<Void, Never>?
    @State private var isGameVisible = false
    @State private var hasStartedSong = false

    @StateObject private var audioPlayer = AudioPlayerManager()
    private let leaderboardManager = LeaderboardManager()
    private let driveAPIClient = DriveAPIClient()

    init(players: [Player], categories: [MusicCategory], numberOfRounds: Int?) {
        self.categories = categories
        self.numberOfRounds = numberOfRounds
        _game = State(initialValue: GameState(players: players, numberOfRounds: numberOfRounds))
    }

    var body: some View {
        Group {
            switch phase {
            case .finished:
                GameResultsView(players: game.players, playedSongs: game.playedSongs,
                                numberOfRounds: numberOfRounds, onPlayAgain: {
                    audioPlayer.stop()
                    dismiss()
                })
            case .loading, .preparingSong:
                VStack(spacing: 12) {
                    ProgressView()
                    Text(phase == .loading ? "Loading game..." : "Preparing song...")
                        .foregroundStyle(.secondary)
                }
            case .failed(let errorMessage):
                VStack(spacing: 12) {
                    Text("Something went wrong").font(.headline)
                    Text(errorMessage).foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .padding()
            case .ready, .revealed:
                gameContent
            }
        }
        .navigationTitle("Blind Karaoke")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            isGameVisible = true
            leaderboardManager.savePlayerNames(game.players.map(\.name))
            loadGame()
        }
        .onDisappear {
            isGameVisible = false
            preparationTask?.cancel()
            audioPlayer.stop()
        }
    }

    // MARK: - UI

    private var gameContent: some View {
        ScrollView {
            VStack(spacing: 24) {
                roundInformation
                playerInformation

                if phase == .ready {
                    Text("Your song is ready!").font(.title3)
                    Image(systemName: "music.note")
                        .font(.system(size: 70))
                        .foregroundStyle(.secondary)
                }

                AudioControlsView(audioPlayer: audioPlayer, hasStartedSong: hasStartedSong,
                                  onTogglePlayback: togglePlayback)

                if phase == .ready {
                    Button {
                        phase = .revealed
                    } label: {
                        Label("Reveal Song", systemImage: "eye.fill")
                            .frame(maxWidth: .infinity).padding()
                    }
                    .buttonStyle(.bordered)
                }

                if phase == .revealed {
                    revealedSongContent
                }

                if numberOfRounds == nil {
                    Button(role: .destructive, action: finishGame) {
                        Label("End Game", systemImage: "flag.checkered")
                    }
                    .padding(.top)
                }
            }
            .padding()
        }
        .safeAreaInset(edge: .bottom) {
            // Correct und Wrong bleiben unten, auch wenn die Lyrics lang sind.
            if phase == .revealed {
                resultButtons
                    .padding(.horizontal)
                    .padding(.bottom, 8)
                    .background(.regularMaterial)
            }
        }
    }

    private var roundInformation: some View {
        let round = game.currentRound
        let title = numberOfRounds.map { "Round \(round) / \($0)" } ?? "Round \(round)"
        return Text(title).font(.headline).foregroundStyle(.secondary)
    }

    private var playerInformation: some View {
        VStack(spacing: 6) {
            Text(game.currentPlayer.name).font(.largeTitle).bold()
            Text("Score: \(game.currentPlayer.score)").foregroundStyle(.secondary)
        }
    }

    private var revealedSongContent: some View {
        VStack(spacing: 16) {
            Divider()
            if let song = game.currentSong {
                Text(song.title).font(.title).bold().multilineTextAlignment(.center)
                Text(song.artist).font(.title3).foregroundStyle(.secondary)
                Text(song.category.name).font(.caption).foregroundStyle(.secondary)
            }
            Divider()
            Text("Lyrics").font(.headline)

            // Die Lyrics liegen schon im Speicher, also kein neuer Download.
            if let song = game.currentSong, let lyrics = allLyrics["\(song.artist)__\(song.title)"] {
                ScrollView {
                    Text(lyrics).frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(height: 220)
                .id(song.id)
            } else {
                Text("No lyrics available.").foregroundStyle(.secondary)
            }
        }
    }

    private var resultButtons: some View {
        VStack(spacing: 12) {
            Text("Did you get it?").font(.headline)
            HStack(spacing: 12) {
                Button { submitResult(success: true) } label: {
                    Label("Correct", systemImage: "checkmark")
                        .frame(maxWidth: .infinity).padding()
                }
                .buttonStyle(.borderedProminent)
                .disabled(!hasStartedSong)

                Button { submitResult(success: false) } label: {
                    Label("Wrong", systemImage: "xmark")
                        .frame(maxWidth: .infinity).padding()
                }
                .buttonStyle(.bordered)
                .disabled(!hasStartedSong)
            }
        }
        .padding(.top)
    }

    // MARK: - Spielablauf und Downloads

    private func loadGame() {
        guard game.songs.isEmpty, phase != .finished else { return }
        phase = .loading

        // lyrics.json einmal laden und danach nur noch lokal nachschauen.
        driveAPIClient.fetchLyrics { lyrics, error in
            guard isGameVisible, phase == .loading else { return }
            if let lyrics { allLyrics = lyrics }
            #if DEBUG
            if let error { print("Lyrics could not be loaded:", error.localizedDescription) }
            #endif
            loadSongs()
        }
    }

    private func loadSongs() {
        driveAPIClient.fetchSongs(categories: categories) { songs, error in
            guard isGameVisible, phase == .loading else { return }
            if let songs {
                guard !songs.isEmpty else {
                    phase = .failed("No songs found.")
                    return
                }
                game.setSongs(songs)
                prepareNextSong()
            } else {
                phase = .failed(error?.localizedDescription ?? "The songs could not be loaded.")
            }
        }
    }

    private func prepareNextSong() {
        guard isGameVisible, phase != .finished else { return }
        guard !game.songs.isEmpty else {
            phase = .failed("No song available.")
            return
        }
        audioPlayer.stop()
        guard let song = game.nextSong() else {
            phase = .failed("No song available.")
            return
        }

        // Neuer Zug: Song noch nicht abspielen oder auflösen.
        phase = .preparingSong
        hasStartedSong = false

        #if DEBUG
        print("Preparing song: \(song.artist) - \(song.title)")
        #endif

        driveAPIClient.downloadAudioFile(fileID: song.audioFileID) { localURL, error in
            guard isGameVisible, phase == .preparingSong else { return }
            guard let localURL else {
                phase = .failed(error?.localizedDescription ?? "The song could not be downloaded.")
                return
            }

            preparationTask = Task {
                do {
                    try await audioPlayer.prepareAudio(from: localURL)
                    guard !Task.isCancelled, isGameVisible, phase == .preparingSong else { return }
                    phase = .ready
                } catch {
                    guard !Task.isCancelled, isGameVisible, phase == .preparingSong else { return }
                    phase = .failed(error.localizedDescription)
                }
            }
        }
    }

    private func togglePlayback() {
        if audioPlayer.isPlaying {
            audioPlayer.pause()
            return
        }
        audioPlayer.play()
        guard audioPlayer.isPlaying else { return }
        // Nur beim ersten Start den nächsten Song schon herunterladen.
        if !hasStartedSong {
            hasStartedSong = true
            prefetchNextSong()
        }
    }

    private func prefetchNextSong() {
        guard game.hasAnotherTurn, let nextSong = game.peekNextSong() else { return }
        #if DEBUG
        print("Prefetching next song: \(nextSong.artist) - \(nextSong.title)")
        #endif
        driveAPIClient.downloadAudioFile(fileID: nextSong.audioFileID) { _, error in
            #if DEBUG
            if let error {
                print("Prefetch failed:", error.localizedDescription)
            } else {
                print("Next song is ready in cache")
            }
            #endif
        }
    }

    private func submitResult(success: Bool) {
        guard phase == .revealed, hasStartedSong else { return }
        audioPlayer.stop()
        game.recordResult(correct: success)
        if game.advanceTurn() {
            prepareNextSong()
        } else {
            finishGame()
        }
    }

    private func finishGame() {
        guard phase != .finished else { return }
        preparationTask?.cancel()
        audioPlayer.stop()
        leaderboardManager.saveGameResults(players: game.players,
                                           results: game.playedSongs.map(\.wasCorrect),
                                           numberOfRounds: numberOfRounds)
        phase = .finished
    }
}
