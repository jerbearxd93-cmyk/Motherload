//
//  IntroView.swift
//  Motherload
//
//  The original's iris after New Game: the screen starts black and opens in a
//  round hole on the surface, ahead of the mother ship's fly-by.
//

import SwiftUI

/// A full-screen mask: everything outside the iris is painted over.
struct IrisCutout: Shape {
    /// 0 is completely covered, 1 is wide open past every corner.
    var progress: CGFloat

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let centre = CGPoint(x: rect.midX, y: rect.midY)
        let full = hypot(rect.width, rect.height) / 2 + 8
        let radius = max(0, full * progress)
        var path = Path(CGRect(x: rect.minX - 2, y: rect.minY - 2,
                               width: rect.width + 4, height: rect.height + 4))
        path.addEllipse(in: CGRect(x: centre.x - radius, y: centre.y - radius,
                                   width: radius * 2, height: radius * 2))
        return path
    }
}

/// The black screen over the start of a new game, with the iris opening out.
struct IntroIris: View {
    @State private var open: CGFloat = 0

    var body: some View {
        IrisCutout(progress: open)
            .fill(Color.black, style: FillStyle(eoFill: true))
            .ignoresSafeArea()
            .allowsHitTesting(false)
            .onAppear {
                withAnimation(.easeOut(duration: 0.38)) { open = 1 }
            }
    }
}
