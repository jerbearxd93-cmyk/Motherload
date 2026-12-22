//
//  TransmissionOverlay.swift
//  Motherload
//
//  The original's hand-held intercom: Mr. Natas or a miner comes in on the
//  radio's screen when the miner reaches a new depth band. The message prints
//  out one letter at a time, in type big enough to read on a phone, a page of
//  the radio's screen at a time.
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
    /// The transmission laid out into pages that fit the radio's screen.
    @State private var pages: [String] = [""]
    /// The page on show, and how many characters of it have printed so far.
    @State private var page = 0
    @State private var typed = 0

    /// The original prints a character every few hundredths of a second.
    private let timer = Timer.publish(every: 0.02, on: .main, in: .common).autoconnect()

    private var currentPage: String {
        pages[min(page, max(0, pages.count - 1))]
    }

    var body: some View {
        ZStack {
            Color.black.opacity(0.55)
                .ignoresSafeArea()
            Group {
                if let device = PixelArtFactory.bundledImage("dialog_frame_0") {
                    IntercomRadio(device: device, text: currentPage, typed: typed,
                                  page: page, pageCount: pages.count,
                                  picture: picture, onTap: handleTap)
                } else {
                    TerminalCard(text: currentPage, typed: typed, onTap: handleTap)
                }
            }
            .scaleEffect(shown ? 1 : 0.62)
            .opacity(shown ? 1 : 0)
        }
        .onAppear {
            pages = TransmissionLayout.pages(of: transcript)
            page = 0
            typed = 0
            withAnimation(.spring(response: 0.34, dampingFraction: 0.66)) { shown = true }
        }
        .onReceive(timer) { _ in printNext() }
    }

    /// Prints the next character of the page, clicking every third one as the
    /// original plays its type sound.
    private func printNext() {
        guard typed < currentPage.count else { return }
        typed += 1
        if typed % 3 == 0 {
            AudioEngine.shared.play(.type, volume: 0.5)
        }
    }

    /// A tap while the page is still printing finishes it at once; the next tap
    /// prints the page after it, and the tap after the last page closes the
    /// radio.
    private func handleTap() {
        if typed < currentPage.count {
            typed = currentPage.count
        } else if page + 1 < pages.count {
            page += 1
            typed = 0
        } else {
            onContinue()
        }
    }

    /// The message worded as the original's intercom prints it.
    private var transcript: String {
        "** Transmission Received **\n'\(speaker)'\n\n\(message)\n\n** Transmission Terminated **"
    }
}

/// The radio's screen layout: the green glass, the size the transmission's type
/// is drawn at so it reads on a phone, and the pages that fills.
enum TransmissionLayout {
    /// Font size in the radio art's own pixels, about ten points on the phone
    /// where the radio fills most of the width, so the print-out reads at a
    /// glance.
    static let artFontSize: CGFloat = 15
    /// The green message screen's flat glass, in the radio art's pixels.
    static let textGlass = CGRect(x: 46, y: 105, width: 259, height: 129)
    /// Monospace advance and line height, in ems.
    static let charAdvance: CGFloat = 0.6
    static let lineHeight: CGFloat = 1.22
    /// Room left under the text for the page counter.
    private static let counterBand: CGFloat = 18

    static let columns = max(8, Int(textGlass.width / (artFontSize * charAdvance)))
    static let linesPerPage = max(2, Int((textGlass.height - counterBand)
                                        / (artFontSize * lineHeight)))

    /// The whole transmission laid out into pages that each fit the glass.
    static func pages(of transcript: String) -> [String] {
        var lines: [String] = []
        for paragraph in transcript.components(separatedBy: "\n") {
            lines.append(contentsOf: wrapped(paragraph, columns: columns))
        }
        var built: [String] = []
        var index = 0
        while index < lines.count {
            let end = min(lines.count, index + linesPerPage)
            built.append(lines[index..<end].joined(separator: "\n"))
            index = end
        }
        return built.isEmpty ? [""] : built
    }

    /// Breaks a paragraph into lines no wider than the screen's columns,
    /// cutting a word only when it is longer than a line on its own.
    static func wrapped(_ paragraph: String, columns: Int) -> [String] {
        guard !paragraph.isEmpty else { return [""] }
        var lines: [String] = []
        var line = ""
        for word in paragraph.split(separator: " ", omittingEmptySubsequences: false) {
            let piece = String(word)
            if line.isEmpty {
                line = piece
            } else if line.count + 1 + piece.count <= columns {
                line += " " + piece
            } else {
                lines.append(line)
                line = piece
            }
            while line.count > columns {
                let cut = line.index(line.startIndex, offsetBy: columns)
                lines.append(String(line[..<cut]))
                line = String(line[cut...])
            }
        }
        lines.append(line)
        return lines
    }
}

/// The original's radio: the message prints in green on the big screen, the
/// speaker's portrait shows on the small one, and tapping the radio finishes
/// the page, turns to the next one or closes it.
private struct IntercomRadio: View {
    let device: UIImage
    let text: String
    let typed: Int
    let page: Int
    let pageCount: Int
    let picture: String?
    let onTap: () -> Void

    /// The screens inside the 540×301 radio art, in its own pixels.
    private static let art = CGSize(width: 540, height: 301)
    /// The green portrait screen and the flat inner glass for the face.
    private static let portraitGlass = CGRect(x: 421, y: 115, width: 83, height: 92)

    /// What the screen shows: the characters printed so far, with the
    /// original's underscore while the page is still coming in.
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

                Text(printed)
                    .font(GameFont.font(.radio, size: textSize))
                    .foregroundColor(Color(red: 0.56, green: 1.0, blue: 0.5))
                    .minimumScaleFactor(0.85)
                    .lineLimit(TransmissionLayout.linesPerPage)
                    .frame(width: glass.width * scale, height: glass.height * scale,
                           alignment: .topLeading)
                    .overlay(alignment: .bottomTrailing) {
                        if pageCount > 1 {
                            Text("\(page + 1)/\(pageCount)")
                                .font(GameFont.font(.radio, size: textSize * 0.75))
                                .foregroundColor(Color(red: 0.56, green: 1.0, blue: 0.5).opacity(0.75))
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
            .accessibilityHint("Tap to finish the page, then tap again for the next page or to close the transmission")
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
        Text(printed)
            .font(GameFont.font(.radio, size: 14))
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
            .accessibilityHint("Tap to finish the page, then tap again for the next page or to close the transmission")
    }
}
