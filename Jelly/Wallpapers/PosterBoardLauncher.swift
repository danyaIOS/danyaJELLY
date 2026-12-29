//
//  PosterBoardLauncher.swift
//  Jelly
//
//  Opens the hidden PosterBoard app through LaunchServices. Opening it and
//  closing it from the app switcher makes PosterBoard reload its descriptor
//  store, so freshly installed .tendies wallpapers show up in the gallery
//  without a reboot.
//

import Foundation
import ObjectiveC.runtime
import UIKit

enum PosterBoardLauncher {
    static func openPosterBoard() {
        let cls = objc_getClass("LSApplicationWorkspace") as? NSObject
        let workspace = cls?.perform(Selector(("defaultWorkspace")))?.takeUnretainedValue()
        _ = workspace?.perform(Selector(("openApplicationWithBundleID:")), with: "com.apple.PosterBoard")
    }
}
