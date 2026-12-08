//
//  AudioControlsView.swift
//  BlindKaraoke
//
//  Created by Hamza Ahmad
//

import SwiftUI
import Combine

struct AudioControlsView: View {
    @ObservedObject var audioPlayer: AudioPlayerManager
    let hasStartedSong: Bool
    let onTogglePlayback: () -> Void

    // Viermal pro Sekunde die aktuelle Zeit holen, damit der Balken flüssig läuft.
    private let playbackTimer = Timer.publish(every: 0.25, on: .main, in: .common).autoconnect()

    var body: some View {
        VStack(spacing: 12) {
            HStack {
                Text(formatTime(audioPlayer.currentTime))
                Spacer()
                Text(formatTime(audioPlayer.duration))
            }
            .font(.caption.monospacedDigit())
            .foregroundStyle(.secondary)

            ProgressView(value: audioPlayer.currentTime,
                         total: audioPlayer.duration > 0 ? audioPlayer.duration : 1)

            HStack(spacing: 12) {
                skipButton(seconds: -10, icon: "gobackward.10", label: "Back 10 seconds")
                skipButton(seconds: 10, icon: "goforward.10", label: "Forward 10 seconds")
            }
            .disabled(!hasStartedSong)

            HStack(spacing: 12) {
                Button(action: onTogglePlayback) {
                    Label(playbackButtonTitle, systemImage: audioPlayer.isPlaying ? "pause.fill" : "play.fill")
                        .frame(maxWidth: .infinity).padding(.vertical)
                }
                .buttonStyle(.borderedProminent)

                Button { audioPlayer.restart() } label: {
                    Label("Restart", systemImage: "arrow.counterclockwise")
                        .frame(maxWidth: .infinity).padding(.vertical)
                }
                .buttonStyle(.bordered)
                .disabled(!hasStartedSong)
            }
        }
        .onReceive(playbackTimer) { _ in
            audioPlayer.updatePlaybackTime()
        }
    }

    private func skipButton(seconds: TimeInterval, icon: String, label: String) -> some View {
        Button { audioPlayer.skip(by: seconds) } label: {
            Image(systemName: icon).font(.title2).frame(minWidth: 44, minHeight: 44)
        }
        .accessibilityLabel(label)
        .buttonStyle(.bordered)
    }

    private var playbackButtonTitle: String {
        if audioPlayer.isPlaying { return "Pause" }
        if !hasStartedSong || audioPlayer.currentTime >= audioPlayer.duration { return "Start" }
        return "Continue"
    }

    // Zum Beispiel aus 75 Sekunden wird 01:15.
    private func formatTime(_ time: TimeInterval) -> String {
        let seconds = Int(max(time, 0))
        return String(format: "%02d:%02d", seconds / 60, seconds % 60)
    }
}
