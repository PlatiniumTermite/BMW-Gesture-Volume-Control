//
//  CircularGestureDetector.swift
//  GestureVolumeControl
//
//  BMW-style circular rotation detection with heavy filtering
//

import Foundation
import CoreGraphics

// MARK: - Gesture Result
struct GestureResult {
    let volumeDelta: Float      // -1.0 to 1.0
    let rotationDegrees: CGFloat
    let isClockwise: Bool
    let confidence: Float
}

// MARK: - Circular Gesture Detector
final class CircularGestureDetector {
    
    // MARK: - Configuration
    struct Config {
        var historySize: Int = 25           // More points for accuracy
        var minPointsForGesture: Int = 5     // Balanced threshold
        var minRotationDegrees: CGFloat = 20  // Accurate threshold
        var maxRotationDegrees: CGFloat = 360 // Cap at one full rotation
        var minDuration: TimeInterval = 0.1   // Accurate timing
        var maxDuration: TimeInterval = 2.0   // Maximum gesture time
        var centerDeadzone: CGFloat = 0.03   // Balanced deadzone
        var minCircularity: CGFloat = 0.15   // Accurate circularity
        var volumePerRotation: Float = 0.4   // Precise volume change
        var continuousMode: Bool = true      // BMW-style continuous adjustment
        var velocityThreshold: CGFloat = 0.02  // Minimum movement velocity
        var stabilityThreshold: CGFloat = 0.1  // Movement stability check
    }
    
    var config = Config()
    
    // MARK: - State
    private struct TrackPoint {
        let position: CGPoint
        let angle: CGFloat
        let radius: CGFloat
        let timestamp: TimeInterval
        let velocity: CGFloat  // Movement velocity
    }
    
    private var history: [TrackPoint] = []
    private var gestureCenter: CGPoint = CGPoint(x: 0.5, y: 0.5)
    private var isGestureActive = false
    private var lastGestureTime: TimeInterval = 0
    private let cooldownPeriod: TimeInterval = 0.1
    private var lastAngle: CGFloat = 0
    private var lastTimestamp: TimeInterval = 0
    
    // Debug properties
    private(set) var debugInfo = DebugInfo()
    
    struct DebugInfo {
        var currentAngle: CGFloat = 0
        var totalRotation: CGFloat = 0
        var pointCount: Int = 0
        var circularity: CGFloat = 0
        var gestureState: String = "Waiting"
        var velocity: CGFloat = 0
        var stability: CGFloat = 0
        var accuracy: Float = 0
    }
    
    // MARK: - Main Processing
    func process(point: CGPoint, timestamp: TimeInterval) -> GestureResult? {
        // Update gesture center (tracks the average position)
        updateGestureCenter(with: point)
        
        // Calculate angle from center
        let dx = point.x - gestureCenter.x
        let dy = point.y - gestureCenter.y
        let radius = hypot(dx, dy)
        let angle = atan2(dy, dx)
        
        // Calculate velocity
        let deltaTime = timestamp - lastTimestamp
        let deltaAngle = angle - lastAngle
        let velocity = deltaTime > 0 ? abs(deltaAngle) / deltaTime : 0
        
        // Update tracking variables
        lastAngle = angle
        lastTimestamp = timestamp
        
        // Ignore points too close to center (noise)
        guard radius > config.centerDeadzone else {
            debugInfo.gestureState = "Too close to center"
            return nil
        }
        
        // Check minimum velocity threshold
        guard velocity > config.velocityThreshold else {
            debugInfo.gestureState = "Movement too slow"
            return nil
        }
        
        // Add to history
        let trackPoint = TrackPoint(
            position: point,
            angle: angle,
            radius: radius,
            timestamp: timestamp,
            velocity: velocity
        )
        history.append(trackPoint)
        
        // Trim old history
        while history.count > config.historySize {
            history.removeFirst()
        }
        
        // Update debug
        debugInfo.currentAngle = angle * 180 / .pi
        debugInfo.pointCount = history.count
        
        // Check for gesture
        return analyzeGesture(timestamp: timestamp)
    }
    
    // MARK: - BMW-style Continuous Processing
    func processContinuous(point: CGPoint, timestamp: TimeInterval) -> GestureResult? {
        // Update gesture center (tracks the average position)
        updateGestureCenter(with: point)
        
        // Calculate angle from center
        let dx = point.x - gestureCenter.x
        let dy = point.y - gestureCenter.y
        let radius = hypot(dx, dy)
        let angle = atan2(dy, dx)
        
        // Ignore points too close to center (noise)
        guard radius > config.centerDeadzone else {
            return nil
        }
        
        // Calculate velocity
        let deltaTime = timestamp - lastTimestamp
        let deltaAngle = angle - lastAngle
        let velocity = deltaTime > 0 ? abs(deltaAngle) / deltaTime : 0
        
        // Update tracking variables
        lastAngle = angle
        lastTimestamp = timestamp
        
        // Check minimum velocity threshold
        guard velocity > config.velocityThreshold else {
            return nil
        }
        
        // Add to history
        let trackPoint = TrackPoint(
            position: point,
            angle: angle,
            radius: radius,
            timestamp: timestamp,
            velocity: velocity
        )
        history.append(trackPoint)
        
        // Trim old history
        while history.count > config.historySize {
            history.removeFirst()
        }
        
        // Update debug
        debugInfo.currentAngle = angle * 180 / .pi
        debugInfo.pointCount = history.count
        debugInfo.velocity = velocity
        
        // BMW-style continuous adjustment with stability check
        if history.count >= 5 {
            let recentRotation = calculateAccurateRotation()
            let stability = calculateStability()
            
            debugInfo.stability = stability
            debugInfo.accuracy = Float(stability * 0.8 + (1 - abs(velocity - 0.5)) * 0.2)
            
            if abs(recentRotation) > 0.03 && stability > config.stabilityThreshold {
                let volumeDelta = Float(recentRotation) * config.volumePerRotation / (2 * .pi)
                return GestureResult(
                    volumeDelta: volumeDelta,
                    rotationDegrees: abs(recentRotation * 180 / .pi),
                    isClockwise: recentRotation > 0,
                    confidence: Float(stability)
                )
            }
        }
        
        return nil
    }
    
    private func calculateAccurateRotation() -> CGFloat {
        guard history.count >= 5 else { return 0 }
        
        let recentPoints = Array(history.suffix(5))
        var totalRotation: CGFloat = 0
        var totalWeight: CGFloat = 0
        
        for i in 1..<recentPoints.count {
            var delta = recentPoints[i].angle - recentPoints[i-1].angle
            
            // Handle angle wraparound (-π to π)
            if delta > .pi {
                delta -= 2 * .pi
            } else if delta < -.pi {
                delta += 2 * .pi
            }
            
            // Weight by velocity and recency
            let weight = recentPoints[i].velocity * CGFloat(i)
            totalRotation += delta * weight
            totalWeight += weight
        }
        
        return totalWeight > 0 ? totalRotation / totalWeight : 0
    }
    
    private func calculateStability() -> CGFloat {
        guard history.count >= 5 else { return 0 }
        
        let recentPoints = Array(history.suffix(5))
        let velocities = recentPoints.map { $0.velocity }
        
        // Calculate velocity consistency
        let avgVelocity = velocities.reduce(0, +) / CGFloat(velocities.count)
        let variance = velocities.map { pow($0 - avgVelocity, 2) }.reduce(0, +) / CGFloat(velocities.count)
        let stdDev = sqrt(variance)
        
        // Higher stability = lower velocity variance
        let stability = max(0, 1 - stdDev / avgVelocity)
        return stability
    }
    
    private func updateGestureCenter(with newPoint: CGPoint) {
        // Exponential moving average for smooth center tracking
        let alpha: CGFloat = 0.1
        gestureCenter = CGPoint(
            x: gestureCenter.x * (1 - alpha) + newPoint.x * alpha,
            y: gestureCenter.y * (1 - alpha) + newPoint.y * alpha
        )
    }
    
    // MARK: - Gesture Analysis
    private func analyzeGesture(timestamp: TimeInterval) -> GestureResult? {
        guard history.count >= config.minPointsForGesture else {
            debugInfo.gestureState = "Collecting points (\(history.count)/\(config.minPointsForGesture))"
            return nil
        }
        
        // Check cooldown
        guard timestamp - lastGestureTime > cooldownPeriod else {
            debugInfo.gestureState = "Cooldown"
            return nil
        }
        
        // Calculate total rotation
        let rotation = calculateTotalRotation()
        debugInfo.totalRotation = rotation
        
        // Calculate circularity
        let circularity = calculateCircularity()
        debugInfo.circularity = circularity
        
        // Check duration
        let duration = history.last!.timestamp - history.first!.timestamp
        guard duration >= config.minDuration && duration <= config.maxDuration else {
            debugInfo.gestureState = "Invalid duration: \(String(format: "%.2f", duration))s"
            return nil
        }
        
        // Check circularity
        guard circularity >= config.minCircularity else {
            debugInfo.gestureState = "Not circular enough: \(String(format: "%.1f%%", circularity * 100))"
            return nil
        }
        
        // Check minimum rotation
        let rotationDegrees = abs(rotation * 180 / .pi)
        guard rotationDegrees >= config.minRotationDegrees else {
            debugInfo.gestureState = "Rotating: \(String(format: "%.0f", rotationDegrees))°"
            return nil
        }
        
        // Valid gesture detected!
        debugInfo.gestureState = "✓ Gesture: \(String(format: "%.0f", rotationDegrees))°"
        
        // Calculate volume delta
        let clampedDegrees = min(rotationDegrees, config.maxRotationDegrees)
        let rotations = clampedDegrees / 360
        let volumeDelta = Float(rotations) * config.volumePerRotation * (rotation > 0 ? 1 : -1)
        
        // Create result
        let result = GestureResult(
            volumeDelta: volumeDelta,
            rotationDegrees: rotationDegrees,
            isClockwise: rotation > 0,
            confidence: Float(circularity)
        )
        
        // Reset for next gesture
        lastGestureTime = timestamp
        history.removeAll()
        
        return result
    }
    
    private func calculateTotalRotation() -> CGFloat {
        guard history.count >= 2 else { return 0 }
        
        var totalRotation: CGFloat = 0
        
        for i in 1..<history.count {
            var delta = history[i].angle - history[i-1].angle
            
            // Handle angle wraparound (-π to π)
            if delta > .pi {
                delta -= 2 * .pi
            } else if delta < -.pi {
                delta += 2 * .pi
            }
            
            totalRotation += delta
        }
        
        return totalRotation
    }
    
    private func calculateCircularity() -> CGFloat {
        guard history.count >= 3 else { return 0 }
        
        // Method: Check how consistent the radius is
        // A perfect circle has consistent radius from center
        
        let radii = history.map { $0.radius }
        let avgRadius = radii.reduce(0, +) / CGFloat(radii.count)
        
        guard avgRadius > 0.01 else { return 0 }
        
        // Calculate variance
        let variance = radii.map { pow($0 - avgRadius, 2) }.reduce(0, +) / CGFloat(radii.count)
        let stdDev = sqrt(variance)
        
        // Lower standard deviation = more circular
        // Convert to 0-1 score (lower stdDev = higher score)
        let normalizedStdDev = stdDev / avgRadius
        let circularityScore = max(0, 1 - normalizedStdDev * 2)
        
        return circularityScore
    }
    
    // MARK: - Reset
    func reset() {
        history.removeAll()
        gestureCenter = CGPoint(x: 0.5, y: 0.5)
        isGestureActive = false
        debugInfo = DebugInfo()
    }
}
