//
//  Haptics.swift
//  Motherload
//
//  The phone's taps for the run: the drill clinking on rock, a blast going
//  off and the hull giving way.
//

import UIKit

/// The three taps a run plays, picked to match each hit's sound.
enum RunHaptic {
    /// The drill clinking on rock.
    case clink
    /// Dynamite or plastic explosives going off.
    case blast
    /// The hull giving way.
    case breach
}

/// Plays the run's taps, one generator per tap so the phone answers at once.
enum Haptics {
    static func tap(_ kind: RunHaptic) {
        let style: UIImpactFeedbackGenerator.FeedbackStyle
        switch kind {
        case .clink: style = .light
        case .blast: style = .medium
        case .breach: style = .rigid
        }
        let generator = UIImpactFeedbackGenerator(style: style)
        generator.prepare()
        generator.impactOccurred()
    }
}
