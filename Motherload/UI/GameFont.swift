//
//  GameFont.swift
//  Motherload
//
//  The original game's fonts, copied from the recoded repo into
//  Motherload/Fonts: Arial Black for the headings, Arial for the HUD, the
//  typewriter face for the shop terminals and the CRT menu, and Courier New
//  for the radio. The system fonts stand in when the font files are not in
//  the bundle.
//

import CoreText
import SwiftUI
import UIKit

enum GameFont: Hashable {
    /// The role a line of text plays in the original, and the face it uses.
    case heading, hud, terminal, radio

    /// The original's font for a role at a size, or the system font the game
    /// used before when the font files are not in the bundle.
    static func font(_ role: GameFont, size: CGFloat, weight: Font.Weight = .bold) -> Font {
        if let name = postScriptName(for: role) {
            return .custom(name, size: size)
        }
        switch role {
        case .heading:
            return .system(size: size, weight: .black, design: .rounded)
        case .hud:
            return .system(size: size, weight: .heavy, design: .monospaced)
        case .terminal, .radio:
            return .system(size: size, weight: weight, design: .monospaced)
        }
    }

    /// The families the recoded fonts are looked for by, in the order they
    /// are preferred.
    private static let families: [GameFont: [String]] = [
        .heading: ["Arial Black"],
        .hud: ["Arial"],
        .terminal: ["typewriter", "Courier"],
        .radio: ["Courier New TUR", "Courier"],
    ]

    private static var names: [GameFont: String?] = [:]
    private static var registered = false

    /// Registers the original's fonts that were bundled, once.
    private static func registerFonts() {
        guard !registered else { return }
        registered = true
        var urls: [URL] = []
        urls += Bundle.main.urls(forResourcesWithExtension: "ttf", subdirectory: nil) ?? []
        urls += Bundle.main.urls(forResourcesWithExtension: "ttf", subdirectory: "Fonts") ?? []
        for url in urls {
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
    }

    private static func postScriptName(for role: GameFont) -> String? {
        if let found = names[role] { return found }
        registerFonts()
        var name: String?
        for family in families[role] ?? [] {
            if let found = find(in: family) {
                name = found
                break
            }
        }
        names[role] = name
        return name
    }

    /// The first PostScript name of a registered family whose name contains
    /// the wanted family's name.
    private static func find(in family: String) -> String? {
        let wanted = family.lowercased()
        for name in UIFont.familyNames where name.lowercased().contains(wanted) {
            if let fontName = UIFont.fontNames(forFamilyName: name).first {
                return fontName
            }
        }
        return nil
    }
}
