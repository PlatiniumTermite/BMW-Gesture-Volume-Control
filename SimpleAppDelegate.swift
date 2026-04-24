//
//  SimpleAppDelegate.swift
//  GestureVolumeControl
//
//  Simplified menu bar application controller
//

import AppKit
import SwiftUI

class SimpleAppDelegate: NSObject, NSApplicationDelegate {
    
    // MARK: - Properties
    private var statusItem: NSStatusItem!
    private let engine = SimpleGestureEngine()
    private var debugWindow: NSWindow?
    
    // MARK: - App Lifecycle
    func applicationDidFinishLaunching(_ notification: Notification) {
        // Hide from dock - menu bar only
        NSApp.setActivationPolicy(.accessory)
        
        setupMenuBar()
        
        // Start gesture recognition
        engine.start()
        
        print("✅ BMW Gesture Volume Control started successfully")
        print("📷 Make circular motions with your index finger to control volume")
    }
    
    // MARK: - Menu Bar Setup
    private func setupMenuBar() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        
        if let button = statusItem.button {
            button.image = NSImage(systemSymbolName: "hand.raised.circle.fill", 
                                   accessibilityDescription: "BMW Gesture Volume Control")
            button.image?.isTemplate = true
        }
        
        let menu = NSMenu()
        
        // Status item
        let statusItem = NSMenuItem(title: "🎛️ BMW Gesture Volume Control", action: nil, keyEquivalent: "")
        statusItem.isEnabled = false
        menu.addItem(statusItem)
        
        menu.addItem(NSMenuItem.separator())
        
        // Debug window toggle
        let debugItem = NSMenuItem(title: "Show Debug Window", 
                                   action: #selector(toggleDebugWindow), 
                                   keyEquivalent: "d")
        debugItem.target = self
        menu.addItem(debugItem)
        
        menu.addItem(NSMenuItem.separator())
        
        // Volume display
        let volumeItem = NSMenuItem(title: "Volume: --", action: nil, keyEquivalent: "")
        volumeItem.isEnabled = false
        volumeItem.tag = 100
        menu.addItem(volumeItem)
        
        menu.addItem(NSMenuItem.separator())
        
        // Quit
        let quitItem = NSMenuItem(title: "Quit", action: #selector(quitApp), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)
        
        statusItem.menu = menu
        
        // Update volume display periodically
        Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            self?.updateVolumeDisplay()
        }
    }
    
    private func updateVolumeDisplay() {
        if let menu = statusItem.menu,
           let volumeItem = menu.item(withTag: 100) {
            let vol = Int(engine.currentVolume * 100)
            volumeItem.title = "🔊 Volume: \(vol)%"
        }
    }
    
    @objc private func toggleDebugWindow() {
        if debugWindow == nil {
            createDebugWindow()
        }
        
        if debugWindow?.isVisible == true {
            debugWindow?.orderOut(nil)
        } else {
            debugWindow?.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
        }
    }
    
    private func createDebugWindow() {
        let contentView = SimpleDebugView(engine: engine)
        
        debugWindow = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 400, height: 300),
            styleMask: [.titled, .closable, .resizable],
            backing: .buffered,
            defer: false
        )
        
        debugWindow?.title = "BMW Gesture Debug"
        debugWindow?.contentView = NSHostingView(rootView: contentView)
        debugWindow?.center()
        debugWindow?.isReleasedWhenClosed = false
    }
    
    @objc private func quitApp() {
        engine.stop()
        NSApp.terminate(nil)
    }
}
