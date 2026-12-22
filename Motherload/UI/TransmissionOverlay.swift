//
//  TransmissionOverlay.swift
//  Motherload
//
//  The original's hand-held intercom: Mr. Natas or a miner comes in on the
//  radio's screen when the miner reaches a new depth band. The message prints
//  out fast, as the original's teletype does, across the one green screen,
//  and the print-out scrolls on past the glass as it grows.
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
    @State private var typed = 0
    /// Counts the print ticks so the type sound clicks only now and then.
    @State private var tick = 0

    /// The original prints the transmission out fast, a few letters at a go.
    private let timer = Timer.publish(every: 0.02, on: .main, in: .common).autoconnect()
    private let lettersPerTick = 3
    private let ticksPerClick = 5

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
            .scaleEffect(shown ? 1 : 0.72)
            .opacity(shown ? 1 : 0)
        }
        .onAppear {
            typed = 0
            tick = 0
            withAnimation(.spring(response: 0.22, dampingFraction: 0.72)) { shown = true }
        }
        .onReceive(timer) { _ in printNext() }
    }

    /// Prints the next few letters of the transcript, clicking the radio as
    /// the original plays its type sound every so often.
    private func printNext() {
        guard typed < transcript.count else { return }
        typed = min(transcript.count, typed + lettersPerTick)
        tick += 1
        if tick % ticksPerClick == 0 {
            AudioEngine.shared.play(.type, volume: 0.5)
        }
    }

    /// A tap while the transmission is still printing finishes it at once,
    /// and the tap after that closes the radio.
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

/// The radio's screen layout: the green glass and the size the transmission's
/// type is drawn at so it reads on a phone.
enum TransmissionLayout {
    /// Font size in the radio art's own pixels, about ten points on the phone
    /// where the radio fills most of the width, so the print-out reads at a
    /// glance.
    static let artFontSize: CGFloat = 15
    /// The green message screen's flat glass, in the radio art's pixels.
    static let textGlass = CGRect(x: 46, y: 105, width: 259, height: 129)
}

/// The original's radio: the message prints in green on the big screen, the
/// speaker's portrait shows on the small one, the print-out scrolls on past
/// the glass as it grows, and tapping the radio finishes the transmission or
/// closes it.
private struct IntercomRadio: View {
    let device: UIImage
    let text: String
    let typed: Int
    let picture: String?
    let onTap: () -> Void

    /// The screens inside the 540×301 radio art, in its own pixels.
    private static let art = CGSize(width: 540, height: 301)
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
            let glass = TransmissionLayout.textGlass
            let textSize = TransmissionLayout.artFontSize * scale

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

                ScrollViewReader { proxy in
                    ScrollView(.vertical, showsIndicators: false) {
                        VStack(alignment: .leading, spacing: 0) {
                            Text(printed)
                                .font(GameFont.font(.radio, size: textSize))
                                .foregroundColor(Color(red: 0.56, green: 1.0, blue: 0.5))
                                .frame(width: glass.width * scale, alignment: .leading)
                                .fixedSize(horizontal: false, vertical: true)
                            Color.clear
                                .frame(width: 1, height: 1)
                                .id("end")
                        }
                    }
                    .frame(width: glass.width * scale, height: glass.height * scale)
                    .onChange(of: typed) { _ in
                        proxy.scrollTo("end", anchor: .bottom)
                    }
                }
                .offset(x: glass.minX * scale, y: glass.minY * scale)
            }
            .frame(width: width, height: height)
            .contentShape(Rectangle())
            .onTapGesture(perform: onTap)
            .accessibilityElement(children: .combine)
            .accessibilityLabel(text)
            .accessibilityAddTraits(.isButton)
            .accessibilityHint("Tap to finish the transmission, then tap again to close it")
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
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
        ScrollViewReader { proxy in
            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(printed)
                        .font(GameFont.font(.radio, size: 14))
                        .foregroundColor(Color(red: 0.56, green: 1.0, blue: 0.5))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .fixedSize(horizontal: false, vertical: true)
                    Color.clear
                        .frame(height: 1)
                        .id("end")
                }
                .padding(20)
            }
            .frame(maxWidth: 360, maxHeight: 360)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(Color(red: 0.12, green: 0.09, blue: 0.14))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(Color.green.opacity(0.5), lineWidth: 1)
            )
            .onChange(of: typed) { _ in
                proxy.scrollTo("end", anchor: .bottom)
            }
        }
        .padding(24)
        .contentShape(Rectangle())
        .onTapGesture(perform: onTap)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(text)
        .accessibilityAddTraits(.isButton)
        .accessibilityHint("Tap to finish the transmission, then tap again to close it")
    }
}
