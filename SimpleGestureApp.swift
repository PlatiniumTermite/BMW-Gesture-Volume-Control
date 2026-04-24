//
//  SimpleGestureApp.swift
//  GestureVolumeControl
//
//  BMW-Style Circular Gesture Volume Control - Simplified
//

import SwiftUI

@main
struct SimpleGestureApp: App {
    @NSApplicationDelegateAdaptor(SimpleAppDelegate.self) var appDelegate

    var body: some Scene {
        Settings {
            EmptyView()
        }
    }
}
