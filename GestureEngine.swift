//
//  GestureEngine.swift
//  GestureVolumeControl
//
//  Main orchestrator - connects all components with Deep Learning
//

import Foundation
import Combine



final class GestureEngine: ObservableObject {
    
    // MARK: - Components
    private let camera = CameraManager()
    private let handPose = HandPoseManager()
    private let gestureDetector = CircularGestureDetector()
    private let volumeController = VolumeController()
    private let advancedEngine = AdvancedGestureEngine() // NEW: ML + Kalman
    
    // MARK: - Published State
    @Published var isRunning = false
    @Published var handDetected = false
    @Published var lastGestureDirection: String = "-"
    @Published var debugText: String = ""
    @Published var useAdvancedMode: Bool = true // NEW: Toggle for ML mode
    
    // Public access
    var currentVolume: Float {
        volumeController.currentVolume
    }
    
    var gestureDebugInfo: CircularGestureDetector.DebugInfo {
        gestureDetector.debugInfo
    }
    
    // MARK: - Lifecycle
    func start() {
        setupPipeline()
        camera.start()
        advancedEngine.start()
        isRunning = true
        print("🚀 GestureEngine started with Deep Learning support")
    }
    
    func stop() {
        camera.stop()
        advancedEngine.stop()
        isRunning = false
        print("🛑 GestureEngine stopped")
    }
    
    // MARK: - Pipeline Setup
    private func setupPipeline() {
        // Camera → Hand Pose
        camera.onFrameCaptured = { [weak self] pixelBuffer, timestamp in
            self?.handPose.processFrame(pixelBuffer, timestamp: timestamp)
        }
        
        // Hand Pose → Gesture Detection
        handPose.onHandDetected = { [weak self] handData in
            self?.processHandData(handData)
        }
        
        handPose.onHandLost = { [weak self] in
            DispatchQueue.main.async {
                self?.handDetected = false
                self?.gestureDetector.reset()
                self?.advancedEngine.reset()
            }
        }
    }
    
    private func processHandData(_ hand: HandData) {
        DispatchQueue.main.async { [weak self] in
            self?.handDetected = true
        }
        
        if useAdvancedMode {
            // Use Advanced ML + Kalman Filter Engine
            advancedEngine.processHandPoint(hand.indexTip, timestamp: hand.timestamp)
            
            // Update debug with advanced info
            DispatchQueue.main.async { [weak self] in
                self?.debugText = self?.advancedEngine.getDiagnosticInfo() ?? "Advanced mode active"
                self?.lastGestureDirection = self?.advancedEngine.lastGestureDirection ?? "-"
            }
        } else {
            // Use traditional gesture detection
            let result = gestureDetector.processContinuous(
                point: hand.indexTip,
                timestamp: hand.timestamp
            )
            
            // Fallback to regular gesture detection if continuous doesn't work
            let fallbackResult = gestureDetector.process(
                point: hand.indexTip,
                timestamp: hand.timestamp
            )
            
            // Use whichever result is available
            let activeResult = result ?? fallbackResult
            
            // Update debug info
            DispatchQueue.main.async { [weak self] in
                guard let self = self else { return }
                let info = self.gestureDetector.debugInfo
                self.debugText = """
                State: \(info.gestureState)
                Points: \(info.pointCount)
                Angle: \(String(format: "%.0f", info.currentAngle))°
                Rotation: \(String(format: "%.0f", info.totalRotation * 180 / .pi))°
                Circularity: \(String(format: "%.0f", info.circularity * 100))%
                Velocity: \(String(format: "%.3f", info.velocity))
                Stability: \(String(format: "%.0f", info.stability * 100))%
                Accuracy: \(String(format: "%.0f", info.accuracy * 100))%
                Mode: \(result != nil ? "BMW Continuous" : "Standard")
                """
            }
            
            // Handle gesture result
            if let result = activeResult {
                handleGestureResult(result)
            }
        }
    }
    
    private func handleGestureResult(_ result: GestureResult) {
        // Apply volume change immediately for BMW-like responsiveness
        volumeController.adjustVolume(by: result.volumeDelta)
        
        // Update UI with instant feedback
        DispatchQueue.main.async { [weak self] in
            self?.lastGestureDirection = result.isClockwise ? "↻ Up" : "↺ Down"
            
            // Show direction for longer time for better feedback
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                self?.lastGestureDirection = "-"
            }
        }
        
        // Enhanced logging for BMW-style feedback
        let volumeChange = result.volumeDelta > 0 ? "+" : ""
        print("🎛️ BMW Gesture: \(result.isClockwise ? "CW ↑" : "CCW ↓") \(String(format: "%.1f", result.rotationDegrees))° → Volume \(volumeChange)\(String(format: "%.1f", result.volumeDelta * 100))%")
    }
    
    // MARK: - Advanced Features
    func toggleAdvancedMode() {
        useAdvancedMode.toggle()
        print("🧠 Advanced ML Mode: \(useAdvancedMode ? "ON" : "OFF")")
        
        if useAdvancedMode {
            advancedEngine.enableBMWPerformanceMode()
            advancedEngine.calibrateForUser()
        }
    }
    
    func getSystemStatus() -> String {
        if useAdvancedMode {
            return advancedEngine.getDiagnosticInfo()
        } else {
            let info = gestureDetector.debugInfo
            return """
            🎛️ Traditional Gesture Detection:
            State: \(info.gestureState)
            Points: \(info.pointCount)
            Angle: \(String(format: "%.0f", info.currentAngle))°
            Rotation: \(String(format: "%.0f", info.totalRotation * 180 / .pi))°
            Circularity: \(String(format: "%.0f", info.circularity * 100))%
            Velocity: \(String(format: "%.3f", info.velocity))
            Stability: \(String(format: "%.0f", info.stability * 100))%
            Accuracy: \(String(format: "%.0f", info.accuracy * 100))%
            Mode: Traditional
            """
        }
    }
}
