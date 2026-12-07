// Prints the window number of the main window of a running app, for `screencapture -l`.
// usage: swift window-id.swift <process id>
import CoreGraphics
import Foundation

let pid = Int(CommandLine.arguments[1])!
let windows = CGWindowListCopyWindowInfo([.optionAll], kCGNullWindowID) as? [[String: Any]] ?? []
for window in windows where (window[kCGWindowOwnerPID as String] as? Int) == pid {
    let bounds = window[kCGWindowBounds as String] as? [String: Any]
    if let number = window[kCGWindowNumber as String] as? Int, (bounds?["Height"] as? Double ?? 0) > 300 {
        print(number)
        break
    }
}
