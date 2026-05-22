//
//  TileSong.swift
//  MeteorShower / GameKit — universe-tune branch
//
//  Data model for a falling-tile song.  One NoteEvent = one tile.
//  Each TileSong carries its own lane→MIDI mapping and per-lane colours
//  so Experience and Für Elise can use completely different pitches and
//  visual identities.
//

import Foundation
import SwiftUI

struct NoteEvent: Identifiable {
    var id = UUID()
    let beat: Double
    let lane: Int
    let duration: Double  // beats — controls tile height
    var isGapFill: Bool = false  // true = promoted from bgNotes; not real musical data
}

/// A background note that plays automatically — not a tile, not interactive.
/// Carries the raw MIDI pitch so any note (bass, arpeggios below lane range) can play.
struct BgNote: Identifiable {
    var id = UUID()
    let beat: Double
    let midiNote: UInt8
    let duration: Double  // beats — controls sustain length
}

// Plain handle — no MusicKit import required here.
struct AppleMusicHandle {
    let musicItemID: String
    let title: String
    let artistName: String
    let duration: TimeInterval? // nil when unknown
    let tempo: Double?          // BPM from MusicKit extended attributes; nil = not in catalog
    let keySignature: String?   // e.g. "C", "F#m", "Bb Minor"; nil = not in catalog
}

struct TileSong {
    let title: String
    let composer: String
    let bpm: Double
    /// Tile events — only the main melody.  Each one spawns a falling tile.
    let events: [NoteEvent]
    /// Background notes — arpeggios and bass.  Auto-play; never become tiles.
    let bgNotes: [BgNote]

    /// MIDI note number per lane (8 values).
    let laneNotes: [UInt8]
    /// UI accent colour per lane (8 values).
    let laneColors: [Color]

    /// Non-nil when this song is backed by an Apple Music catalog track.
    var appleMusicHandle: AppleMusicHandle? = nil

    init(title: String, composer: String, bpm: Double,
         events: [NoteEvent], bgNotes: [BgNote] = [],
         laneNotes: [UInt8], laneColors: [Color],
         appleMusicHandle: AppleMusicHandle? = nil) {
        self.title            = title
        self.composer         = composer
        self.bpm              = bpm
        self.events           = events
        self.bgNotes          = bgNotes
        self.laneNotes        = laneNotes
        self.laneColors       = laneColors
        self.appleMusicHandle = appleMusicHandle
    }

    var beatDuration: Double { 60.0 / bpm }

    /// Seconds from beat-0 to the last note's end (used for loop boundary).
    var totalDuration: Double {
        guard let last = events.max(by: { $0.beat < $1.beat }) else { return 0 }
        return (last.beat + last.duration) * beatDuration + 1.0
    }

    // -------------------------------------------------------------------------
    // MARK: "Experience" — Ludovico Einaudi  (from "In a Time Lapse", 2013)
    //
    // Loaded from "Songs/Ludovico Einaudi - Experience.mid" at runtime via
    // MIDILoader.  Falls back to the hand-transcribed events if the bundle
    // resource is missing.
    //
    // Key: A major.  Lanes: A4(0) B4(1) C#5(2) D5(3) E5(4) F#5(5) G#5(6) A5(7)
    // Tempo: 72 BPM intro (beats 0–32) → 80 BPM main body (beats 32–418) →
    //        ritardando ending.  MIDILoader picks 80 BPM as the canonical tempo.
    // Full song: ~450 beats (≈5.8 min).  Loops on completion.
    // -------------------------------------------------------------------------
    static let experience: TileSong = {
        // A major scale A4→A5 — the 8 lanes
        let laneNotes: [UInt8] = [69, 71, 73, 74, 76, 78, 80, 81]
        //                         A4  B4  C#5 D5  E5  F#5 G#5 A5

        // Prefer MIDI file; fall back to hand-coded events if bundle load fails.
        // beatLimit 9999 = load the complete ~450-beat song.
        // MIDILoader separates long notes (melody tiles) from short notes (bg arpeggios + bass).
        let midi    = MIDILoader.load(resource: "Ludovico Einaudi - Experience",
                                      laneNotes: laneNotes,
                                      beatLimit: 9999)
        let events  = midi?.events  ?? Experience.fallback
        let bgNotes = midi?.bgNotes ?? []
        let bpm     = midi?.bpm     ?? 80.0

        return TileSong(
            title: "Experience",
            composer: "Ludovico Einaudi",
            bpm: bpm,
            events: events,
            bgNotes: bgNotes,
            laneNotes: laneNotes,
            laneColors: [
                Color(red: 1.00, green: 0.75, blue: 0.20),  // A4  — amber
                Color(red: 1.00, green: 0.95, blue: 0.35),  // B4  — yellow
                Color(red: 0.30, green: 1.00, blue: 0.65),  // C#5 — spring (primary melody)
                Color(red: 0.20, green: 0.80, blue: 1.00),  // D5  — sky-blue
                Color(red: 0.45, green: 0.55, blue: 1.00),  // E5  — periwinkle
                Color(red: 0.72, green: 0.25, blue: 1.00),  // F#5 — violet
                Color(red: 1.00, green: 0.28, blue: 0.65),  // G#5 — rose
                Color(red: 1.00, green: 1.00, blue: 1.00),  // A5  — white (octave peak)
            ]
        )
    }()

    // Hand-transcribed fallback extracted from the MIDI file (32-beat phrase)
    private enum Experience {
        static let fallback: [NoteEvent] = {
            var ev: [NoteEvent] = []
            func add(_ beat: Double, _ lane: Int, dur: Double = 1.0) {
                ev.append(NoteEvent(beat: beat, lane: lane, duration: dur))
            }
            // Core motif: C#5(2) C#5(2) D5(3) C#5(2) × 7 bars + ending
            add( 0, 2); add( 1, 2); add( 2, 3); add( 3, 2)
            add( 4, 2); add( 5, 2); add( 6, 3); add( 7, 2)
            add( 8, 2); add( 9, 2); add(10, 3); add(11, 2)
            add(12, 2); add(13, 1); add(14, 2); add(15, 3)  // B4 variation
            add(16, 2); add(17, 2); add(18, 3); add(19, 2)
            add(20, 2); add(21, 2); add(22, 3); add(23, 2)
            add(24, 2); add(25, 2); add(26, 3); add(27, 2)
            add(28, 2); add(29, 1); add(30, 0); add(31, 1)  // C#5 B4 A4 B4
            return ev
        }()
    }

    // -------------------------------------------------------------------------
    // MARK: "Für Elise" — Ludwig van Beethoven  (WoO 59, c. 1810)
    //
    // Loaded from "Ludwig van Beethoven - Fur Elise.mid" at runtime via MIDILoader.
    // Falls back to the hand-transcribed events if the bundle resource is missing.
    //
    // Key: A minor.  Lanes: G#4(0) A4(1) B4(2) C5(3) D5(4) D#5(5) E5(6) F5(7)
    // D#5 is included so the famous E–D#–E alternation can surface as separate
    // lane colours in the gap-fill pass.
    // Tempo: ~75 BPM with extensive rubato encoded as fine tempo changes.
    // Full song: ~188 beats (≈2.6 min).
    // -------------------------------------------------------------------------
    static let furElise: TileSong = {
        // G#4  A4   B4   C5   D5   D#5  E5   F5
        let laneNotes: [UInt8] = [68, 69, 71, 72, 74, 75, 76, 77]

        let midi    = MIDILoader.load(resource: "Ludwig van Beethoven - Fur Elise",
                                      laneNotes: laneNotes,
                                      beatLimit: 9999)
        let events  = midi?.events  ?? FurElise.fallback
        let bgNotes = midi?.bgNotes ?? []
        let bpm     = midi?.bpm     ?? 75.0

        return TileSong(
            title: "Für Elise",
            composer: "Ludwig van Beethoven",
            bpm: bpm,
            events: events,
            bgNotes: bgNotes,
            laneNotes: laneNotes,
            laneColors: [
                Color(red: 1.00, green: 0.55, blue: 0.05),  // G#4  — deep amber
                Color(red: 1.00, green: 0.75, blue: 0.10),  // A4   — warm gold
                Color(red: 0.55, green: 1.00, blue: 0.25),  // B4   — lime-green
                Color(red: 0.10, green: 0.90, blue: 0.75),  // C5   — spring-teal
                Color(red: 0.20, green: 0.70, blue: 1.00),  // D5   — sky-blue
                Color(red: 0.45, green: 0.45, blue: 1.00),  // D#5  — cornflower
                Color(red: 0.80, green: 0.20, blue: 1.00),  // E5   — violet (main melody)
                Color(red: 1.00, green: 0.22, blue: 0.50),  // F5   — rose
            ]
        )
    }()

    private enum FurElise {
        static let fallback: [NoteEvent] = {
            var ev: [NoteEvent] = []
            func add(_ beat: Double, _ lane: Int, dur: Double = 1.0) {
                ev.append(NoteEvent(beat: beat, lane: lane, duration: dur))
            }
            // Lanes: G#4(0) A4(1) B4(2) C5(3) D5(4) D#5(5) E5(6) F5(7)
            // Section A1: E–D#–E–D#–E–B–D–C (motif, top lane = E5=6)
            add(0, 6); add(0.5, 5); add(1, 6); add(1.5, 5)
            add(2, 6); add(2.5, 2); add(3, 4); add(3.5, 3)
            add(4, 1, dur: 1.5)   // A4 held
            // Section A2: A–E–A–C–E response
            add(6, 1); add(6.5, 2); add(7, 3); add(7.5, 4); add(8, 6)
            add(9, 1, dur: 1.5)   // A4 held
            // Section B: C–D–E–F ascending
            add(12, 3); add(12.5, 4); add(13, 6); add(13.5, 7)
            add(14, 1); add(15, 1, dur: 1.5)
            add(16.5, 7); add(17, 6); add(17.5, 4); add(18, 3)
            // Section A3: reprise
            add(20, 6); add(20.5, 5); add(21, 6); add(21.5, 5)
            add(22, 6); add(22.5, 2); add(23, 4); add(23.5, 3)
            add(24, 1, dur: 2.0)
            return ev.sorted { $0.beat < $1.beat }
        }()
    }
}
