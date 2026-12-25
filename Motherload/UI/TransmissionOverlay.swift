//
//  TransmissionOverlay.swift
//  Motherload
//
//  The original's hand-held intercom: Mr. Natas or a miner comes in on the
//  radio's screen when the miner reaches a new depth band. The whole message
//  sits on the green glass at once, as the original's does, and a small green
//  slider down the side scrolls the rest of it into view.
//

import Combine
import SwiftUI

struct TransmissionOverlay: View {
    let message: String
    var speaker: String = "Mr. Natas"
    /// Bundled picture of the speaker, from the original game.
    var picture: String? = "dialog_natas"
    /// True when the call came in near the core: the radio breaks up, with
    /// the speaker's name flickering to static and the portrait jittering.
    var interference: Bool = false
    let onContinue: () -> Void

    @State private var shown = false
    /// Counts the interference's own fast beats, flipping the speaker's name
    /// to static now and then and shifting the portrait about.
    @State private var staticTick = 0
    @State private var nameFlicker = false
    @State private var portraitJitter = CGSize.zero

    /// Drives the break-up of a garbled call while it is on screen.
    private let staticTimer = Timer.publish(every: 0.09, on: .main, in: .common).autoconnect()

    var body: some View {
        ZStack {
            Color.black.opacity(0.55)
                .ignoresSafeArea()
            Group {
                if let device = PixelArtFactory.bundledImage("dialog_frame_0") {
                    IntercomRadio(device: device, text: transcript,
                                  picture: picture, jitter: portraitJitter,
                                  onTap: handleTap)
                } else {
                    TerminalCard(text: transcript, onTap: handleTap)
                }
            }
            .scaleEffect(shown ? 1 : 0.72)
            .opacity(shown ? 1 : 0)
        }
        .onAppear {
            staticTick = 0
            nameFlicker = false
            portraitJitter = .zero
            withAnimation(.spring(response: 0.22, dampingFraction: 0.72)) { shown = true }
        }
        .onReceive(staticTimer) { _ in breakUpSignal() }
    }

    /// The garbled call breaking up: the portrait jumps about a little and the
    /// speaker's name flickers to static and back.
    private func breakUpSignal() {
        guard interference else { return }
        staticTick += 1
        portraitJitter = CGSize(width: CGFloat.random(in: -2.5...2.5),
                                height: CGFloat.random(in: -2...2))
        nameFlicker = staticTick % 7 < 2
    }

    /// A tap anywhere on the radio closes the transmission.
    private func handleTap() {
        onContinue()
    }

    /// The speaker's name broken up into static of the same length, so the
    /// name flickers in place without the message shifting.
    private var garbledSpeaker: String {
        let count = max(1, speaker.count)
        return String((0..<count).map { $0 % 2 == 0 ? Character("#") : Character("*") })
    }

    /// The message worded as the original's intercom prints it.
    private var transcript: String {
        let name = interference && nameFlicker ? garbledSpeaker : speaker
        return "** Transmission Received **\n'\(name)'\n\n\(message)\n\n** Transmission Terminated **"
    }
}

/// The radio's screen layout: the green glass and the size the transmission's
/// type is drawn at so it reads on a phone.
enum TransmissionLayout {
    /// Font size in the radio art's own pixels, about eleven points on the
    /// phone where the radio fills most of the width, so the message reads at
    /// a glance.
    static let artFontSize: CGFloat = 16
    /// The green message screen's flat glass, in the radio art's pixels.
    static let textGlass = CGRect(x: 46, y: 105, width: 259, height: 129)
}

/// The whole transmission shown at once on the green glass, with a small
/// green slider down its right side to bring the rest of the message into
/// view when it runs past the glass.
private struct TransmissionMessage: View {
    let text: String
    let fontSize: CGFloat

    @State private var offset: CGFloat = 0
    @State private var contentHeight: CGFloat = 0

    private static let green = Color(red: 0.56, green: 1.0, blue: 0.5)

    var body: some View {
        GeometryReader { geo in
            let size = geo.size
            let barSpace: CGFloat = 22
            let textWidth = max(1, size.width - barSpace)
            let maxOffset = max(0, contentHeight - size.height)

            ZStack(alignment: .topLeading) {
                Text(text)
                    .font(GameFont.font(.radio, size: fontSize))
                    .foregroundColor(Self.green)
                    .frame(width: textWidth, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .background(
                        GeometryReader { proxy in
                            Color.clear
                                .preference(key: TransmissionTextHeight.self,
                                            value: proxy.size.height)
                        }
                    )
                    .offset(y: -min(offset, maxOffset))
                    .frame(width: textWidth, height: size.height, alignment: .topLeading)
                    .clipped()

                if maxOffset > 0.5 {
                    TransmissionScrollBar(offset: $offset,
                                          maxOffset: maxOffset,
                                          viewportHeight: size.height,
                                          contentHeight: contentHeight)
                        .frame(width: 16, height: size.height)
                        .offset(x: size.width - 16)
                }
            }
            .onPreferenceChange(TransmissionTextHeight.self) { height in
                contentHeight = height
                let limit = max(0, height - size.height)
                if offset > limit { offset = limit }
            }
        }
        // A different message starts back at the top; the garbled call's name
        // flicker keeps the same length, so it does not disturb the scroll.
        .onChange(of: text.count) { _ in offset = 0 }
    }
}

/// The measured height of the full transmission text, so the slider knows how
/// far the message runs past the glass.
private struct TransmissionTextHeight: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

/// The original intercom's small green scroll slider: the up and down arrow
/// blocks step the message and the bright thumb drags along the track to bring
/// the rest of the transmission into view.
private struct TransmissionScrollBar: View {
    @Binding var offset: CGFloat
    let maxOffset: CGFloat
    let viewportHeight: CGFloat
    let contentHeight: CGFloat

    private static let green = Color(red: 0.56, green: 1.0, blue: 0.5)
    private static let trackGreen = Color(red: 0.14, green: 0.34, blue: 0.16)
    private static let arrowInk = Color(red: 0.06, green: 0.22, blue: 0.1)
    private let arrowSide: CGFloat = 14
    private let trackWidth: CGFloat = 12
    private let gap: CGFloat = 4

    var body: some View {
        let trackHeight = max(1, viewportHeight - (arrowSide + gap) * 2)
        let thumbHeight = max(20, trackHeight * min(1, viewportHeight / max(1, contentHeight)))
        let travel = max(1, trackHeight - thumbHeight)
        let progress = maxOffset > 0 ? min(1, max(0, offset / maxOffset)) : 0

        VStack(spacing: gap) {
            arrowButton(up: true)
            ZStack(alignment: .top) {
                Rectangle()
                    .fill(Self.trackGreen)
                Rectangle()
                    .fill(Self.green)
                    .frame(height: thumbHeight)
                    .offset(y: progress * travel)
            }
            .frame(width: trackWidth, height: trackHeight)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        let y = min(max(0, value.location.y - thumbHeight / 2), travel)
                        offset = (y / travel) * maxOffset
                    }
            )
            arrowButton(up: false)
        }
        .frame(width: 16)
        .contentShape(Rectangle())
        .onTapGesture { }
    }

    private func arrowButton(up: Bool) -> some View {
        Button {
            let step = viewportHeight * 0.6
            offset = min(maxOffset, max(0, offset + (up ? -step : step)))
        } label: {
            ZStack {
                Rectangle().fill(Self.green)
                Image(systemName: up ? "arrowtriangle.up.fill" : "arrowtriangle.down.fill")
                    .font(.system(size: 7, weight: .black))
                    .foregroundColor(Self.arrowInk)
            }
            .frame(width: arrowSide, height: arrowSide)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(up ? "Scroll message up" : "Scroll message down")
    }
}

/// The original's radio: the whole message shows on the green screen, the
/// speaker's portrait on the small one, and the radio is drawn a little taller
/// than its art so it fills more of the screen's height. Tapping it closes
/// the transmission.
private struct IntercomRadio: View {
    let device: UIImage
    let text: String
    let picture: String?
    /// The portrait's break-up shift on a garbled call, in the art's pixels.
    let jitter: CGSize
    let onTap: () -> Void

    /// The screens inside the 540×301 radio art, in its own pixels.
    private static let art = CGSize(width: 540, height: 301)
    /// The green portrait screen and the flat inner glass for the face.
    private static let portraitGlass = CGRect(x: 421, y: 115, width: 83, height: 92)
    /// The radio is stretched up to this much taller than its art so it fills
    /// more of the screen vertically and the message has room to read.
    private static let maxStretch: CGFloat = 1.6

    var body: some View {
        GeometryReader { geo in
            let width = min(geo.size.width - 16, 540)
            let sx = width / Self.art.width
            let baseHeight = Self.art.height * sx
            let stretch = min(Self.maxStretch,
                              max(1, (geo.size.height - 24) / max(1, baseHeight)))
            let height = baseHeight * stretch
            let sy = height / Self.art.height
            let glass = TransmissionLayout.textGlass
            let textSize = TransmissionLayout.artFontSize * sx

            ZStack(alignment: .topLeading) {
                Image(uiImage: device)
                    .resizable()
                    .interpolation(.none)
                    .frame(width: width, height: height)

                if let frame = PixelArtFactory.bundledImage("dialog_frame_1") {
                    Image(uiImage: frame)
                        .resizable()
                        .interpolation(.none)
                        .frame(width: 309 * sx, height: 179 * sy)
                        .offset(x: 21 * sx, y: 80 * sy)
                }
                if let frame = PixelArtFactory.bundledImage("dialog_frame_2") {
                    Image(uiImage: frame)
                        .resizable()
                        .interpolation(.none)
                        .frame(width: 132 * sx, height: 140 * sy)
                        .offset(x: 397 * sx, y: 91 * sy)
                }
                if let name = picture, let face = PixelArtFactory.bundledImage(name) {
                    let portrait = Self.portraitGlass
                    Image(uiImage: face)
                        .resizable()
                        .interpolation(.none)
                        .scaledToFill()
                        .frame(width: portrait.width * sx, height: portrait.height * sy)
                        .clipped()
                        .offset(x: (portrait.minX + jitter.width) * sx,
                                y: (portrait.minY + jitter.height) * sy)
                }

                TransmissionMessage(text: text, fontSize: textSize)
                    .frame(width: glass.width * sx, height: glass.height * sy)
                    .offset(x: glass.minX * sx, y: glass.minY * sy)
            }
            .frame(width: width, height: height)
            .contentShape(Rectangle())
            .onTapGesture(perform: onTap)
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
    let onTap: () -> Void

    var body: some View {
        TransmissionMessage(text: text, fontSize: 14)
            .padding(18)
            .frame(height: 340)
            .frame(maxWidth: 360)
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
            .accessibilityHint("Tap to close the transmission")
    }
}
