//
//  JellyHaptics.swift
//  Jelly
//
//  Small centralized haptic vocabulary: every tap, selection and result in the
//  app uses one of these so the feel stays consistent and generators are reused.
//

import UIKit

enum JellyHaptics {
    private static let lightGenerator = UIImpactFeedbackGenerator(style: .light)
    private static let rigidGenerator = UIImpactFeedbackGenerator(style: .rigid)
    private static let softGenerator = UIImpactFeedbackGenerator(style: .soft)
    private static let mediumGenerator = UIImpactFeedbackGenerator(style: .medium)
    private static let selectionGenerator = UISelectionFeedbackGenerator()
    private static let notificationGenerator = UINotificationFeedbackGenerator()

    /// Light tap for regular buttons and cards.
    static func tap() {
        lightGenerator.prepare()
        lightGenerator.impactOccurred(intensity: 0.7)
    }

    /// Crisp glass click for keys of the interactive passcode preview.
    static func glass() {
        rigidGenerator.prepare()
        rigidGenerator.impactOccurred(intensity: 0.62)
    }

    /// Soft tap for secondary controls and toggles that should feel gentle.
    static func soft() {
        softGenerator.prepare()
        softGenerator.impactOccurred(intensity: 0.6)
    }

    /// Noticeable tap for long-press actions and destructive confirmations.
    static func medium() {
        mediumGenerator.prepare()
        mediumGenerator.impactOccurred()
    }

    /// Tick for switching tabs or picking an option.
    static func selection() {
        selectionGenerator.prepare()
        selectionGenerator.selectionChanged()
    }

    /// Result feedback: engine activated, pack installed.
    static func success() {
        notificationGenerator.prepare()
        notificationGenerator.notificationOccurred(.success)
    }

    /// Result feedback: a non-blocking problem.
    static func warning() {
        notificationGenerator.prepare()
        notificationGenerator.notificationOccurred(.warning)
    }

    /// Result feedback: an action failed.
    static func error() {
        notificationGenerator.prepare()
        notificationGenerator.notificationOccurred(.error)
    }
}
