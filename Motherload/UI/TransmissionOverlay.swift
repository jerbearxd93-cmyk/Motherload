//
//  TransmissionOverlay.swift
//  Motherload
//
//  The original's hand-held intercom: Mr. Natas or a miner comes in on the
//  radio's screen when the miner reaches a new depth band. The message prints
//  out one letter at a time, as the original's slow text display does.
//

import Combine
import SwiftUI

struct TransmissionOverlay: View {
    let message: String
    var speaker: String = "Mr. Natas"
    /// Bundled picture of the speaker, from the original game.
    var picture: String? = "dialog_natas"
    let onContinue: () -> Void

    @State private var shown = false
    /// How many characters of the transmission have printed so far.
    @State private var typed = 0

    /// The original prints a character every few hundredths of a second.
    private let timer = Timer.publish(every: 0.02, on: .main, in: .common).autoconnect()

    var body: some View {
        ZStack {
            Color.black.opacity(0.55)
                .ignoresSafeArea()
            Group {
                if let device = PixelArtFactory.bundledImage("dialog_frame_0") {
                    IntercomRadio(device: device, text: transcript, typed: typed,
                                  picture: picture, onTap: handleTap)
                } else {
                    TerminalCard(text: transcript, typed: typed, onTap: handleTap)
                }
            }
            .scaleEffect(shown ? 1 : 0.62)
            .opacity(shown ? 1 : 0)
        }
        .onAppear {
            typed = 0
            withAnimation(.spring(response: 0.34, dampingFraction: 0.66)) { shown = true }
        }
        .onReceive(timer) { _ in printNext() }
    }

    /// Prints the next character, clicking every third one as the original
    /// plays its type sound.
    private func printNext() {
        guard typed < transcript.count else { return }
        typed += 1
        if typed % 3 == 0 {
            AudioEngine.shared.play(.type, volume: 0.5)
        }
    }

    /// A tap while the message is still printing finishes it at once; the
    /// next tap continues past it.
    private func handleTap() {
        if typed < transcript.count {
            typed = transcript.count
        } else {
            onContinue()
        }
    }

    /// The message worded as the original's intercom prints it.
    private var transcript: String {
        "** Transmission Received **\n'\(speaker)'\n\n\(message)\n\n** Transmission Terminated **"
    }
}

/// The original's radio: the message prints in green on the big screen, the
/// speaker's portrait shows on the small one, and tapping the radio finishes
/// the print-out or closes it.
private struct IntercomRadio: View {
    let device: UIImage
    let text: String
    let typed: Int
    let picture: String?
    let onTap: () -> Void

    /// The screens inside the 540×301 radio art, in its own pixels.
    private static let art = CGSize(width: 540, height: 301)
    /// The green message screen and its flat inner glass where the text goes.
    private static let messageGlass = CGRect(x: 57, y: 116, width: 237, height: 107)
    /// The green portrait screen and the flat inner glass for the face.
    private static let portraitGlass = CGRect(x: 421, y: 115, width: 83, height: 92)

    /// What the screen shows: the characters printed so far, with the
    /// original's underscore while the transmission is still coming in.
    private var printed: String {
        if typed >= text.count { return text }
        return String(text.prefix(max(0, typed))) + "_"
    }

    var body: some View {
        GeometryReader { geo in
            let width = min(geo.size.width - 28, 540)
            let height = width * Self.art.height / Self.art.width
            let scale = width / Self.art.width
            let glass = Self.messageGlass
            let glassWidth = (glass.width - 8) * scale
            let glassHeight = (glass.height - 8) * scale
            // Sized for the whole transmission so the print-out keeps one
            // size as its letters arrive.
            let textSize = fitFontSize(for: text, width: glassWidth, height: glassHeight,
                                       base: max(7, 13 * scale))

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
                    let portrait = Self.portraitGlass
                    Image(uiImage: face)
                        .resizable()
                        .interpolation(.none)
                        .scaledToFill()
                        .frame(width: portrait.width * scale, height: portrait.height * scale)
                        .clipped()
                        .offset(x: portrait.minX * scale, y: portrait.minY * scale)
                }

                Text(printed)
                    .font(.system(size: textSize, weight: .bold, design: .monospaced))
                    .foregroundColor(Color(red: 0.56, green: 1.0, blue: 0.5))
                    .minimumScaleFactor(0.6)
                    .frame(width: glassWidth, height: glassHeight, alignment: .topLeading)
                    .offset(x: (glass.minX + 4) * scale, y: (glass.minY + 4) * scale)
            }
            .frame(width: width, height: height)
            .contentShape(Rectangle())
            .onTapGesture(perform: onTap)
            .accessibilityElement(children: .combine)
            .accessibilityLabel(text)
            .accessibilityAddTraits(.isButton)
            .accessibilityHint("Tap to finish the transmission, then tap again to continue")
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    /// The largest monospace size that lets the whole transmission fit the
    /// screen: every character is about 0.6 of the size wide and each line
    /// a little over the size tall.
    private func fitFontSize(for text: String, width: CGFloat, height: CGFloat,
                             base: CGFloat) -> CGFloat {
        var size = base
        while size > 5 {
            let columns = max(1, Int(width / (size * 0.6)))
            var lines = 0
            for paragraph in text.components(separatedBy: "\n") {
                lines += max(1, Int(ceil(Double(paragraph.count) / Double(columns))))
            }
            if CGFloat(lines) * size * 1.22 <= height { return size }
            size -= 0.5
        }
        return 5
    }
}

/// Stands in when the original radio art is not in the build.
private struct TerminalCard: View {
    let text: String
    let typed: Int
    let onTap: () -> Void

    /// The characters printed so far, with the underscore while it prints.
    private var printed: String {
        if typed >= text.count { return text }
        return String(text.prefix(max(0, typed))) + "_"
    }

    var body: some View {
        Text(printed)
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
            .onTapGesture(perform: onTap)
            .accessibilityElement(children: .combine)
            .accessibilityLabel(text)
            .accessibilityAddTraits(.isButton)
            .accessibilityHint("Tap to finish the transmission, then tap again to continue")
    }
}
