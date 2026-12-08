//
//  GameState.swift
//  BlindKaraoke
//
//  Created by Hamza Ahmad
//

import Foundation

struct PlayedSongResult: Identifiable {
    let id = UUID()
    let song: Song
    let wasCorrect: Bool
}

struct GameState {
    let numberOfRounds: Int?
    private(set) var players: [Player]
    private(set) var currentPlayerIndex = 0
    private(set) var currentRound = 1
    private(set) var playedSongs: [PlayedSongResult] = []
    private(set) var songs: [Song] = []
    private(set) var remainingSongs: [Song] = []
    private(set) var currentSong: Song?

    init(players: [Player], numberOfRounds: Int?) {
        self.players = players
        self.numberOfRounds = numberOfRounds
    }

    var currentPlayer: Player { players[currentPlayerIndex] }

    var hasAnotherTurn: Bool {
        if currentPlayerIndex < players.count - 1 { return true }
        if let numberOfRounds { return currentRound < numberOfRounds }
        return true // nil wegen unlimited Rounds.
    }

    // Alle Songs einmal durchmischen, bevor das Spiel losgeht.
    mutating func setSongs(_ songs: [Song]) {
        self.songs = songs
        remainingSongs = songs.shuffled()
    }

    private mutating func refillSongsIfNeeded() {
        guard remainingSongs.isEmpty else { return }
        remainingSongs = songs.shuffled()

        // Wenn möglich, nicht direkt nochmal denselben Song nehmen.
        if songs.count > 1, let currentSong, remainingSongs.first?.id == currentSong.id {
            remainingSongs.swapAt(0, 1)
        }
    }

    mutating func nextSong() -> Song? {
        refillSongsIfNeeded()
        guard !remainingSongs.isEmpty else { return nil }
        let song = remainingSongs.removeFirst()
        currentSong = song
        return song
    }

    // Nur nachschauen, welcher Song als Nächstes dran ist. Nicht entfernen!
    mutating func peekNextSong() -> Song? {
        refillSongsIfNeeded()
        return remainingSongs.first
    }

    mutating func recordResult(correct: Bool) {
        if correct { players[currentPlayerIndex].score += 1 }
        if let currentSong {
            playedSongs.append(PlayedSongResult(song: currentSong, wasCorrect: correct))
        }
    }

    // false bedeutet: Alle geplanten Runden sind fertig.
    mutating func advanceTurn() -> Bool {
        if currentPlayerIndex < players.count - 1 {
            currentPlayerIndex += 1
            return true
        }
        if let numberOfRounds, currentRound >= numberOfRounds { return false }
        currentPlayerIndex = 0
        currentRound += 1
        return true
    }
}

