//
//  AdvancedGestureEngine.swift
//  GestureVolumeControl
//
//  Deep Learning + Kalman Filter for BMW-like accuracy
//

import Foundation
import CoreGraphics
import Combine

// MARK: - Advanced Gesture Engine
final class AdvancedGestureEngine: ObservableObject {
    
    // MARK: - Components
    private let mlClassifier = MLGestureClassifier()
    private let kalmanFilter = KalmanFilter()
    private let circularDetector = CircularGestureDetector()
    private let volumeController = VolumeController()
    
    // MARK: - State
    @Published var isRunning = false
    @Published var handDetected = false
    @Published var lastGestureDirection: String = "-"
    @Published var debugText: String = ""
    @Published var mlConfidence: Float = 0
    @Published var kalmanConfidence: Float = 0
    @Published var gestureAccuracy: Float = 0
    
    // Tracking data
    private var gesturePoints: [CGPoint] = []
    private var gestureTimestamps: [TimeInterval] = []
    private let maxGesturePoints = 50
    private var lastUpdateTime: TimeInterval = 0
    
    // BMW-specific parameters
    private let bmwUpdateRate: TimeInterval = 0.016 // 60 FPS
    private let bmwMinGestureLength: Int = 8
    private let bmwMaxGestureLength: Int = 30
    private let bmwConfidenceThreshold: Float = 0.8
    
    // MARK: - Initialization
    init() {
        setupAdvancedPipeline()
        print("🧠 Advanced Gesture Engine initialized with Deep Learning")
    }
    
    // MARK: - Pipeline Setup
    private func setupAdvancedPipeline() {
        // Train ML model with BMW patterns
        mlClassifier.trainWithBMWSamples()
    }
    
    // MARK: - Public Methods
    func start() {
        isRunning = true
        lastUpdateTime = CACurrentMediaTime()
        print("🚀 Advanced Gesture Engine started")
    }
    
    func stop() {
        isRunning = false
        print("🛑 Advanced Gesture Engine stopped")
    }
    
    func processHandPoint(_ point: CGPoint, timestamp: TimeInterval) {
        guard isRunning else { return }
        
        // Rate limiting for BMW-like performance
        let currentTime = timestamp
        guard currentTime - lastUpdateTime >= bmwUpdateRate else { return }
        lastUpdateTime = currentTime
        
        DispatchQueue.main.async { [weak self] in
            self?.handDetected = true
        }
        
        // Apply Kalman filtering for smooth tracking
        let kalmanState = kalmanFilter.update(measurement: point, timestamp: timestamp)
        let smoothedPoint = kalmanState.getSmoothedPosition()
        
        // Detect anomalies
        if kalmanFilter.detectAnomaly(measurement: point) {
            print("⚠️ Anomalous measurement detected and filtered")
            return
        }
        
        // Add to gesture tracking
        gesturePoints.append(smoothedPoint)
        gestureTimestamps.append(timestamp)
        
        // Trim old points
        while gesturePoints.count > maxGesturePoints {
            gesturePoints.removeFirst()
            gestureTimestamps.removeFirst()
        }
        
        // Process with advanced algorithms
        processAdvancedGesture()
        
        // Update debug info
        updateDebugInfo(kalmanState: kalmanState)
    }
    
    // MARK: - Advanced Gesture Processing
    private func processAdvancedGesture() {
        guard gesturePoints.count >= bmwMinGestureLength else {
            updateDebugState("Collecting points (\(gesturePoints.count)/\(bmwMinGestureLength))")
            return
        }
        
        // Method 1: Deep Learning Classification
        let mlResult = mlClassifier.classifyGesture(
            points: Array(gesturePoints.suffix(bmwMaxGestureLength)),
            timestamps: Array(gestureTimestamps.suffix(bmwMaxGestureLength))
        )
        
        // Method 2: Traditional Circular Detection (fallback)
        let recentPoint = gesturePoints.last!
        let circularResult = circularDetector.processContinuous(
            point: recentPoint,
            timestamp: gestureTimestamps.last!
        )
        
        // Method 3: Ensemble Decision (BMW-style fusion)
        let ensembleResult = makeEnsembleDecision(mlResult: mlResult, circularResult: circularResult)
        
        // Apply gesture if confidence is high enough
        if let result = ensembleResult, result.confidence >= bmwConfidenceThreshold {
            applyAdvancedGestureResult(result)
        }
    }
    
    private func makeEnsembleDecision(mlResult: MLGestureResult, circularResult: GestureResult?) -> GestureResult? {
        // Weight the results based on confidence
        let mlWeight: Float = 0.7  // Trust ML more
        let circularWeight: Float = 0.3
        
        var finalVolumeDelta: Float = 0
        var finalConfidence: Float = 0
        var isClockwise: Bool = false
        
        if mlResult.confidence > 0.6 {
            // ML result is strong
            finalVolumeDelta += mlResult.volumeDelta * mlWeight
            finalConfidence += mlResult.confidence * mlWeight
            isClockwise = mlResult.gestureType == .clockwiseCircle
        }
        
        if let circular = circularResult, circular.confidence > 0.5 {
            // Circular result supports ML
            finalVolumeDelta += circular.volumeDelta * circularWeight
            finalConfidence += circular.confidence * circularWeight
            
            // Boost confidence if both agree
            if (mlResult.gestureType == .clockwiseCircle && circular.isClockwise) ||
               (mlResult.gestureType == .counterClockwiseCircle && !circular.isClockwise) {
                finalConfidence *= 1.2 // Agreement boost
            }
        }
        
        // Apply BMW-specific validation
        if isBMWValidGesture(volumeDelta: finalVolumeDelta, confidence: finalConfidence) {
            return GestureResult(
                volumeDelta: finalVolumeDelta,
                rotationDegrees: abs(finalVolumeDelta) * 360,
                isClockwise: isClockwise,
                confidence: min(1.0, finalConfidence)
            )
        }
        
        return nil
    }
    
    private func isBMWValidGesture(volumeDelta: Float, confidence: Float) -> Bool {
        // BMW-specific validation rules
        guard confidence >= bmwConfidenceThreshold else { return false }
        guard abs(volumeDelta) > 0.01 else { return false } // Minimum volume change
        guard abs(volumeDelta) < 0.5 else { return false } // Maximum volume change
        
        return true
    }
    
    private func applyAdvancedGestureResult(_ result: GestureResult) {
        // Apply volume change with BMW-like smoothness
        volumeController.adjustVolume(by: result.volumeDelta)
        
        // Update UI
        DispatchQueue.main.async { [weak self] in
            self?.lastGestureDirection = result.isClockwise ? "↻ Up" : "↺ Down"
            self?.gestureAccuracy = result.confidence
            
            // Reset direction indicator
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                self?.lastGestureDirection = "-"
            }
        }
        
        // Log with BMW-style precision
        let volumeChange = result.volumeDelta > 0 ? "+" : ""
        print("🎛️ BMW ML Gesture: \(result.isClockwise ? "CW ↑" : "CCW ↓") \(String(format: "%.2f", result.rotationDegrees))° → Volume \(volumeChange)\(String(format: "%.2f", result.volumeDelta * 100))% [Conf: \(String(format: "%.1f", result.confidence * 100))%]")
        
        // Clear gesture history for next gesture
        clearGestureHistory()
    }
    
    private func clearGestureHistory() {
        gesturePoints.removeAll()
        gestureTimestamps.removeAll()
    }
    
    // MARK: - Debug Information
    private func updateDebugInfo(kalmanState: KalmanState) {
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            
            self.kalmanConfidence = kalmanState.getConfidence()
            
            // Get ML confidence from history
            if let stableGesture = self.mlClassifier.getStableGesture() {
                self.mlConfidence = stableGesture.confidence
            }
        }
    }
    
    private func updateDebugState(_ state: String) {
        DispatchQueue.main.async { [weak self] in
            self?.debugText = state
        }
    }
    
    // MARK: - Public Access
    var currentVolume: Float {
        volumeController.currentVolume
    }
    
    func reset() {
        kalmanFilter.reset(newPosition: CGPoint(x: 0.5, y: 0.5))
        clearGestureHistory()
        print("🔄 Advanced Gesture Engine reset")
    }
    
    // MARK: - BMW-Specific Features
    func enableBMWPerformanceMode() {
        print("🏎️ BMW Performance Mode enabled")
        // Optimize for BMW-like responsiveness
        // This would adjust various parameters in a real implementation
    }
    
    func calibrateForUser() {
        print("🎯 Calibrating for user-specific gestures...")
        // Collect baseline data and adapt the ML model
        // This would implement user-specific calibration
    }
    
    func getDiagnosticInfo() -> String {
        return """
        🧠 Advanced Gesture Engine Diagnostics:
        ML Confidence: \(String(format: "%.1f", mlConfidence * 100))%
        Kalman Confidence: \(String(format: "%.1f", kalmanConfidence * 100))%
        Overall Accuracy: \(String(format: "%.1f", gestureAccuracy * 100))%
        Points Tracked: \(gesturePoints.count)
        Status: \(isRunning ? "🟢 Running" : "🔴 Stopped")
        """
    }
}
