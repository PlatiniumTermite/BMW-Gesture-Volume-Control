//
//  VolumeController.swift
//  GestureVolumeControl
//
//  System volume control using CoreAudio
//

import Foundation
import CoreAudio
import AudioToolbox

final class VolumeController {
    
    // MARK: - Properties
    private var cachedDeviceID: AudioDeviceID?
    private let volumeQueue = DispatchQueue(label: "com.gesture.volume")
    
    private(set) var currentVolume: Float = 0.5
    private var targetVolume: Float = 0.5
    
    // Smoothing
    private var smoothingTimer: Timer?
    private let smoothingInterval: TimeInterval = 0.008 // ~120 FPS for BMW-like responsiveness
    private let smoothingFactor: Float = 0.3  // More responsive but still smooth
    
    // MARK: - Initialization
    init() {
        getCurrentVolume()
        
        // Test volume control immediately
        testVolumeControl()
    }
    
    private func getCurrentVolume() {
        currentVolume = getSystemVolume()
        targetVolume = currentVolume
        print("🔊 Initial volume: \(Int(currentVolume * 100))%")
    }
    
    /// Test volume control functionality
    private func testVolumeControl() {
        print("🧪 Testing volume control methods...")
        
        // Test 1: Set to 50%
        adjustVolume(by: 0.5)
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
            print("🧪 Test 2: Setting to 25%")
            self.adjustVolume(by: -0.25)
        }
        
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
            print("🧪 Test 3: Setting to 75%")
            self.adjustVolume(by: 0.5)
        }
        
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) {
            print("🧪 Volume control test completed!")
            self.getCurrentVolume()
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                print("🧪 Test 2: Volume should be ~\(Int(self.currentVolume * 100))%")
            }
        }
    }
    
    // MARK: - Public Methods
    
    /// Adjust volume by delta (-1.0 to 1.0)
    func adjustVolume(by delta: Float) {
        let oldVolume = targetVolume
        targetVolume = max(0, min(1, targetVolume + delta))
        
        // Apply immediately for instant response
        currentVolume = targetVolume
        applyVolume(targetVolume)
        
        print("🔊 Volume: \(Int(oldVolume * 100))% → \(Int(targetVolume * 100))% (Δ\(delta > 0 ? "+" : "")\(String(format: "%.2f", delta * 100))%)")
        
        // Start smoothing timer for continuous updates
        if smoothingTimer == nil {
            startSmoothing()
        }
    }
    
    /// Set volume directly (0.0 to 1.0)
    func setVolume(_ value: Float) {
        targetVolume = max(0, min(1, value))
        applyVolume(targetVolume)
    }
    
    /// Get current system volume
    func getSystemVolume() -> Float {
        guard let deviceID = getDefaultOutputDevice() else {
            return 0.5
        }
        
        var volume: Float32 = 0.5
        var size = UInt32(MemoryLayout<Float32>.size)
        
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwareServiceDeviceProperty_VirtualMainVolume,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain
        )
        
        let status = AudioObjectGetPropertyData(
            deviceID,
            &address,
            0,
            nil,
            &size,
            &volume
        )
        
        if status != noErr {
            // Try alternate method
            address.mSelector = kAudioDevicePropertyVolumeScalar
            AudioObjectGetPropertyData(deviceID, &address, 0, nil, &size, &volume)
        }
        
        return volume
    }
    
    // MARK: - Private Methods
    
    private func getDefaultOutputDevice() -> AudioDeviceID? {
        if let cached = cachedDeviceID {
            return cached
        }
        
        var deviceID = AudioDeviceID()
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        
        let status = AudioObjectGetPropertyData(
            AudioObjectID(kAudioObjectSystemObject),
            &address,
            0,
            nil,
            &size,
            &deviceID
        )
        
        guard status == noErr else {
            print("❌ Failed to get audio device")
            return nil
        }
        
        cachedDeviceID = deviceID
        return deviceID
    }
    
    private func startSmoothing() {
        DispatchQueue.main.async { [weak self] in
            self?.smoothingTimer = Timer.scheduledTimer(withTimeInterval: self?.smoothingInterval ?? 0.016, 
                                                         repeats: true) { [weak self] _ in
                self?.updateSmoothing()
            }
        }
    }
    
    private func updateSmoothing() {
        let diff = targetVolume - currentVolume
        
        if abs(diff) < 0.005 {
            currentVolume = targetVolume
            smoothingTimer?.invalidate()
            smoothingTimer = nil
        } else {
            currentVolume += diff * smoothingFactor
        }
        
        applyVolume(currentVolume)
    }
    
    private func applyVolume(_ volume: Float) {
        volumeQueue.async { [weak self] in
            guard let self = self else { return }
            
            let clampedVolume = max(0.0, min(1.0, volume))
            
            // Method 1: Try AppleScript first (most reliable)
            self.setVolumeViaAppleScript(clampedVolume)
            
            // Method 2: Try VirtualMainVolume
            if let deviceID = self.getDefaultOutputDevice() {
                var address = AudioObjectPropertyAddress(
                    mSelector: kAudioHardwareServiceDeviceProperty_VirtualMainVolume,
                    mScope: kAudioDevicePropertyScopeOutput,
                    mElement: kAudioObjectPropertyElementMain
                )
                
                var vol = clampedVolume
                let status = AudioObjectSetPropertyData(
                    deviceID,
                    &address,
                    0,
                    nil,
                    UInt32(MemoryLayout<Float32>.size),
                    &vol
                )
                
                if status == noErr {
                    print("✅ Volume set via VirtualMainVolume: \(Int(clampedVolume * 100))%")
                    return
                }
                
                // Method 3: Try VolumeScalar
                address.mSelector = kAudioDevicePropertyVolumeScalar
                let status2 = AudioObjectSetPropertyData(deviceID, &address, 0, nil, UInt32(MemoryLayout<Float32>.size), &vol)
                
                if status2 == noErr {
                    print("✅ Volume set via VolumeScalar: \(Int(clampedVolume * 100))%")
                    return
                }
                
                // Method 4: Try main channel
                address.mSelector = kAudioDevicePropertyVolumeScalar
                address.mElement = kAudioObjectPropertyElementMain
                let status3 = AudioObjectSetPropertyData(deviceID, &address, 0, nil, UInt32(MemoryLayout<Float32>.size), &vol)
                
                if status3 == noErr {
                    print("✅ Volume set via Master Channel: \(Int(clampedVolume * 100))%")
                    return
                }
                
                print("❌ All CoreAudio methods failed. Status: \(status), \(status2), \(status3)")
            }
        }
    }
    
    private func setVolumeViaAppleScript(_ volume: Float) {
        DispatchQueue.main.async {
            // Method 1: System Events
            let script1 = """
            tell application "System Events"
                set volume output volume \(Int(volume * 100))
            end tell
            """
            
            if let appleScript1 = NSAppleScript(source: script1) {
                var errorDict: NSDictionary?
                appleScript1.executeAndReturnError(&errorDict)
                
                if errorDict == nil {
                    print("✅ Volume set via AppleScript (System Events): \(Int(volume * 100))%")
                    return
                }
            }
            
            // Method 2: Direct System Preferences
            let script2 = """
            tell application "System Preferences"
                activate
                reveal pane "Sound"
            end tell
            tell application "System Events"
                tell process "System Preferences"
                    tell window "Sound"
                        tell tab pane "Output"
                            set value of slider 1 of group 1 to \(Int(volume * 100))
                        end tell
                    end tell
                end tell
            end tell
            """
            
            if let appleScript2 = NSAppleScript(source: script2) {
                var errorDict: NSDictionary?
                appleScript2.executeAndReturnError(&errorDict)
                
                if errorDict == nil {
                    print("✅ Volume set via AppleScript (System Preferences): \(Int(volume * 100))%")
                    return
                }
            }
            
            // Method 3: osascript command line
            let task = Process()
            task.launchPath = "/usr/bin/osascript"
            task.arguments = ["-e", "set volume output volume \(Int(volume * 100))"]
            
            let pipe = Pipe()
            task.standardOutput = pipe
            task.launch()
            task.waitUntilExit()
            
            if task.terminationStatus == 0 {
                print("✅ Volume set via osascript command: \(Int(volume * 100))%")
                return
            }
            
            print("❌ All AppleScript methods failed for volume: \(Int(volume * 100))%")
        }
    }
}
