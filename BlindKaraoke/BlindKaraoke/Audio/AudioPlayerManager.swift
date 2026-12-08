//
//  AudioPlayerManager.swift
//  BlindKaraoke
//
//  Created by Hamza Ahmad
//

import Foundation
import AVFoundation
import Combine

final class AudioPlayerManager: ObservableObject {

    private var audioPlayer: AVAudioPlayer?

    @Published private(set) var isPlaying = false
    @Published private(set) var currentTime: TimeInterval = 0
    @Published private(set) var duration: TimeInterval = 0

    func prepareAudio(from url: URL) async throws {
        let player = try await Self.makePlayer(from: url) // spielt konkrete Audiodatei ab
        try Task.checkCancellation()

        audioPlayer = player
        duration = player.duration
        currentTime = 0
        isPlaying = false
    }

    // audio im Hintergrund vorbereiten damit die App dabei nicht hängen bleibt, also Ausnahme von Main Actor
    @concurrent
    private static func makePlayer(from url: URL) async throws -> sending AVAudioPlayer {
        try Task.checkCancellation()

        let audioSession = AVAudioSession.sharedInstance() // holt bestehende AudioSession
        try audioSession.setCategory(.playback, mode: .default) // playback = musikwiedergabe
        try audioSession.setActive(true)

        let player = try AVAudioPlayer(contentsOf: url)
        guard player.prepareToPlay() else {
            throw NSError(
                domain: "AudioPlayerManager",
                code: 1,
                userInfo: [NSLocalizedDescriptionKey: "The song could not be prepared."]
            )
        }

        try Task.checkCancellation()
        return player
    }

    func play() {
        guard let audioPlayer else { return }

        if currentTime >= duration {
            currentTime = 0
        }

        audioPlayer.currentTime = currentTime
        isPlaying = audioPlayer.play()
    }

    // Pause merkt sich die Position. Beim nächsten Start geht es dort weiter.
    func pause() {
        updatePlaybackTime()

        guard let audioPlayer, isPlaying else { return }

        audioPlayer.pause()
        currentTime = audioPlayer.currentTime
        isPlaying = false
    }

    func restart() {
        currentTime = 0
        play()
    }

    // Beim Spielerwechsel oder Spielende stoppen und auf 00:00 zurücksetzen.
    func stop() {
        audioPlayer?.stop()
        audioPlayer?.currentTime = 0
        currentTime = 0
        isPlaying = false
    }

    func skip(by seconds: TimeInterval) {
        guard let audioPlayer else { return }

        updatePlaybackTime()

        // Nicht vor 00:00 oder hinter das Ende vom Song springen.
        let newTime = min(max(currentTime + seconds, 0), duration)

        if newTime >= duration {
            audioPlayer.pause()
            isPlaying = false
        }

        audioPlayer.currentTime = newTime
        currentTime = newTime
    }

    func updatePlaybackTime() {
        guard let audioPlayer, isPlaying else { return }

        if audioPlayer.isPlaying {
            currentTime = audioPlayer.currentTime
        } else {
            // Wenn der Song fertig ist kann AP zeit auf 0 setzen
            // Im Timer soll dann trotzdem die volle Songdauer stehen.
            let position = audioPlayer.currentTime
            currentTime = position == 0 ? duration : position
            isPlaying = false
        }
    }
}
