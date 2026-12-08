//
//  LeaderboardEntry.swift
//  BlindKaraoke
//
//  Created by Hamza Ahmad
//

import Foundation

struct LeaderboardEntry: Codable, Identifiable {
    let name: String
    let correct: Int
    let total: Int

    var id: String { name.lowercased() }

    var accuracy: Double {
        total > 0 ? Double(correct) / Double(total) : 0
    }

    func isBetter(than other: LeaderboardEntry) -> Bool {
        if correct != other.correct {
            return correct > other.correct
        }
        return accuracy > other.accuracy
    }
}
