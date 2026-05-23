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

    // -------------------------------------------------------------------------
    // MARK: "Eine Kleine Nachtmusik" — Wolfgang Amadeus Mozart  (K. 525, 1787)
    //
    // Loaded from "Wolfgang Amadeus Mozart - Eine Kleine Nachtmusik 2.mid" at
    // runtime via MIDILoader.  Falls back to a hand-transcribed opening theme.
    //
    // Key: G major.  Lanes: G4(0) A4(1) B4(2) C5(3) D5(4) E5(5) F#5(6) G5(7)
    // Tempo: 134 BPM (Allegro).  Full song: ~775 beats (≈5.8 min).
    // -------------------------------------------------------------------------
    static let eineKleine: TileSong = {
        let laneNotes: [UInt8] = [67, 69, 71, 72, 74, 76, 78, 79]
        //                         G4  A4  B4  C5  D5  E5  F#5 G5

        let midi    = MIDILoader.load(resource: "Wolfgang Amadeus Mozart - Eine Kleine Nachtmusik 2",
                                      laneNotes: laneNotes,
                                      beatLimit: 9999)
        let events  = midi?.events  ?? EineKleine.fallback
        let bgNotes = midi?.bgNotes ?? []
        let bpm     = midi?.bpm     ?? 134.0

        return TileSong(
            title: "Eine Kleine Nachtmusik",
            composer: "Wolfgang Amadeus Mozart",
            bpm: bpm,
            events: events,
            bgNotes: bgNotes,
            laneNotes: laneNotes,
            laneColors: [
                Color(red: 0.10, green: 0.85, blue: 0.45),  // G4  — emerald
                Color(red: 0.05, green: 0.75, blue: 0.85),  // A4  — teal
                Color(red: 0.20, green: 0.60, blue: 1.00),  // B4  — sky-blue
                Color(red: 0.40, green: 0.45, blue: 1.00),  // C5  — cornflower
                Color(red: 0.55, green: 0.30, blue: 1.00),  // D5  — periwinkle (primary)
                Color(red: 0.75, green: 0.18, blue: 1.00),  // E5  — violet
                Color(red: 0.92, green: 0.12, blue: 0.75),  // F#5 — purple-rose
                Color(red: 1.00, green: 1.00, blue: 1.00),  // G5  — white (octave peak)
            ]
        )
    }()

    // -------------------------------------------------------------------------
    // MARK: "Carmen Prelude" — Georges Bizet  (1875)
    //
    // Loaded from "Georges Bizet - Carmen Prelude.mid" at runtime via MIDILoader.
    // Falls back to a hand-transcribed opening march if the bundle resource
    // is missing.
    //
    // Key: A major.  Lanes: A4(0) B4(1) C#5(2) D5(3) E5(4) F#5(5) G#5(6) A5(7)
    // Tempo: 90 BPM (main body after the 115-BPM intro).
    // Full song: ~352 beats (≈3.9 min).
    //
    // The MIDI is a 28-track orchestral arrangement.  The opening march
    // features rapid repeated A5 eighth-notes (gap-fill tiles give one tile
    // per beat), then the main theme enters with longer held melody notes.
    // -------------------------------------------------------------------------
    static let carmen: TileSong = {
        let laneNotes: [UInt8] = [69, 71, 73, 74, 76, 78, 80, 81]
        //                         A4  B4  C#5 D5  E5  F#5 G#5 A5

        let midi    = MIDILoader.load(resource: "Georges Bizet - Carmen Prelude",
                                      laneNotes: laneNotes,
                                      beatLimit: 9999)
        let events  = midi?.events  ?? Carmen.fallback
        let bgNotes = midi?.bgNotes ?? []
        let bpm     = midi?.bpm     ?? 90.0

        return TileSong(
            title: "Carmen Prelude",
            composer: "Georges Bizet",
            bpm: bpm,
            events: events,
            bgNotes: bgNotes,
            laneNotes: laneNotes,
            laneColors: [
                Color(red: 0.85, green: 0.05, blue: 0.10),  // A4  — crimson
                Color(red: 1.00, green: 0.22, blue: 0.10),  // B4  — scarlet
                Color(red: 1.00, green: 0.48, blue: 0.05),  // C#5 — burnt orange
                Color(red: 1.00, green: 0.72, blue: 0.05),  // D5  — amber gold
                Color(red: 0.95, green: 0.95, blue: 0.10),  // E5  — bright gold
                Color(red: 0.45, green: 0.90, blue: 0.25),  // F#5 — lime
                Color(red: 1.00, green: 0.35, blue: 0.70),  // G#5 — rose pink
                Color(red: 1.00, green: 1.00, blue: 1.00),  // A5  — white (octave peak)
            ]
        )
    }()

    // -------------------------------------------------------------------------
    // MARK: "Bolero" — Maurice Ravel  (1928)
    //
    // Loaded from "Ravel - Bolero.mid" at runtime via MIDILoader.
    // Falls back to a hand-transcribed opening of Theme A.
    //
    // Key: C major (melody centred on G4).
    // Lanes: G4(0) A4(1) B4(2) C5(3) D5(4) E5(5) F5(6) G5(7)
    // Tempo: 72 BPM constant (single tempo throughout the entire piece).
    // Full song: ~1020 beats (≈14.2 min).
    //
    // G4(67) is the most frequent note (4626×) — the repeated melody tone
    // of Theme A becomes gap-fill tiles that give the player the Bolero pulse.
    // Sustained melody entrances (C5, D5, …) become real tile events.
    // -------------------------------------------------------------------------
    static let bolero: TileSong = {
        let laneNotes: [UInt8] = [67, 69, 71, 72, 74, 76, 77, 79]
        //                         G4  A4  B4  C5  D5  E5  F5  G5

        let midi    = MIDILoader.load(resource: "Ravel - Bolero",
                                      laneNotes: laneNotes,
                                      beatLimit: 9999)
        let events  = midi?.events  ?? Bolero.fallback
        let bgNotes = midi?.bgNotes ?? []
        let bpm     = midi?.bpm     ?? 72.0

        return TileSong(
            title: "Bolero",
            composer: "Maurice Ravel",
            bpm: bpm,
            events: events,
            bgNotes: bgNotes,
            laneNotes: laneNotes,
            laneColors: [
                Color(red: 0.10, green: 0.20, blue: 0.90),  // G4  — midnight blue
                Color(red: 0.15, green: 0.45, blue: 1.00),  // A4  — royal blue
                Color(red: 0.45, green: 0.28, blue: 1.00),  // B4  — blue-violet
                Color(red: 0.65, green: 0.12, blue: 1.00),  // C5  — violet (melody enters)
                Color(red: 0.88, green: 0.10, blue: 0.88),  // D5  — magenta
                Color(red: 1.00, green: 0.15, blue: 0.52),  // E5  — deep rose
                Color(red: 1.00, green: 0.35, blue: 0.12),  // F5  — hot coral
                Color(red: 1.00, green: 0.60, blue: 0.05),  // G5  — fiery orange (climax)
            ]
        )
    }()

    // -------------------------------------------------------------------------
    // MARK: "In the Hall of the Mountain King" — Edvard Grieg  (Op. 46, 1876)
    //
    // Loaded from "Peer Gynt Suite - In the hall of the Mountain King.mid".
    // Falls back to a hand-transcribed opening of the creeping theme.
    //
    // Key: B minor.  Lanes: B2(0) C#3(1) D3(2) E3(3) F#3(4) G3(5) A3(6) B3(7)
    // Tempo: accelerates 138 → 260+ BPM (dominant = 260 BPM, the frantic finale).
    // Full song: ~350 canonical beats (≈1.4 min).
    //
    // MIDILoader normalises all timing to the dominant 260 BPM so the game tile
    // speed stays constant while the real music accelerates beneath it — the
    // density of gap-fill tiles naturally increases as the tempo climbs.
    // -------------------------------------------------------------------------
    static let mountainKing: TileSong = {
        let laneNotes: [UInt8] = [47, 49, 50, 52, 54, 55, 57, 59]
        //                         B2  C#3 D3  E3  F#3 G3  A3  B3

        // tileThreshold 0.20: the Mountain King theme is entirely eighth/sixteenth
        // notes (~0.25 beats at 142 BPM).  The default 0.5 threshold would put the
        // whole melody into bgNotes and gap-fill would pick wrong notes.
        let midi    = MIDILoader.load(resource: "Peer Gynt Suite - In the hall of the Mountain King",
                                      laneNotes: laneNotes,
                                      beatLimit: 9999,
                                      tileThreshold: 0.20)
        let events  = midi?.events  ?? MountainKing.fallback
        let bgNotes = midi?.bgNotes ?? []
        let bpm     = midi?.bpm     ?? 260.0

        return TileSong(
            title: "In the Hall of the Mountain King",
            composer: "Edvard Grieg",
            bpm: bpm,
            events: events,
            bgNotes: bgNotes,
            laneNotes: laneNotes,
            laneColors: [
                Color(red: 0.05, green: 0.38, blue: 0.18),  // B2  — dark forest green
                Color(red: 0.05, green: 0.52, blue: 0.42),  // C#3 — deep teal
                Color(red: 0.05, green: 0.65, blue: 0.68),  // D3  — dark cyan
                Color(red: 0.10, green: 0.52, blue: 1.00),  // E3  — electric blue
                Color(red: 0.45, green: 0.28, blue: 1.00),  // F#3 — blue-violet
                Color(red: 0.75, green: 0.12, blue: 0.95),  // G3  — purple
                Color(red: 1.00, green: 0.22, blue: 0.52),  // A3  — hot pink
                Color(red: 1.00, green: 0.92, blue: 0.08),  // B3  — panic yellow (climax)
            ]
        )
    }()

    // -------------------------------------------------------------------------
    // MARK: "William Tell Overture" — Gioachino Rossini  (1829)
    //
    // Loaded from "Rossini - Wilhelm-Tell-(Ouverture).mid" at runtime.
    // Falls back to a hand-transcribed opening of the famous Finale gallop.
    //
    // Key: C major (as encoded in MIDI).
    // Lanes: F4(0) G4(1) A4(2) C5(3) E5(4) F5(5) G5(6) A5(7)
    // Tempo: 148 BPM (single tempo throughout).
    // Full song: ~212 beats (≈1.43 min).
    //
    // The famous gallop motif is: C5–A4–F4–A4–C5–A4–C5–F5 (eighth notes).
    // All melody notes are ~0.25 beats, so tileThreshold 0.20 is required.
    // The da-da pickup 32nd notes (~0.1 beats) stay in bgNotes and add the
    // gallop rhythm without becoming tiles.
    // -------------------------------------------------------------------------
    static let williamTell: TileSong = {
        let laneNotes: [UInt8] = [65, 67, 69, 72, 76, 77, 79, 81]
        //                         F4  G4  A4  C5  E5  F5  G5  A5

        // tileThreshold 0.20: melody eighth notes are ~0.25 beats at 148 BPM.
        // The very short da-da pickup 32nd notes (~0.10 beats) remain in bgNotes.
        let midi    = MIDILoader.load(resource: "Rossini - Wilhelm-Tell-(Ouverture)",
                                      laneNotes: laneNotes,
                                      beatLimit: 9999,
                                      tileThreshold: 0.20)
        let events  = midi?.events  ?? WilliamTell.fallback
        let bgNotes = midi?.bgNotes ?? []
        let bpm     = midi?.bpm     ?? 148.0

        return TileSong(
            title: "William Tell Overture",
            composer: "Gioachino Rossini",
            bpm: bpm,
            events: events,
            bgNotes: bgNotes,
            laneNotes: laneNotes,
            laneColors: [
                Color(red: 0.85, green: 0.08, blue: 0.08),  // F4  — deep crimson
                Color(red: 1.00, green: 0.28, blue: 0.05),  // G4  — scarlet
                Color(red: 1.00, green: 0.55, blue: 0.05),  // A4  — flame orange
                Color(red: 1.00, green: 0.80, blue: 0.05),  // C5  — amber gold (tonic)
                Color(red: 0.75, green: 0.95, blue: 0.10),  // E5  — yellow-green
                Color(red: 0.35, green: 1.00, blue: 0.20),  // F5  — lime (2nd key note)
                Color(red: 0.20, green: 0.80, blue: 1.00),  // G5  — sky blue
                Color(red: 1.00, green: 1.00, blue: 1.00),  // A5  — white (triumph)
            ]
        )
    }()

    private enum WilliamTell {
        static let fallback: [NoteEvent] = {
            var ev: [NoteEvent] = []
            func add(_ beat: Double, _ lane: Int, dur: Double = 0.25) {
                ev.append(NoteEvent(beat: beat, lane: lane, duration: dur))
            }
            // Lanes: F4(0) G4(1) A4(2) C5(3) E5(4) F5(5) G5(6) A5(7)
            // Gallop intro — C5 held DUM, then da-da pickups before each beat
            add( 4.0, 3, dur: 1.0)   // C5 downbeat
            add( 5.5, 3); add( 5.75, 3)  // da-da pickup
            add( 6.0, 3, dur: 1.0)   // C5 downbeat
            add( 7.5, 3); add( 7.75, 3)
            // Famous 8-note motif: C–A–F–A–C–A–C–F  (every 0.5 beats)
            add( 8.0, 3); add( 8.5, 2); add( 9.0, 0); add( 9.5, 2)
            add(10.0, 3); add(10.5, 2); add(11.0, 3); add(11.5, 5)
            // Second run of motif
            add(12.0, 3); add(12.5, 2); add(13.0, 0); add(13.5, 2)
            add(14.0, 3); add(14.5, 2); add(15.0, 3); add(15.5, 5)
            // Resolution: C5 long, then transition
            add(16.0, 3, dur: 1.0)
            add(17.5, 3); add(17.75, 3)
            add(18.0, 3, dur: 1.0)
            // High phrase: A5–G5–F5–E5–F5
            add(20.0, 1); add(20.5, 3)  // G4–C5 chord hits
            add(24.0, 3, dur: 1.5); add(24.0, 1, dur: 1.5)
            add(26.0, 3); add(26.0, 1)
            // Climax run: C–F–A–C(high)–F5–A5
            add(28.0, 3); add(28.5, 3); add(29.0, 3)
            add(30.0, 0); add(30.5, 1); add(31.0, 2)
            add(31.5, 3); add(32.0, 5, dur: 1.5)
            return ev.sorted { $0.beat < $1.beat }
        }()
    }

    private enum MountainKing {
        static let fallback: [NoteEvent] = {
            var ev: [NoteEvent] = []
            func add(_ beat: Double, _ lane: Int, dur: Double = 0.5) {
                ev.append(NoteEvent(beat: beat, lane: lane, duration: dur))
            }
            // Lanes: B2(0) C#3(1) D3(2) E3(3) F#3(4) G3(5) A3(6) B3(7)
            // Theme: B–D–E–F# | D–E–C#–E  (×2, then ascending)
            add( 0, 0); add( 0.5, 2); add( 1, 3); add( 1.5, 4)
            add( 2, 2); add( 2.5, 3); add( 3, 1); add( 3.5, 3)
            add( 4, 0); add( 4.5, 2); add( 5, 3); add( 5.5, 4)
            add( 6, 2); add( 6.5, 3); add( 7, 1); add( 7.5, 3)
            // Rising phrase
            add( 8, 0, dur: 1.0)
            add( 9, 2); add( 9.5, 3); add(10, 4); add(10.5, 5)
            add(11, 4); add(11.5, 3); add(12, 2); add(12.5, 1)
            add(13, 0, dur: 1.0)
            // Higher ascent
            add(14, 2); add(14.5, 3); add(15, 4); add(15.5, 6)
            add(16, 4); add(16.5, 3); add(17, 2); add(17.5, 1)
            add(18, 0, dur: 1.0)
            // Climax — B3
            add(20, 7, dur: 2.0)
            return ev.sorted { $0.beat < $1.beat }
        }()
    }

    private enum Bolero {
        static let fallback: [NoteEvent] = {
            var ev: [NoteEvent] = []
            func add(_ beat: Double, _ lane: Int, dur: Double = 0.5) {
                ev.append(NoteEvent(beat: beat, lane: lane, duration: dur))
            }
            // Lanes: G4(0) A4(1) B4(2) C5(3) D5(4) E5(5) F5(6) G5(7)
            // Intro — repeating G4 pulse (snare + bass), 3/4 at 72 BPM
            add( 0, 0); add( 1, 0)
            add( 3, 0); add( 4, 0)
            // Theme A melody entrance (simplified)
            add( 6, 3, dur: 1.5)                                // C5 held
            add( 7.5, 4, dur: 0.5)                              // D5
            add( 8, 5); add( 8.5, 6); add( 9, 5)               // E5 F5 E5
            add( 9.5, 4); add(10, 3); add(10.5, 4)             // D5 C5 D5
            add(11, 5, dur: 1.5)                                // E5 held
            add(12.5, 3)                                        // C5
            add(13, 0, dur: 1.0)                                // G4
            add(14, 0); add(15, 3, dur: 1.5)                   // G4, C5
            add(16.5, 4); add(17, 5); add(17.5, 6); add(18, 5) // D5 E5 F5 E5
            add(18.5, 4); add(19, 3, dur: 1.0)                 // D5 C5
            add(20, 0, dur: 1.0)                                // G4
            add(21, 3, dur: 2.0)                                // C5 held
            return ev.sorted { $0.beat < $1.beat }
        }()
    }

    private enum Carmen {
        static let fallback: [NoteEvent] = {
            var ev: [NoteEvent] = []
            func add(_ beat: Double, _ lane: Int, dur: Double = 0.5) {
                ev.append(NoteEvent(beat: beat, lane: lane, duration: dur))
            }
            // Lanes: A4(0) B4(1) C#5(2) D5(3) E5(4) F#5(5) G#5(6) A5(7)
            // March intro: repeated A5 eighth notes
            add( 0, 7); add( 0.5, 7); add( 1, 7); add( 1.5, 7)
            add( 2, 7); add( 2.5, 7); add( 3, 7); add( 3.5, 7)
            add( 4, 7); add( 4.5, 7); add( 5, 7); add( 5.5, 6)  // G#5
            add( 6, 7); add( 6.5, 7); add( 7, 6); add( 7.5, 7)
            // Melody entrance: B4 held, then descent
            add( 8, 1, dur: 1.5)                                  // B4
            add( 9, 6, dur: 0.5); add( 9.5, 7)                   // G#5 A5
            add(10, 3, dur: 1.0)                                   // D5
            add(11, 7); add(11.5, 4)                              // A5 E5
            add(12, 2, dur: 2.0)                                   // C#5
            add(14, 7); add(14.5, 7); add(15, 7); add(15.5, 7)
            return ev.sorted { $0.beat < $1.beat }
        }()
    }

    private enum EineKleine {
        static let fallback: [NoteEvent] = {
            var ev: [NoteEvent] = []
            func add(_ beat: Double, _ lane: Int, dur: Double = 0.5) {
                ev.append(NoteEvent(beat: beat, lane: lane, duration: dur))
            }
            // Lanes: G4(0) A4(1) B4(2) C5(3) D5(4) E5(5) F#5(6) G5(7)
            // Phrase 1: G–G–D–D–E–E–D | B–B–C–C–B–A–G
            add( 0, 0); add( 0.5, 0); add( 1, 4); add( 1.5, 4)
            add( 2, 5); add( 2.5, 5); add( 3, 4, dur: 1.0)
            add( 4, 2); add( 4.5, 2); add( 5, 3); add( 5.5, 3)
            add( 6, 2); add( 6.5, 1); add( 7, 0, dur: 1.0)
            // Phrase 2: E–E–F#–F#–G–G | F#–E–D–C–B–A–G
            add( 8, 5); add( 8.5, 5); add( 9, 6); add( 9.5, 6)
            add(10, 7); add(10.5, 7); add(11, 6); add(11.5, 5)
            add(12, 4); add(12.5, 3); add(13, 2); add(13.5, 1)
            add(14, 0, dur: 2.0)
            // Reprise Phrase 1
            add(16, 0); add(16.5, 0); add(17, 4); add(17.5, 4)
            add(18, 5); add(18.5, 5); add(19, 4, dur: 1.0)
            add(20, 2); add(20.5, 2); add(21, 3); add(21.5, 3)
            add(22, 2); add(22.5, 1); add(23, 0, dur: 2.0)
            return ev.sorted { $0.beat < $1.beat }
        }()
    }
}
