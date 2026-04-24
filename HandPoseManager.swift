//
//  HandPoseManager.swift
//  GestureVolumeControl
//
//  Vision framework hand pose detection
//

import Vision
import CoreGraphics
import QuartzCore

// MARK: - Hand Data Structure
struct HandData {
    let indexTip: CGPoint
    let indexMCP: CGPoint      // Knuckle
    let thumbTip: CGPoint
    let middleTip: CGPoint
    let wrist: CGPoint
    let confidence: Float
    let timestamp: TimeInterval
    
    // Computed properties
    var palmCenter: CGPoint {
        CGPoint(
            x: (indexMCP.x + wrist.x) / 2,
            y: (indexMCP.y + wrist.y) / 2
        )
    }
    
    var handSize: CGFloat {
        hypot(indexMCP.x - wrist.x, indexMCP.y - wrist.y)
    }
    
    var fingerExtension: CGFloat {
        hypot(indexTip.x - indexMCP.x, indexTip.y - indexMCP.y)
    }
}

// MARK: - Hand Pose Manager
final class HandPoseManager {
    
    // MARK: - Properties
    private let handPoseRequest: VNDetectHumanHandPoseRequest
    private var lastProcessTime: TimeInterval = 0
    private let minProcessInterval: TimeInterval = 0.033 // ~30 FPS max
    
    var onHandDetected: ((HandData) -> Void)?
    var onHandLost: (() -> Void)?
    
    private var consecutiveMisses = 0
    private let maxMissesBeforeLost = 5
    
    // Debug info
    private(set) var lastConfidence: Float = 0
    private(set) var isHandPresent = false
    
    // MARK: - Initialization
    init() {
        handPoseRequest = VNDetectHumanHandPoseRequest()
        handPoseRequest.maximumHandCount = 1 // Only track one hand
    }
    
    // MARK: - Processing
    func processFrame(_ pixelBuffer: CVPixelBuffer, timestamp: CMTime) {
        let currentTime = CACurrentMediaTime()
        
        // Throttle processing
        guard currentTime - lastProcessTime >= minProcessInterval else {
            return
        }
        lastProcessTime = currentTime
        
        // Create handler and perform request
        let handler = VNImageRequestHandler(
            cvPixelBuffer: pixelBuffer,
            orientation: .upMirrored, // Mirror for front camera
            options: [:]
        )
        
        do {
            try handler.perform([handPoseRequest])
            
            if let observation = handPoseRequest.results?.first {
                processObservation(observation, timestamp: currentTime)
                consecutiveMisses = 0
                isHandPresent = true
            } else {
                handleNoHand()
            }
        } catch {
            print("⚠️ Vision error: \(error.localizedDescription)")
            handleNoHand()
        }
    }
    
    private func processObservation(_ observation: VNHumanHandPoseObservation, timestamp: TimeInterval) {
        do {
            // Get key points
            let indexTip = try observation.recognizedPoint(.indexTip)
            let indexMCP = try observation.recognizedPoint(.indexMCP)
            let thumbTip = try observation.recognizedPoint(.thumbTip)
            let middleTip = try observation.recognizedPoint(.middleTip)
            let wrist = try observation.recognizedPoint(.wrist)
            
            // Check minimum confidence
            let minConfidence: Float = 0.5
            guard indexTip.confidence > minConfidence,
                  indexMCP.confidence > minConfidence else {
                handleNoHand()
                return
            }
            
            // Create hand data (flip Y coordinate for screen space)
            let handData = HandData(
                indexTip: CGPoint(x: indexTip.location.x, y: 1 - indexTip.location.y),
                indexMCP: CGPoint(x: indexMCP.location.x, y: 1 - indexMCP.location.y),
                thumbTip: CGPoint(x: thumbTip.location.x, y: 1 - thumbTip.location.y),
                middleTip: CGPoint(x: middleTip.location.x, y: 1 - middleTip.location.y),
                wrist: CGPoint(x: wrist.location.x, y: 1 - wrist.location.y),
                confidence: indexTip.confidence,
                timestamp: timestamp
            )
            
            lastConfidence = indexTip.confidence
            onHandDetected?(handData)
            
        } catch {
            handleNoHand()
        }
    }
    
    private func handleNoHand() {
        consecutiveMisses += 1
        
        if consecutiveMisses >= maxMissesBeforeLost && isHandPresent {
            isHandPresent = false
            lastConfidence = 0
            onHandLost?()
        }
    }
}
