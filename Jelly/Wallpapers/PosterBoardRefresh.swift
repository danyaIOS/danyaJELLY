//
//  PosterBoardRefresh.swift
//  Jelly
//
//  Makes iOS pick up freshly written wallpapers without a reboot.
//  The gallery list lives in the hidden PosterBoard app: ending that app makes
//  the next gallery open launch it fresh and re-read the descriptor store, so
//  new packs show up without a respring.
//

import Foundation
import ObjectiveC
import Hotd0gKit

enum PosterBoardRefresh {
    /// Bundle id of the hidden system app that owns the wallpaper gallery.
    static let posterBoardBundleID = "com.apple.PosterBoard"

    /// Ends PosterBoard in the background through FrontBoard so the gallery
    /// re-reads its descriptor store on the next open. Returns false when the
    /// private service could not be reached.
    @discardableResult
    static func unloadPosterBoard() -> Bool {
        hd_terminate_posterboard() > 0
    }

    /// Opens PosterBoard through LaunchServices (fallback refresh path).
    /// Returns false when LaunchServices is unavailable.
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
