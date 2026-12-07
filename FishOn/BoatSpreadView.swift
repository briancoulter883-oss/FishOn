//
//  BoatSpreadView.swift
//  FishOn
//
//  Created by Brian Coulter on 11/11/26.
//

import SwiftUI
import Combine

struct RodPos {
    let id: String
    let label: String
    let side: String?
    let x: CGFloat   // 0..1 across the 250-wide zone
    let y: CGFloat   // 0..1 down the 200-tall zone
}

struct BoatSpreadView: View {
    @ObservedObject var fights: FightStore
    let onTap: (String) -> Void

    @State private var tick = Date()
    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    private let rods: [RodPos] = [
        RodPos(id: "rigger_port", label: "Rigger", side: "Port", x: 0.10, y: 0.22),
        RodPos(id: "rigger_stbd", label: "Rigger", side: "Stbd", x: 0.90, y: 0.22),
        RodPos(id: "planer_port", label: "Planer", side: "Port", x: 0.22, y: 0.55),
        RodPos(id: "planer_stbd", label: "Planer", side: "Stbd", x: 0.78, y: 0.55),
        RodPos(id: "shotgun",     label: "Shotgun", side: nil,   x: 0.50, y: 0.82)
    ]

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            ZStack {
                // Hull
                HullShape()
                    .fill(Color(red: 0.094, green: 0.373, blue: 0.647))
                    .overlay(HullShape().stroke(Color(red: 0.047, green: 0.267, blue: 0.486), lineWidth: 1.5))
                    .frame(width: w*0.34, height: h*0.95)

                // Center "FISH ON" label
                VStack(spacing: 2) {
                    Image(systemName: "fish.fill").font(.system(size: 22))
                    Text("FISH ON").font(.system(size: 11, weight: .heavy)).tracking(1)
                }
                .foregroundStyle(Color(red: 0.902, green: 0.945, blue: 0.984))
                .position(x: w*0.5, y: h*0.30)

                // Rod buttons
                ForEach(rods, id: \.id) { rod in
                    rodButton(rod)
                        .position(x: w*rod.x, y: h*rod.y)
                }
            }
        }
        .frame(height: 210)
        .onReceive(timer) { tick = $0 }
    }

    @ViewBuilder
    private func rodButton(_ rod: RodPos) -> some View {
        let fighting = fights.fight(for: rod.id) != nil
        Button { onTap(rod.id) } label: {
            VStack(spacing: 1) {
                Text(rod.label).font(.system(size: 9, weight: .bold)).textCase(.uppercase)
                if fighting, let f = fights.fight(for: rod.id) {
                    Text(fightTime(f.strikeTs)).font(.system(size: 10, weight: .bold))
                } else if let s = rod.side {
                    Text(s).font(.system(size: 8))
                }
            }
            .foregroundStyle(.white)
            .frame(width: 56, height: 56)
            .background(Circle().fill(fighting ? Color(red: 0.77, green: 0.19, blue: 0.19)
                                               : Color(red: 0.937, green: 0.624, blue: 0.153)))
            .overlay(Circle().stroke(fighting ? .white : Color(red: 0.878, green: 0.565, blue: 0.125), lineWidth: 2))
        }
        .buttonStyle(.plain)
    }

    private func fightTime(_ start: Date) -> String {
        let s = max(0, Int(tick.timeIntervalSince(start)))
        return s >= 60 ? "\(s/60):\(String(format: "%02d", s%60))" : "\(s)s"
    }
}

// Simple boat hull shape
struct HullShape: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        let w = r.width, h = r.height
        p.move(to: CGPoint(x: w*0.5, y: 0))
        p.addCurve(to: CGPoint(x: w, y: h*0.55),
                   control1: CGPoint(x: w*0.9, y: h*0.12), control2: CGPoint(x: w, y: h*0.3))
        p.addLine(to: CGPoint(x: w, y: h*0.9))
        p.addCurve(to: CGPoint(x: w*0.5, y: h),
                   control1: CGPoint(x: w, y: h*0.97), control2: CGPoint(x: w*0.75, y: h))
        p.addCurve(to: CGPoint(x: 0, y: h*0.9),
                   control1: CGPoint(x: w*0.25, y: h), control2: CGPoint(x: 0, y: h*0.97))
        p.addLine(to: CGPoint(x: 0, y: h*0.55))
        p.addCurve(to: CGPoint(x: w*0.5, y: 0),
                   control1: CGPoint(x: 0, y: h*0.3), control2: CGPoint(x: w*0.1, y: h*0.12))
        return p
    }
}
