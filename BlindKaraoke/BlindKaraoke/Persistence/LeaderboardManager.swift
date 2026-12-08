//
//  LeaderboardManager.swift
//  BlindKaraoke
//
//  Created by Hamza Ahmad
//

import Foundation

struct LeaderboardManager {
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    // Leerzeichen und Groß-/Kleinschreibung sollen keinen neuen Spieler erzeugen.
    static func nameKey(_ name: String) -> String {
        name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    var savedPlayerNames: [String] {
        (defaults.stringArray(forKey: "savedPlayerNames") ?? [])
            .sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
    }

    func savePlayerNames(_ names: [String]) {
        var savedNames = savedPlayerNames

        for name in names {
            let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }
            
            // Checken ob er schon existiert in savedPlayerNames sonst hinzufügen
            if !savedNames.contains(where: { Self.nameKey($0) == Self.nameKey(trimmed) }) {
                savedNames.append(trimmed)
            }
        }
        // Alte key-Value überschreiben mit neuer Liste
        defaults.set(savedNames, forKey: "savedPlayerNames")
    }

    func canonicalName(_ name: String) -> String {
        savedPlayerNames.first { Self.nameKey($0) == Self.nameKey(name) }
            ?? name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    func highscores(for mode: GameMode) -> [LeaderboardEntry] {
        // Multiplayer oder singleplayer highscore
        guard let data = defaults.data(forKey: storageKey(for: mode)),
              let entries = try? JSONDecoder().decode([LeaderboardEntry].self, from: data) else {
            return []
        }

        return entries.sorted { first, second in
            if first.isBetter(than: second) { return true }
            if second.isBetter(than: first) { return false }
            return first.name.localizedCaseInsensitiveCompare(second.name) == .orderedAscending
        }
    }

    func saveGameResults(players: [Player], results: [Bool], numberOfRounds: Int?) {
        // Nur Unlimited kommt in die Rangliste. Die Namen speichern wir separat.
        guard numberOfRounds == nil, !players.isEmpty else { return }

        // Nur volle Runden zählen, sonst hätte jemand mehr Chancen auf Punkte.
        let completedRounds = results.count / players.count
        guard completedRounds > 0 else { return }

        let mode: GameMode = players.count == 1 ? .singlePlayer : .multiplayer
        var entries = highscores(for: mode)
        let completedTurns = results.prefix(completedRounds * players.count) // Auswahl der Elemente

        for (index, player) in players.enumerated() { // Gibt zusätzlich Index
            var correct = 0

            for (turn, wasCorrect) in completedTurns.enumerated() { // Holt nur die trues für den jeweiligen Player.
                if turn % players.count == index && wasCorrect {
                    correct += 1
                }
            }

            let entry = LeaderboardEntry(
                name: canonicalName(player.name),
                correct: correct,
                total: completedRounds
            )

            guard !entry.name.isEmpty else { continue }

            // Einen alten Rekord nur ersetzen, wenn das neue Ergebnis besser ist.
            if let existingIndex = entries.firstIndex(where: { $0.id == entry.id }) {
                if entry.isBetter(than: entries[existingIndex]) {
                    entries[existingIndex] = entry
                }
            } else {
                entries.append(entry)
            }
        }

        if let data = try? JSONEncoder().encode(entries) {
            defaults.set(data, forKey: storageKey(for: mode))
        }
    }

    private func storageKey(for mode: GameMode) -> String {
        mode == .singlePlayer ? "singlePlayerHighscores" : "multiplayerHighscores"
    }
}
