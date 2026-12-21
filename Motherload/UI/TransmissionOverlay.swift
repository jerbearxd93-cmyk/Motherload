//
//  TransmissionOverlay.swift
//  Motherload
//
//  The original's hand-held intercom: Mr. Natas or a miner comes in on the
//  radio's screen when the miner reaches a new depth band.
//

import SwiftUI

struct TransmissionOverlay: View {
    let message: String
    var speaker: String = "Mr. Natas"
    /// Bundled picture of the speaker, from the original game.
    var picture: String? = "dialog_natas"
    let onContinue: () -> Void

    @State private var shown = false

    var body: some View {
        ZStack {
            Color.black.opacity(0.55)
                .ignoresSafeArea()
            Group {
                if let device = PixelArtFactory.bundledImage("dialog_frame_0") {
                    IntercomRadio(device: device, text: transcript, picture: picture,
                                  onClose: onContinue)
                } else {
                    TerminalCard(text: transcript, onClose: onContinue)
                }
            }
            .scaleEffect(shown ? 1 : 0.62)
            .opacity(shown ? 1 : 0)
        }
        .onAppear {
            withAnimation(.spring(response: 0.34, dampingFraction: 0.66)) { shown = true }
        }
    }

    /// The message worded as the original's intercom prints it.
    private var transcript: String {
        "** Transmission Received **\n'\(speaker)'\n\n\(message)\n\n** Transmission Terminated **"
    }
}

/// The original's radio: the message prints in green on the big screen, the
/// speaker's portrait shows on the small one, and tapping the radio closes it.
private struct IntercomRadio: View {
    let device: UIImage
    let text: String
    let picture: String?
    let onClose: () -> Void

    /// The screens inside the 540×301 radio art, in its own pixels.
    private static let art = CGSize(width: 540, height: 301)
    /// The green message screen and its flat inner glass where the text goes.
    private static let messageGlass = CGRect(x: 57, y: 116, width: 237, height: 107)
    /// The green portrait screen and the flat inner glass for the face.
    private static let portraitGlass = CGRect(x: 421, y: 115, width: 83, height: 92)

    var body: some View {
        GeometryReader { geo in
            let width = min(geo.size.width - 28, 540)
            let height = width * Self.art.height / Self.art.width
            let scale = width / Self.art.width

            ZStack(alignment: .topLeading) {
                Image(uiImage: device)
                    .resizable()
                    .interpolation(.none)
                    .frame(width: width, height: height)

                if let frame = PixelArtFactory.bundledImage("dialog_frame_1") {
                    Image(uiImage: frame)
                        .resizable()
                        .interpolation(.none)
                        .frame(width: 309 * scale, height: 179 * scale)
                        .offset(x: 21 * scale, y: 80 * scale)
                }
                if let frame = PixelArtFactory.bundledImage("dialog_frame_2") {
                    Image(uiImage: frame)
                        .resizable()
                        .interpolation(.none)
                        .frame(width: 132 * scale, height: 140 * scale)
                        .offset(x: 397 * scale, y: 91 * scale)
                }
                if let name = picture, let face = PixelArtFactory.bundledImage(name) {
                    let glass = Self.portraitGlass
                    Image(uiImage: face)
                        .resizable()
                        .interpolation(.none)
                        .scaledToFill()
                        .frame(width: glass.width * scale, height: glass.height * scale)
                        .clipped()
                        .offset(x: glass.minX * scale, y: glass.minY * scale)
                }

                let glass = Self.messageGlass
                Text(text)
                    .font(.system(size: max(7, 13 * scale), weight: .bold, design: .monospaced))
                    .foregroundColor(Color(red: 0.56, green: 1.0, blue: 0.5))
                    .minimumScaleFactor(0.35)
                    .frame(width: (glass.width - 8) * scale,
                           height: (glass.height - 8) * scale,
                           alignment: .topLeading)
                    .offset(x: (glass.minX + 4) * scale, y: (glass.minY + 4) * scale)
            }
            .frame(width: width, height: height)
            .contentShape(Rectangle())
            .onTapGesture(perform: onClose)
            .accessibilityElement(children: .combine)
            .accessibilityLabel(text)
            .accessibilityAddTraits(.isButton)
            .accessibilityHint("Tap to close the transmission")
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

/// Stands in when the original radio art is not in the build.
private struct TerminalCard: View {
    let text: String
    let onClose: () -> Void

    var body: some View {
        Text(text)
            .font(.system(size: 13, weight: .bold, design: .monospaced))
            .foregroundColor(Color(red: 0.56, green: 1.0, blue: 0.5))
            .fixedSize(horizontal: false, vertical: true)
            .padding(20)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(Color(red: 0.12, green: 0.09, blue: 0.14))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(Color.green.opacity(0.5), lineWidth: 1)
            )
            .padding(24)
            .contentShape(Rectangle())
            .onTapGesture(perform: onClose)
    }
}
