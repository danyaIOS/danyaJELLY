//
//  PosterBoardRefresh.swift
//  Jelly
//
//  Makes iOS pick up freshly written wallpapers without a reboot.
//  Opening the hidden PosterBoard app makes it re-read its descriptor store;
//  closing it from the App Switcher afterwards lets the wallpaper gallery show
//  the new pack. Used as the fallback when the quick respring did not fire.
//

import Foundation
import ObjectiveC

enum PosterBoardRefresh {
    /// Bundle id of the hidden system app that owns the wallpaper gallery.
    static let posterBoardBundleID = "com.apple.PosterBoard"

    /// Opens PosterBoard through LaunchServices so it reloads the descriptor
    /// store. Returns false when LaunchServices is unavailable.
    @discardableResult
    static func openPosterBoard() -> Bool {
        guard let classObject = objc_getClass("LSApplicationWorkspace") as? NSObject else {
            return false
        }
        guard let workspace = classObject
            .perform(Selector(("defaultWorkspace")))?
            .takeUnretainedValue() as? NSObject else {
            return false
        }
        _ = workspace.perform(
            Selector(("openApplicationWithBundleID:")),
            with: posterBoardBundleID as NSString
        )
        return true
    }
}
