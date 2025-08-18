import SwiftUI

fileprivate struct Wedge: Shape {
    let start: Angle
    let end: Angle
    func path(in rect: CGRect) -> Path {
        let c = CGPoint(x: rect.midX, y: rect.midY)
        let r = min(rect.width, rect.height) / 2
        var p = Path()
        p.move(to: c)
        p.addArc(center: c, radius: r, startAngle: start, endAngle: end, clockwise: false)
        p.closeSubpath()
        return p
    }
}

fileprivate struct Triangle: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.midX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        p.closeSubpath()
        return p
    }
}

/// How labels are oriented inside each slice.
public enum WheelLabelStyle { case radial, horizontal }

public struct WheelView: View {
    let items: [String]
    let rotation: Double        // wheel rotation in degrees
    let highlightIndex: Int?
    var labelStyle: WheelLabelStyle = .horizontal   // default to horizontal-in-wedge

    private let palette: [Color] = [.pink, .orange, .yellow, .green, .mint, .teal, .blue, .indigo, .purple]

    public init(
        items: [String],
        rotation: Double,
        highlightIndex: Int?,
        labelStyle: WheelLabelStyle = .horizontal
    ) {
        self.items = items
        self.rotation = rotation
        self.highlightIndex = highlightIndex
        self.labelStyle = labelStyle
    }

    public var body: some View {
        GeometryReader { geo in
            let size   = min(geo.size.width, geo.size.height)
            let angle  = 360.0 / Double(max(items.count, 1))
            let radius = size / 2

            ZStack {
                // Segments
                ForEach(items.indices, id: \.self) { i in
                    let start = -90.0 + (Double(i) * angle)
                    let end   = start + angle

                    Wedge(start: .degrees(start), end: .degrees(end))
                        .fill(palette[i % palette.count].opacity(
                            (highlightIndex == i) ? 0.95 : 0.75
                        ))
                        .overlay(
                            Wedge(start: .degrees(start), end: .degrees(end))
                                .stroke(Color.primary.opacity(0.25), lineWidth: 1)
                        )
                }

                // Labels
                ForEach(items.indices, id: \.self) { i in
                    let mid = -90.0 + (Double(i) + 0.5) * angle

                    // Width available along the chord at this radius; keep some margin.
                    let labelWidth = radius * 0.9

                    Group {
                        Text(items[i])
                            .font(.system(size: max(12, size * 0.045), weight: .semibold))
                            .foregroundStyle(.primary)
                            .multilineTextAlignment(.center)
                            .lineLimit(2)
                            .minimumScaleFactor(0.6)
                            .frame(width: labelWidth, alignment: .center)
                    }
                    .position(x: geo.size.width/2, y: geo.size.height/2)
                    // rotate to the wedge mid
                    .rotationEffect(.degrees(mid))
                    // push outward; a bit less so it doesn’t hit the pointer
                    .offset(x: 0, y: -radius * 0.30)
                    // orientation mode:
                    .modifier(OrientationFix(midAngle: mid, mode: labelStyle))
                }
            }
            .rotationEffect(.degrees(rotation))     // spin whole wheel
            .frame(width: size, height: size)
            .overlay {
                // fixed pointer
                VStack(spacing: 4) {
                    Triangle().frame(width: 18, height: 12)
                    Capsule().frame(width: 3, height: 14)
                }
                .foregroundStyle(.red)
                .offset(y: -(radius) - 4)
            }
        }
        .aspectRatio(1, contentMode: .fit)
    }
}

// Applies an extra rotation so text appears horizontally in the wedge (but still spins with the wheel),
// or, if .radial, flips labels that would be upside-down for readability.
fileprivate struct OrientationFix: ViewModifier {
    let midAngle: Double
    let mode: WheelLabelStyle

    func body(content: Content) -> some View {
        switch mode {
        case .horizontal:
            // Keep text horizontal in its slice: cancel the wedge's local rotation.
            // It still spins with the wheel because this is relative to the wheel's ZStack.
            content.rotationEffect(.degrees(-midAngle))
        case .radial:
            // Text follows the radial; flip on the bottom half so it’s not upside-down.
            content.rotationEffect(.degrees((midAngle > 90 && midAngle < 270) ? 180 : 0))
        }
    }
}
