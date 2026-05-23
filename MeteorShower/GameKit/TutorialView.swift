//
//  TutorialView.swift
//  MeteorShower / GameKit — universe-tune branch
//
//  Full-screen tutorial shown before the song picker on first launch
//  (and any time the user wants to see it again).  Explains the body-
//  movement tile mechanic with a live animated lane preview.
//

import SwiftUI
import Combine

struct TutorialView: View {
    let onContinue: () -> Void

    // Animated tile position: 0 (top) → 1 (bottom), loops every 2 s
    @State private var tileY: Double = 0.0
    @State private var activeLane: Int = 2
    private let timer = Timer.publish(every: 1.0 / 60.0, on: .main,
                                       in: .common).autoconnect()

    // Lane colours sampled from Experience palette for the demo
    private let demoColors: [Color] = [
        Color(red: 1.00, green: 0.75, blue: 0.20),
        Color(red: 1.00, green: 0.95, blue: 0.35),
        Color(red: 0.30, green: 1.00, blue: 0.65),
        Color(red: 0.20, green: 0.80, blue: 1.00),
        Color(red: 0.45, green: 0.55, blue: 1.00),
        Color(red: 0.72, green: 0.25, blue: 1.00),
        Color(red: 1.00, green: 0.28, blue: 0.65),
        Color(red: 1.00, green: 1.00, blue: 1.00),
    ]

    var body: some View {
        ZStack {
            Color.black.opacity(0.88)
                .ignoresSafeArea()

            VStack(spacing: 0) {
                // ── Header ──────────────────────────────────────────────
                VStack(spacing: 6) {
                    Text("METEOR SHOWER")
                        .font(.system(size: 28, weight: .black, design: .monospaced))
                        .foregroundStyle(
                            LinearGradient(
                                colors: [.orange, .yellow, .white],
                                startPoint: .leading, endPoint: .trailing
                            )
                        )
                        .shadow(color: .orange.opacity(0.7), radius: 12)
                    Text("how to play")
                        .font(.system(size: 11, weight: .medium, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.35))
                        .tracking(5)
                }
                .padding(.top, 32)
                .padding(.bottom, 24)

                // ── Live lane preview ────────────────────────────────────
                lanePreview
                    .frame(height: 130)
                    .padding(.horizontal, 48)
                    .padding(.bottom, 28)

                // ── Step cards ───────────────────────────────────────────
                HStack(alignment: .top, spacing: 16) {
                    stepCard(
                        icon: "camera.fill",
                        color: .cyan,
                        title: "stand in view",
                        body: "Position yourself so the camera can see your full body — arms and all."
                    )
                    stepCard(
                        icon: "arrow.down",
                        color: .yellow,
                        title: "tiles fall",
                        body: "8 coloured lanes of tiles fall from the top. Each lane is a different musical note."
                    )
                    stepCard(
                        icon: "figure.wave",
                        color: .orange,
                        title: "hit the glow line",
                        body: "Move your hands, arms, or head to intercept tiles as they reach the bright zone."
                    )
                    stepCard(
                        icon: "sparkles",
                        color: .pink,
                        title: "build combos",
                        body: "Hit consecutive tiles to multiply your score. Miss one and the combo resets."
                    )
                }
                .padding(.horizontal, 40)

                Spacer()

                // ── CTA ──────────────────────────────────────────────────
                VStack(spacing: 10) {
                    Button(action: onContinue) {
                        HStack(spacing: 10) {
                            Image(systemName: "music.note")
                            Text("got it — choose a song")
                                .font(.system(size: 15, weight: .bold, design: .monospaced))
                        }
                        .padding(.horizontal, 32)
                        .padding(.vertical, 12)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.indigo)
                    .controlSize(.large)
                    .shadow(color: .indigo.opacity(0.5), radius: 16)

                    Text("use your whole body · no controllers needed")
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.22))
                        .italic()
                    Text("press H to configure visuals and settings")
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.18))
                        .italic()
                }
                .padding(.bottom, 36)
            }
        }
        .onReceive(timer) { _ in
            tileY += 0.008
            if tileY > 1.1 {
                tileY = -0.1
                activeLane = Int.random(in: 0..<8)
            }
        }
    }

    // MARK: - Animated lane preview

    @ViewBuilder
    private var lanePreview: some View {
        GeometryReader { geo in
            let laneW = geo.size.width / 8.0
            let hitY  = geo.size.height * 0.72
            let tileH: CGFloat = 22

            ZStack {
                // Lane tint strips
                HStack(spacing: 0) {
                    ForEach(0..<8, id: \.self) { i in
                        Rectangle()
                            .fill(demoColors[i].opacity(0.07))
                            .frame(width: laneW)
                    }
                }

                // Lane dividers
                ForEach(1..<8, id: \.self) { i in
                    let x = laneW * CGFloat(i)
                    Path { p in
                        p.move(to:    CGPoint(x: x, y: 0))
                        p.addLine(to: CGPoint(x: x, y: geo.size.height))
                    }
                    .stroke(Color.white.opacity(0.12), lineWidth: 1)
                }

                // Hit zone glow line
                Path { p in
                    p.move(to:    CGPoint(x: 0,              y: hitY))
                    p.addLine(to: CGPoint(x: geo.size.width, y: hitY))
                }
                .stroke(Color.white.opacity(0.08), lineWidth: 8)
                .blur(radius: 4)
                Path { p in
                    p.move(to:    CGPoint(x: 0,              y: hitY))
                    p.addLine(to: CGPoint(x: geo.size.width, y: hitY))
                }
                .stroke(Color.white.opacity(0.30), lineWidth: 1)

                // Falling tile
                let tileTop = CGFloat(tileY) * geo.size.height
                let color   = demoColors[activeLane]
                let tileX   = laneW * CGFloat(activeLane) + 3

                // Glow
                RoundedRectangle(cornerRadius: 4)
                    .fill(color.opacity(0.25))
                    .frame(width: laneW - 6, height: tileH + 8)
                    .blur(radius: 6)
                    .position(x: tileX + (laneW - 6) / 2,
                              y: tileTop + tileH / 2)

                // Body
                RoundedRectangle(cornerRadius: 4)
                    .fill(color.opacity(0.35))
                    .overlay(
                        RoundedRectangle(cornerRadius: 4)
                            .stroke(color.opacity(0.90), lineWidth: 1.5)
                    )
                    .frame(width: laneW - 6, height: tileH)
                    .position(x: tileX + (laneW - 6) / 2, y: tileTop + tileH / 2)

                // Hit flash when tile crosses the zone
                if abs(tileTop - (hitY - tileH / 2)) < 8 {
                    Circle()
                        .fill(color.opacity(0.6))
                        .frame(width: laneW * 1.2, height: laneW * 1.2)
                        .blur(radius: 8)
                        .position(x: laneW * CGFloat(activeLane) + laneW / 2, y: hitY)
                }

                // "↕ body zone" label below hit line
                Text("← hit zone →")
                    .font(.system(size: 8, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.22))
                    .position(x: geo.size.width / 2, y: hitY + 12)
            }
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(Color.white.opacity(0.10), lineWidth: 1)
            )
        }
    }

    // MARK: - Step card

    @ViewBuilder
    private func stepCard(icon: String, color: Color, title: String, body: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(color)
                    .frame(width: 20)
                Text(title)
                    .font(.system(size: 12, weight: .bold, design: .monospaced))
                    .foregroundStyle(.white)
            }

            Text(body)
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(.white.opacity(0.55))
                .fixedSize(horizontal: false, vertical: true)
                .lineSpacing(3)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(color.opacity(0.05))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(color.opacity(0.22), lineWidth: 1)
        )
    }
}
