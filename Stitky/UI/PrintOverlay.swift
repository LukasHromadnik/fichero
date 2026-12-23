import SwiftUI

/// Covers a History label while it prints: blue with a spinner, then green with a check mark
/// that draws itself. Appearing and disappearing is up to the caller (opacity transition).
struct PrintOverlay: View {
    let phase: QuickPrint.Phase
    let cornerRadius: CGFloat

    private static let green = Color(red: 0.12, green: 0.54, blue: 0.23)

    var body: some View {
        let done = phase == .done
        ZStack {
            RoundedRectangle(cornerRadius: cornerRadius).fill(Color.accentColor.opacity(0.9))
            RoundedRectangle(cornerRadius: cornerRadius).fill(Self.green.opacity(0.94))
                .opacity(done ? 1 : 0)
            SpinnerRing()
                .frame(width: 28, height: 28)
                .opacity(done ? 0 : 1)
            CheckMark()
                .trim(from: 0, to: done ? 1 : 0)
                .stroke(.white, style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round))
                .frame(width: 28, height: 20)
                .opacity(done ? 1 : 0)
                .animation(.easeOut(duration: 0.4).delay(0.15), value: done)
        }
        .animation(.easeInOut(duration: 0.4), value: done)
        // Fade as one layer, otherwise the blue shows through the green on the way out.
        .compositingGroup()
    }
}

private struct SpinnerRing: View {
    private static let period = 0.9

    var body: some View {
        TimelineView(.animation) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: Self.period)
            Circle()
                .trim(from: 0, to: 0.75)
                .stroke(.white, style: StrokeStyle(lineWidth: 3.5, lineCap: .round))
                .rotationEffect(.degrees(t / Self.period * 360))
        }
    }
}

private struct CheckMark: Shape {
    func path(in r: CGRect) -> Path {
        Path { p in
            p.move(to: CGPoint(x: r.minX, y: r.minY + r.height * 0.55))
            p.addLine(to: CGPoint(x: r.minX + r.width * 0.33, y: r.maxY))
            p.addLine(to: CGPoint(x: r.maxX, y: r.minY))
        }
    }
}

#Preview {
    VStack(spacing: 20) {
        PrintOverlay(phase: .printing, cornerRadius: 9).frame(width: 181, height: 85)
        PrintOverlay(phase: .done, cornerRadius: 9).frame(width: 181, height: 85)
    }
}
