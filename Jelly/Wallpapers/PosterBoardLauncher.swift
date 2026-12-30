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
    @discardableResult
    static func openPosterBoard() -> Bool {
        _ = dlopen("/System/Library/PrivateFrameworks/MobileCoreServices.framework/MobileCoreServices", RTLD_NOW)
        guard let workspaceClass = objc_getClass("LSApplicationWorkspace") as? NSObject else { return false }
        let workspace = workspaceClass.perform(Selector(("defaultWorkspace")))?.takeUnretainedValue()
        guard let workspace else { return false }
        _ = workspace.perform(Selector(("openApplicationWithBundleID:")), with: "com.apple.PosterBoard")
        return true
    }
}
