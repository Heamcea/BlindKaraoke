//
//  PlayerSetupView.swift
//  BlindKaraoke
//
//  Created by Hamza Ahmad
//

import SwiftUI

struct PlayerSetupView: View {
    let gameMode: GameMode
    @State private var players: [Player]
    @State private var savedPlayerNames: [String] = []
    @FocusState private var focusedPlayerID: UUID?

    private let leaderboardManager = LeaderboardManager()

    init(gameMode: GameMode) {
        self.gameMode = gameMode

        if gameMode == .singlePlayer {
            _players = State(initialValue: [Player(name: "")])
        } else {
            _players = State(initialValue: [Player(name: ""), Player(name: "")])
        }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                Text(gameMode == .singlePlayer ? "Single Player" : "Multiplayer")
                    .font(.largeTitle)
                    .bold()

                VStack(spacing: 12) {
                    ForEach($players) { $player in
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                TextField("Player name", text: $player.name)
                                    .textFieldStyle(.plain)
                                    .padding(14)
                                    .clipShape(RoundedRectangle(cornerRadius: 10))
                                    .overlay {
                                        RoundedRectangle(cornerRadius: 10)
                                            .stroke(Color.accentColor.opacity(0.7), lineWidth: 1)
                                    }
                                    .textInputAutocapitalization(.words)
                                    .autocorrectionDisabled()
                                    .focused($focusedPlayerID, equals: player.id)

                                if gameMode == .multiplayer && players.count > 2 {
                                    Button {
                                        removePlayer(player.id)
                                    } label: {
                                        Image(systemName: "trash")
                                    }
                                    .foregroundStyle(.red)
                                }
                            }

                            // Im Multiplayer nur unter dem ausgewählten Namensfeld Vorschläge anzeigen.
                            if gameMode == .singlePlayer || focusedPlayerID == player.id {
                                let otherNames = players.filter { $0.id != player.id }.map(\.name)
                                PlayerNameSuggestions(
                                    name: $player.name,
                                    savedNames: savedPlayerNames.filter { saved in
                                        !otherNames.contains { LeaderboardManager.nameKey($0) == LeaderboardManager.nameKey(saved) }
                                    },
                                    onSelect: { focusedPlayerID = nil }
                                )
                            }
                        }
                    }
                }

                if gameMode == .multiplayer {
                    Button {
                        addPlayer()
                    } label: {
                        Label("Add Player", systemImage: "plus")
                    }
                    .buttonStyle(.bordered)
                    .disabled(players.count >= 8)
                }

                if hasDuplicateNames {
                    Text("Each player needs a different name.")
                        .font(.caption)
                        .foregroundStyle(.red)
                }

                NavigationLink {
                    CategorySelectionView(players: normalizedPlayers)
                } label: {
                    Text("Continue")
                        .frame(maxWidth: .infinity)
                        .padding()
                }
                .buttonStyle(.borderedProminent)
                .disabled(!canContinue)
            }
            .padding()
        }
        .navigationTitle("Players")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { savedPlayerNames = leaderboardManager.savedPlayerNames } // Gespeicherte Playernames holen
    }

    private var hasDuplicateNames: Bool {
        // Namen standartisieren und leere entfernen vorm Vergleich
        let names = players.map { LeaderboardManager.nameKey($0.name) }.filter { !$0.isEmpty }
        // Set entfernt duplikate
        return Set(names).count != names.count
    }

    private var normalizedPlayers: [Player] {
        // Namenschreibweise von vorherigen übernehmen
        players.map { player in
            var updated = player
            updated.name = leaderboardManager.canonicalName(player.name)
            return updated
        }
    }

    private var canContinue: Bool {
        // Erst wenn alle namen eigegeben wurden
        let allNamesEntered = players.allSatisfy { !LeaderboardManager.nameKey($0.name).isEmpty }
        return allNamesEntered && !hasDuplicateNames &&
            (gameMode == .singlePlayer ? players.count == 1 : players.count >= 2)
    }

    private func addPlayer() {
        guard players.count < 8 else { return }
        players.append(Player(name: ""))
    }

    private func removePlayer(_ id: UUID) {
        guard players.count > 2 else { return }
        if focusedPlayerID == id { focusedPlayerID = nil }
        players.removeAll { $0.id == id }
    }
}

private struct PlayerNameSuggestions: View {
    @Binding var name: String // Name des aktuellen Players
    let savedNames: [String] // alle verfügbaren Namen
    let onSelect: () -> Void

    private var matchingNames: [String] {
        let query = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if query.isEmpty { return savedNames }
        // Beim Tippen nur noch die Namen anzeigen, die zur Eingabe passen bzw Inhalten sind
        return savedNames.filter { $0.localizedCaseInsensitiveContains(query) }
    }

    var body: some View {
        if !matchingNames.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Text(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                     ? "Previous Players" : "Matching Players")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                ScrollView {
                    VStack(spacing: 4) {
                        ForEach(matchingNames, id: \.self) { savedName in
                            Button {
                                name = savedName
                                onSelect()
                            } label: {
                                HStack {
                                    Image(systemName: "person.circle")
                                    Text(savedName)
                                    Spacer()
                                    Image(systemName: name == savedName ? "checkmark.circle.fill" : "chevron.right")
                                }
                                .frame(minHeight: 44)
                                .padding(.horizontal, 12)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .background(.secondary.opacity(0.1), in: RoundedRectangle(cornerRadius: 8))
                        }
                    }
                }
                .frame(height: CGFloat(min(matchingNames.count, 4) * 48 - 4))
            }
        }
    }
}
