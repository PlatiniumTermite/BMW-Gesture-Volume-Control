//
//  GestureVolumeControlApp.swift
//  GestureVolumeControl
//
//  BMW-Style Circular Gesture Volume Control
//

import SwiftUI

@main
struct GestureVolumeControlApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        Settings {
            EmptyView()
        }
    }
}
