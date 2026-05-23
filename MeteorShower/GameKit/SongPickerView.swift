//
//  SongPickerView.swift
//  MeteorShower / GameKit — universe-tune branch
//
//  Full-screen overlay that lets the player choose a song before the
//  game starts.  Two built-in cards + an Apple Music card; clicking
//  a built-in fires onSelect, clicking the Apple Music card fires
//  onOpenAppleMusic so ContentView can push the browser overlay.
//

import Combine
import SwiftUI

// MARK: - Preview controller

@MainActor
final class SongPreviewController: ObservableObject {
    @Published private(set) var previewingTitle: String? = nil

    private var task: Task<Void, Never>? = nil
    private var player: NotePlayer? = nil

    func start(_ song: TileSong) {
        stop()
        previewingTitle = song.title
        let p = NotePlayer(song: song)
        player = p
        let beatDur = song.beatDuration

        // Preview stream: lane-range notes only (drops bass octave duplicates).
        // Real tile events play at their natural duration.
        // Gap-fill tiles were short bgNotes promoted for gameplay — play them as
        // a brief pop (0.25 beats) so the beat is audible without sustaining
        // over the melody that follows (fixes Für Elise E–D#–E pattern).
        let lanePitches = Set(song.laneNotes)
        var stream: [(beat: Double, action: () -> Void)] = []
        for ev in song.events where ev.beat < 32 {
            let note = song.laneNotes[ev.lane]
            let dur  = ev.isGapFill ? beatDur * 0.25 : ev.duration * beatDur
            let vel: UInt8 = ev.isGapFill ? 58 : 70
            stream.append((ev.beat, { p.playMIDI(note, velocity: vel, durationSeconds: dur) }))
        }
        for bg in song.bgNotes where bg.beat < 32 && lanePitches.contains(bg.midiNote) {
            let note = bg.midiNote
            let dur  = bg.duration * beatDur
            stream.append((bg.beat, { p.playMIDI(note, velocity: 55, durationSeconds: dur) }))
        }
        stream.sort { $0.beat < $1.beat }

        task = Task { [weak self] in
            var prevBeat = stream.first?.beat ?? 0.0
            for item in stream {
                if Task.isCancelled { break }
                let gap = (item.beat - prevBeat) * beatDur
                if gap > 0.005 {
                    do { try await Task.sleep(for: .seconds(gap)) }
                    catch { break }
                }
                if Task.isCancelled { break }
                item.action()
                prevBeat = item.beat
            }
            await MainActor.run { self?.previewingTitle = nil }
        }
    }

    func stop() {
        task?.cancel()
        task = nil
        player?.teardown()
        player = nil
        previewingTitle = nil
    }
}

// MARK: - View

struct SongPickerView: View {

    // Ordered unlock progression — index 0 is always available.
    static let progression: [TileSong] = [
        .experience, .furElise, .eineKleine, .carmen, .bolero, .williamTell, .mountainKing
    ]

    let onSelect: (TileSong) -> Void
    let onCancel: () -> Void
    let onOpenAppleMusic: () -> Void
    /// Number of songs unlocked (1 = only Experience, 2 = Experience + Für Elise, …)
    var unlockedCount: Int = 1

    @State private var hovered: String? = nil
    @StateObject private var preview = SongPreviewController()

    @State private var requestComposer: String = ""
    @State private var requestTitle: String = ""
    @State private var requestSent: Bool = false

    @State private var feedbackText: String = ""
    @State private var feedbackSent: Bool = false

    var body: some View {
        ZStack {
            Color.black.opacity(0.82)
                .ignoresSafeArea()

            VStack(spacing: 32) {
                // Title
                VStack(spacing: 8) {
                    Text("METEOR SHOWER")
                        .font(.system(size: 32, weight: .black, design: .monospaced))
                        .foregroundStyle(
                            LinearGradient(
                                colors: [.orange, .yellow, .white],
                                startPoint: .leading, endPoint: .trailing
                            )
                        )
                        .shadow(color: .orange.opacity(0.7), radius: 14)
                        .shadow(color: .yellow.opacity(0.4), radius: 30)
                    Text("when the universe is singing along.")
                        .font(.system(size: 13, weight: .medium, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.55))
                        .italic()
                    Text("choose your song")
                        .font(.system(size: 11, weight: .medium, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.30))
                        .tracking(4)
                        .padding(.top, 4)
                }

                // Song cards — scrollable so more songs can be added freely
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 16) {
                        ForEach(Self.progression.indices, id: \.self) { i in
                            if i < unlockedCount {
                                songCard(Self.progression[i])
                            } else {
                                let prev = Self.progression[i - 1]
                                lockedCard(Self.progression[i], hint: prev.title)
                            }
                        }
                        appleMusicCard
                    }
                    .padding(.horizontal, 4)
                    .padding(.vertical, 10)
                }

                // Song request form
                songRequestForm

                // Feedback form
                feedbackForm
            }
            .padding(40)
        }
    }

    // MARK: - Song request form

    @ViewBuilder
    private var songRequestForm: some View {
        VStack(spacing: 12) {
            Text("request a song")
                .font(.system(size: 10, weight: .semibold, design: .monospaced))
                .foregroundStyle(.white.opacity(0.28))
                .tracking(4)

            if requestSent {
                HStack(spacing: 8) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                    Text("request sent — thank you!")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.60))
                }
                .transition(.opacity)
            } else {
                HStack(spacing: 10) {
                    requestField("composer / artist", text: $requestComposer, icon: "music.mic")
                    requestField("song title", text: $requestTitle, icon: "music.note")

                    Button {
                        submitRequest()
                    } label: {
                        Image(systemName: "paperplane.fill")
                            .font(.system(size: 12))
                            .foregroundStyle(canSubmit ? .white : .white.opacity(0.25))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background(
                                RoundedRectangle(cornerRadius: 8)
                                    .fill(canSubmit
                                          ? Color.indigo.opacity(0.70)
                                          : Color.white.opacity(0.05))
                            )
                    }
                    .buttonStyle(.plain)
                    .disabled(!canSubmit)
                }
            }
        }
    }

    private var canSubmit: Bool {
        !requestComposer.trimmingCharacters(in: .whitespaces).isEmpty &&
        !requestTitle.trimmingCharacters(in: .whitespaces).isEmpty
    }

    @ViewBuilder
    private func requestField(_ placeholder: String,
                               text: Binding<String>,
                               icon: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
                .font(.system(size: 10))
                .foregroundStyle(.white.opacity(0.30))
            TextField(placeholder, text: text)
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(.white)
                .textFieldStyle(.plain)
                .frame(width: 150)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(Color.white.opacity(0.05))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(Color.white.opacity(0.12), lineWidth: 1)
        )
    }

    private func submitRequest() {
        let composer = requestComposer.trimmingCharacters(in: .whitespaces)
        let title    = requestTitle.trimmingCharacters(in: .whitespaces)
        guard !composer.isEmpty, !title.isEmpty else { return }

        let subject = "Meteor Shower - Song Request"
        let body =
            "Hi there! 🌟\n\n" +
            "Someone just fell in love with Meteor Shower and has a song request for you!\n\n" +
            "🎵  Song Title:         \(title)\n" +
            "🎼  Composer / Artist:  \(composer)\n\n" +
            "They'd love to hear it raining down as glowing tiles.\n\n" +
            "Keep making the universe sing. 🌌\n\n" +
            "— Meteor Shower 🌠"

        let urlString = "mailto:pelangimasita18@gmail.com?subject=\(subject)&body=\(body)"
        if let encoded = urlString.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
           let url = URL(string: encoded) {
            #if os(macOS)
            NSWorkspace.shared.open(url)
            #else
            UIApplication.shared.open(url)
            #endif
        }

        withAnimation { requestSent = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
            requestSent     = false
            requestComposer = ""
            requestTitle    = ""
        }
    }

    // MARK: - Feedback form

    @ViewBuilder
    private var feedbackForm: some View {
        VStack(spacing: 12) {
            Text("send feedback")
                .font(.system(size: 10, weight: .semibold, design: .monospaced))
                .foregroundStyle(.white.opacity(0.28))
                .tracking(4)

            if feedbackSent {
                HStack(spacing: 8) {
                    Image(systemName: "heart.fill")
                        .foregroundStyle(.pink)
                    Text("feedback sent — means a lot, thank you!")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.60))
                }
                .transition(.opacity)
            } else {
                HStack(spacing: 10) {
                    HStack(spacing: 6) {
                        Image(systemName: "bubble.left")
                            .font(.system(size: 10))
                            .foregroundStyle(.white.opacity(0.30))
                        TextField("what's on your mind?", text: $feedbackText)
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(.white)
                            .textFieldStyle(.plain)
                            .frame(width: 360)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Color.white.opacity(0.05)))
                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.white.opacity(0.12), lineWidth: 1))

                    let canSend = !feedbackText.trimmingCharacters(in: .whitespaces).isEmpty
                    Button { submitFeedback() } label: {
                        Image(systemName: "paperplane.fill")
                            .font(.system(size: 12))
                            .foregroundStyle(canSend ? .white : .white.opacity(0.25))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background(
                                RoundedRectangle(cornerRadius: 8)
                                    .fill(canSend ? Color.pink.opacity(0.60) : Color.white.opacity(0.05))
                            )
                    }
                    .buttonStyle(.plain)
                    .disabled(!canSend)
                }
            }
        }
    }

    private func submitFeedback() {
        let feedback = feedbackText.trimmingCharacters(in: .whitespaces)
        guard !feedback.isEmpty else { return }

        let subject = "Meteor Shower - Feedback"
        let body =
            "Hi! 💌\n\n" +
            "A Meteor Shower player has something to share with you:\n\n" +
            "\"\(feedback)\"\n\n" +
            "— Meteor Shower 🌠"

        let urlString = "mailto:pelangimasita18@gmail.com?subject=\(subject)&body=\(body)"
        if let encoded = urlString.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
           let url = URL(string: encoded) {
            #if os(macOS)
            NSWorkspace.shared.open(url)
            #else
            UIApplication.shared.open(url)
            #endif
        }

        withAnimation { feedbackSent = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
            feedbackSent = false
            feedbackText = ""
        }
    }

    // MARK: - Built-in song card

    @ViewBuilder
    private func songCard(_ song: TileSong) -> some View {
        let isHovered    = hovered == song.title
        let isPreviewing = preview.previewingTitle == song.title
        let accent       = song.laneColors[song.laneColors.count / 2]

        Button { preview.stop(); onSelect(song) } label: {
            VStack(alignment: .leading, spacing: 14) {

                VStack(alignment: .leading, spacing: 4) {
                    Text(song.title)
                        .font(.system(size: 20, weight: .bold, design: .monospaced))
                        .foregroundStyle(.white)
                    Text(song.composer)
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.50))
                }

                Divider()
                    .overlay(accent.opacity(0.4))

                Text("\(Int(song.bpm)) bpm")
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.35))

                HStack(spacing: 8) {
                    ForEach(0..<song.laneNotes.count, id: \.self) { lane in
                        VStack(spacing: 3) {
                            Circle()
                                .fill(song.laneColors[lane])
                                .frame(width: 7, height: 7)
                                .shadow(color: song.laneColors[lane].opacity(0.8), radius: 3)
                            Text(noteName(midi: song.laneNotes[lane]))
                                .font(.system(size: 7, design: .monospaced))
                                .foregroundStyle(.white.opacity(0.55))
                        }
                    }
                }

                tileMap(song, accent: accent)

                // Preview / stop row
                Button {
                    if isPreviewing { preview.stop() } else { preview.start(song) }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: isPreviewing ? "stop.fill" : "waveform")
                        Text(isPreviewing ? "playing: \(song.title)" : "preview")
                    }
                    .font(.system(size: 9, design: .monospaced))
                    .foregroundStyle(isPreviewing ? .orange : .white.opacity(0.40))
                    .lineLimit(1)
                }
                .buttonStyle(.plain)

                Text(isHovered ? "▶  play" : "click to play")
                    .font(.system(size: 12, weight: .semibold, design: .monospaced))
                    .foregroundStyle(isHovered ? accent : .white.opacity(0.45))
            }
            .padding(22)
            .frame(width: 210, height: 280)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(.white.opacity(isHovered ? 0.06 : 0.03))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(accent.opacity(isHovered ? 0.70 : 0.25), lineWidth: 1.5)
            )
            .shadow(color: accent.opacity(isHovered ? 0.30 : 0.05), radius: 20)
            .scaleEffect(isHovered ? 1.03 : 1.0)
            .animation(.spring(duration: 0.18), value: isHovered)
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 ? song.title : nil }
    }

    // MARK: - Tile map (debug / info)

    @ViewBuilder
    private func tileMap(_ song: TileSong, accent: Color) -> some View {
        let events = song.events
        let totalBeats = events.max(by: { $0.beat < $1.beat }).map { $0.beat + 1.0 } ?? 1.0
        let secs   = song.totalDuration
        let mins   = Int(secs) / 60
        let secRem = Int(secs) % 60
        let nSect  = 12
        let sectSz = totalBeats / Double(nSect)

        let counts: [Int] = {
            var c = [Int](repeating: 0, count: nSect)
            for ev in events { c[min(Int(ev.beat / sectSz), nSect - 1)] += 1 }
            return c
        }()
        let peak = max(counts.max() ?? 1, 1)

        VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text("\(events.count) tiles")
                    .font(.system(size: 9, weight: .semibold, design: .monospaced))
                    .foregroundStyle(accent.opacity(0.85))
                Spacer()
                Text(String(format: "%d:%02d", mins, secRem))
                    .font(.system(size: 9, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.35))
            }

            HStack(alignment: .bottom, spacing: 2) {
                ForEach(0..<nSect, id: \.self) { i in
                    let n = counts[i]
                    let h = n == 0
                        ? 3.0
                        : max(5.0, 30.0 * Double(n) / Double(peak))
                    Rectangle()
                        .fill(n == 0
                              ? Color.red.opacity(0.45)
                              : accent.opacity(0.55 + 0.45 * Double(n) / Double(peak)))
                        .frame(height: CGFloat(h))
                        .overlay(alignment: .top) {
                            if n == 0 {
                                Rectangle().fill(Color.red.opacity(0.7)).frame(height: 1)
                            }
                        }
                }
            }
            .frame(height: 32)

            Text("← full song coverage →")
                .font(.system(size: 7, design: .monospaced))
                .foregroundStyle(.white.opacity(0.20))
                .frame(maxWidth: .infinity, alignment: .center)
        }
    }

    // MARK: - Locked song card

    @ViewBuilder
    private func lockedCard(_ song: TileSong, hint: String) -> some View {
        VStack(alignment: .leading, spacing: 14) {

            VStack(alignment: .leading, spacing: 4) {
                Text(song.title)
                    .font(.system(size: 20, weight: .bold, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.25))
                Text(song.composer)
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.18))
            }

            Divider()
                .overlay(Color.white.opacity(0.12))

            Spacer()

            VStack(spacing: 10) {
                Image(systemName: "lock.fill")
                    .font(.system(size: 28, weight: .light))
                    .foregroundStyle(.white.opacity(0.22))
                Text("finish \"\(hint)\"\nwithout missing a tile")
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.22))
                    .multilineTextAlignment(.center)
                    .lineSpacing(3)
            }
            .frame(maxWidth: .infinity)

            Spacer()
        }
        .padding(22)
        .frame(width: 210, height: 280)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color.white.opacity(0.015))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(Color.white.opacity(0.10), lineWidth: 1.5)
        )
    }

    // MARK: - Apple Music card

    @ViewBuilder
    private var appleMusicCard: some View {
        let isHovered = hovered == "__apple_music__"

        Button { onOpenAppleMusic() } label: {
            VStack(alignment: .leading, spacing: 14) {

                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 8) {
                        Image(systemName: "music.note.list")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(
                                LinearGradient(colors: [.pink, .purple],
                                               startPoint: .top, endPoint: .bottom)
                            )
                        Text("Apple Music")
                            .font(.system(size: 20, weight: .bold, design: .monospaced))
                            .foregroundStyle(.white)
                    }
                    Text("any song in your library")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.50))
                }

                Divider()
                    .overlay(Color.pink.opacity(0.4))

                Text("120 bpm · catalog search")
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.35))

                // Colour-wheel tile preview
                HStack(spacing: 8) {
                    ForEach(0..<8, id: \.self) { i in
                        VStack(spacing: 3) {
                            Circle()
                                .fill(Color(hue: Double(i) / 8.0, saturation: 0.80, brightness: 1.0))
                                .frame(width: 7, height: 7)
                                .shadow(color: Color(hue: Double(i) / 8.0, saturation: 0.8,
                                                     brightness: 1.0).opacity(0.8), radius: 3)
                            Text("?")
                                .font(.system(size: 7, design: .monospaced))
                                .foregroundStyle(.white.opacity(0.40))
                        }
                    }
                }

                Spacer()

                Text(isHovered ? "▶  browse" : "click to browse")
                    .font(.system(size: 12, weight: .semibold, design: .monospaced))
                    .foregroundStyle(isHovered ? Color.pink : .white.opacity(0.45))
            }
            .padding(22)
            .frame(width: 210, height: 240)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(.white.opacity(isHovered ? 0.06 : 0.03))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(
                        LinearGradient(
                            colors: [
                                .pink.opacity(isHovered ? 0.70 : 0.25),
                                .purple.opacity(isHovered ? 0.70 : 0.25)
                            ],
                            startPoint: .topLeading, endPoint: .bottomTrailing
                        ),
                        lineWidth: 1.5
                    )
            )
            .shadow(color: .pink.opacity(isHovered ? 0.30 : 0.05), radius: 20)
            .scaleEffect(isHovered ? 1.03 : 1.0)
            .animation(.spring(duration: 0.18), value: isHovered)
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 ? "__apple_music__" : nil }
    }

    // MARK: - Helpers

    private func noteName(midi: UInt8) -> String {
        let names = ["C","C#","D","D#","E","F","F#","G","G#","A","A#","B"]
        let octave = Int(midi) / 12 - 1
        let name   = names[Int(midi) % 12]
        return "\(name)\(octave)"
    }
}
