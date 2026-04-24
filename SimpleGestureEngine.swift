//
//  SimpleGestureEngine.swift
//  GestureVolumeControl
//
//  Simplified working engine for BMW gesture control
//

import Foundation
import Combine
import CoreGraphics

final class SimpleGestureEngine: ObservableObject {
    
    // MARK: - Components
    private let camera = CameraManager()
    private let handPose = HandPoseManager()
    private let volumeController = VolumeController()
    
    // MARK: - Published State
    @Published var isRunning = false
    @Published var handDetected = false
    @Published var lastGestureDirection: String = "-"
    @Published var debugText: String = ""
    
    // Gesture tracking
    private var gesturePoints: [CGPoint] = []
    private var gestureTimestamps: [TimeInterval] = []
    private let maxGesturePoints = 30
    private var lastAngle: CGFloat = 0
    private var totalRotation: CGFloat = 0
    private var lastGestureTime: TimeInterval = 0
    
    // Public access
    var currentVolume: Float {
        volumeController.currentVolume
    }
    
    // MARK: - Lifecycle
    func start() {
        setupPipeline()
        camera.start()
        isRunning = true
        print("🚀 Simple Gesture Engine started")
    }
    
    func stop() {
        camera.stop()
        isRunning = false
        print("🛑 Simple Gesture Engine stopped")
    }
    
    // MARK: - Pipeline Setup
    private func setupPipeline() {
        camera.onFrameCaptured = { [weak self] pixelBuffer, timestamp in
            self?.handPose.processFrame(pixelBuffer, timestamp: timestamp)
        }
        
        handPose.onHandDetected = { [weak self] handData in
            self?.processHandData(handData)
        }
        
        handPose.onHandLost = { [weak self] in
            DispatchQueue.main.async {
                self?.handDetected = false
                self?.resetGesture()
            }
        }
    }
    
    private func processHandData(_ hand: HandData) {
        print("👋 Hand detected at: (\(hand.indexTip.x), \(hand.indexTip.y))")
        
        DispatchQueue.main.async { [weak self] in
            self?.handDetected = true
        }
        
        // Add point to gesture tracking
        gesturePoints.append(hand.indexTip)
        gestureTimestamps.append(hand.timestamp)
        
        print("📊 Total points: \(gesturePoints.count)")
        
        // Trim old points
        while gesturePoints.count > maxGesturePoints {
            gesturePoints.removeFirst()
            gestureTimestamps.removeFirst()
        }
        
        // Process gesture
        processBMWGesture()
        updateDebugInfo()
    }
    
    private func processBMWGesture() {
        guard gesturePoints.count >= 5 else {
            debugText = "Collecting points (\(gesturePoints.count)/5)"
            print("🔄 Need more points: \(gesturePoints.count)/5")
            return
        }
        
        print("🎯 Processing BMW gesture with \(gesturePoints.count) points")
        
        // Calculate center of gesture
        let centerX = gesturePoints.map { $0.x }.reduce(0, +) / CGFloat(gesturePoints.count)
        let centerY = gesturePoints.map { $0.y }.reduce(0, +) / CGFloat(gesturePoints.count)
        let center = CGPoint(x: centerX, y: centerY)
        
        print("📍 Gesture center: (\(String(format: "%.2f", centerX)), \(String(format: "%.2f", centerY)))")
        
        // Calculate angles from center
        let angles = gesturePoints.map { point in
            atan2(point.y - center.y, point.x - center.x)
        }
        
        // Calculate total rotation
        var rotation: CGFloat = 0
        for i in 1..<angles.count {
            var delta = angles[i] - angles[i-1]
            
            // Handle angle wraparound
            if delta > .pi {
                delta -= 2 * .pi
            } else if delta < -.pi {
                delta += 2 * .pi
            }
            
            rotation += delta
        }
        
        totalRotation += rotation
        let rotationDegrees = abs(totalRotation * 180 / .pi)
        
        print("🔄 Rotation: \(String(format: "%.1f", rotationDegrees))°")
        
        // Check for complete gesture
        let currentTime = gestureTimestamps.last!
        let timeSinceLastGesture = currentTime - lastGestureTime
        
        print("⏱️ Time since last gesture: \(String(format: "%.2f", timeSinceLastGesture))s")
        
        if rotationDegrees > 45 && timeSinceLastGesture > 0.3 {
            print("🎉 BMW GESTURE DETECTED!")
            
            // Valid BMW gesture detected
            let isClockwise = totalRotation > 0
            let volumeDelta = Float(rotationDegrees / 360) * 0.3 * (isClockwise ? 1 : -1)
            
            print("🔊 Volume change: \(volumeDelta > 0 ? "+" : "")\(String(format: "%.2f", volumeDelta * 100))%")
            
            // Apply volume change
            volumeController.adjustVolume(by: volumeDelta)
            
            // Update UI
            DispatchQueue.main.async { [weak self] in
                self?.lastGestureDirection = isClockwise ? "↻ Up" : "↺ Down"
                
                DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                    self?.lastGestureDirection = "-"
                }
            }
            
            print("🎛️ BMW Gesture: \(isClockwise ? "CW ↑" : "CCW ↓") \(String(format: "%.1f", rotationDegrees))° → Volume \(volumeDelta > 0 ? "+" : "")\(String(format: "%.1f", volumeDelta * 100))%")
            
            // Reset for next gesture
            resetGesture()
            lastGestureTime = currentTime
        } else {
            print("⏳ Not enough rotation (\(rotationDegrees)°) or too soon (\(timeSinceLastGesture)s)")
        }
    }
    
    private func resetGesture() {
        gesturePoints.removeAll()
        gestureTimestamps.removeAll()
        totalRotation = 0
        lastAngle = 0
    }
    
    private func updateDebugInfo() {
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            
            if self.gesturePoints.count >= 5 {
                let centerX = self.gesturePoints.map { $0.x }.reduce(0, +) / CGFloat(self.gesturePoints.count)
                let centerY = self.gesturePoints.map { $0.y }.reduce(0, +) / CGFloat(self.gesturePoints.count)
                let center = CGPoint(x: centerX, y: centerY)
                
                let currentPoint = self.gesturePoints.last!
                let angle = atan2(currentPoint.y - center.y, currentPoint.x - center.x)
                let angleDegrees = angle * 180 / .pi
                let rotationDegrees = self.totalRotation * 180 / .pi
                
                self.debugText = """
                BMW Gesture Detection:
                Points: \(self.gesturePoints.count)
                Center: (\(String(format: "%.2f", center.x)), \(String(format: "%.2f", center.y)))
                Current Angle: \(String(format: "%.1f", angleDegrees))°
                Total Rotation: \(String(format: "%.1f", rotationDegrees))°
                Status: \(abs(rotationDegrees) > 45 ? "✅ Ready" : "🔄 Collecting")
                """
            } else {
                self.debugText = "Waiting for gesture points..."
            }
        }
    }
}
