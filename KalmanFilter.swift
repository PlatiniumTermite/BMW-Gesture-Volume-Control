//
//  KalmanFilter.swift
//  GestureVolumeControl
//
//  Advanced Kalman filtering for precise gesture tracking
//

import Foundation
import CoreGraphics
import QuartzCore

// MARK: - Kalman Filter State
struct KalmanState {
    var position: CGPoint
    var velocity: CGPoint
    var acceleration: CGPoint
    var covariance: [[Float]]
    var timestamp: TimeInterval
}

// MARK: - Advanced Kalman Filter
final class KalmanFilter {
    
    // MARK: - Properties
    private var state: KalmanState
    private let processNoise: Float
    private let measurementNoise: Float
    private let initialState: KalmanState
    
    // BMW-specific parameters
    private let bmwProcessNoise: Float = 0.01
    private let bmwMeasurementNoise: Float = 0.1
    private let predictionSteps: Int = 5
    
    // MARK: - Initialization
    init(initialPosition: CGPoint = CGPoint(x: 0.5, y: 0.5)) {
        self.processNoise = bmwProcessNoise
        self.measurementNoise = bmwMeasurementNoise
        
        self.initialState = KalmanState(
            position: initialPosition,
            velocity: CGPoint.zero,
            acceleration: CGPoint.zero,
            covariance: [
                [measurementNoise, 0, 0],
                [0, measurementNoise, 0],
                [0, 0, measurementNoise]
            ],
            timestamp: CACurrentMediaTime()
        )
        
        self.state = initialState
    }
    
    // MARK: - Prediction
    func predict(dt: TimeInterval) -> KalmanState {
        // State transition matrix (constant acceleration model)
        let dtFloat = Float(dt)
        let dt2 = dtFloat * dtFloat
        let dt3 = dt2 * dtFloat / 2
        
        // Predict position: x = x0 + v*dt + 0.5*a*dt^2
        let predictedPosition = CGPoint(
            x: state.position.x + CGFloat(state.velocity.x * dtFloat + state.acceleration.x * dt3),
            y: state.position.y + CGFloat(state.velocity.y * dtFloat + state.acceleration.y * dt3)
        )
        
        // Predict velocity: v = v0 + a*dt
        let predictedVelocity = CGPoint(
            x: state.velocity.x + CGFloat(state.acceleration.x * dtFloat),
            y: state.velocity.y + CGFloat(state.acceleration.y * dtFloat)
        )
        
        // Predict acceleration (assumed constant)
        let predictedAcceleration = state.acceleration
        
        // Predict covariance
        let predictedCovariance = predictCovariance(dt: dtFloat)
        
        return KalmanState(
            position: predictedPosition,
            velocity: predictedVelocity,
            acceleration: predictedAcceleration,
            covariance: predictedCovariance,
            timestamp: state.timestamp + dt
        )
    }
    
    private func predictCovariance(dt: Float) -> [[Float]] {
        let dt2 = dt * dt
        let dt3 = dt2 * dt / 2
        let dt4 = dt2 * dt2 / 4
        
        // State transition matrix
        let F = [
            [1, dt, dt3],
            [0, 1, dt],
            [0, 0, 1]
        ]
        
        // Process noise matrix
        let Q = [
            [processNoise * dt4, 0, 0],
            [0, processNoise * dt2, 0],
            [0, 0, processNoise]
        ]
        
        // P = F * P * F^T + Q
        var predictedCovariance = [[Float]](repeating: [Float](repeating: 0, count: 3), count: 3)
        
        for i in 0..<3 {
            for j in 0..<3 {
                for k in 0..<3 {
                    for l in 0..<3 {
                        predictedCovariance[i][j] += F[i][k] * state.covariance[k][l] * F[j][l]
                    }
                }
                predictedCovariance[i][j] += Q[i][j]
            }
        }
        
        return predictedCovariance
    }
    
    // MARK: - Update
    func update(measurement: CGPoint, timestamp: TimeInterval) -> KalmanState {
        let dt = timestamp - state.timestamp
        var predictedState = predict(dt: dt)
        
        // Measurement matrix (we only measure position)
        let H = [[1, 0, 0], [0, 1, 0]]
        let measurementVector = [Float(measurement.x), Float(measurement.y)]
        
        // Innovation (residual)
        let innovation = [
            measurementVector[0] - Float(predictedState.position.x),
            measurementVector[1] - Float(predictedState.position.y)
        ]
        
        // Innovation covariance
        let S = calculateInnovationCovariance(H: H, predictedCovariance: predictedState.covariance)
        
        // Kalman gain
        let K = calculateKalmanGain(H: H, S: S, predictedCovariance: predictedState.covariance)
        
        // Update state
        let updatedState = updateStateWithKalmanGain(
            predictedState: predictedState,
            K: K,
            innovation: innovation,
            H: H
        )
        
        return updatedState
    }
    
    private func calculateInnovationCovariance(H: [[Float]], predictedCovariance: [[Float]]) -> [[Float]] {
        // S = H * P * H^T + R
        var S = [[Float]](repeating: [Float](repeating: 0, count: 2), count: 2)
        
        for i in 0..<2 {
            for j in 0..<2 {
                for k in 0..<3 {
                    for l in 0..<3 {
                        S[i][j] += H[i][k] * predictedCovariance[k][l] * H[j][l]
                    }
                }
                // Add measurement noise
                S[i][j] += (i == j) ? measurementNoise : 0
            }
        }
        
        return S
    }
    
    private func calculateKalmanGain(H: [[Float]], S: [[Float]], predictedCovariance: [[Float]]) -> [[Float]] {
        // K = P * H^T * S^-1
        var K = [[Float]](repeating: [Float](repeating: 0, count: 2), count: 3)
        
        // Calculate S inverse (2x2 matrix)
        let det = S[0][0] * S[1][1] - S[0][1] * S[1][0]
        guard abs(det) > 0.0001 else { return K }
        
        let S_inv = [
            [S[1][1] / det, -S[0][1] / det],
            [-S[1][0] / det, S[0][0] / det]
        ]
        
        // K = P * H^T * S^-1
        for i in 0..<3 {
            for j in 0..<2 {
                for k in 0..<3 {
                    for l in 0..<2 {
                        K[i][j] += predictedCovariance[i][k] * H[l][k] * S_inv[j][l]
                    }
                }
            }
        }
        
        return K
    }
    
    private func updateStateWithKalmanGain(
        predictedState: KalmanState,
        K: [[Float]],
        innovation: [Float],
        H: [[Float]]
    ) -> KalmanState {
        
        // Update position: x = x_pred + K * innovation
        let updatedPosition = CGPoint(
            x: CGFloat(Float(predictedState.position.x) + K[0][0] * innovation[0] + K[0][1] * innovation[1]),
            y: CGFloat(Float(predictedState.position.y) + K[1][0] * innovation[0] + K[1][1] * innovation[1])
        )
        
        // Update velocity and acceleration
        let updatedVelocity = CGPoint(
            x: CGFloat(Float(predictedState.velocity.x) + K[2][0] * innovation[0] + K[2][1] * innovation[1]),
            y: CGFloat(Float(predictedState.velocity.y) + K[2][0] * innovation[0] + K[2][1] * innovation[1])
        )
        
        // Update covariance: P = (I - K*H) * P
        var updatedCovariance = [[Float]](repeating: [Float](repeating: 0, count: 3), count: 3)
        
        for i in 0..<3 {
            for j in 0..<3 {
                for k in 0..<3 {
                    var khTerm: Float = 0
                    for l in 0..<2 {
                        khTerm += K[i][l] * H[l][k]
                    }
                    updatedCovariance[i][j] += (Float(i == j ? 1 : 0) - khTerm) * predictedState.covariance[k][j]
                }
            }
        }
        
        return KalmanState(
            position: updatedPosition,
            velocity: updatedVelocity,
            acceleration: predictedState.acceleration,
            covariance: updatedCovariance,
            timestamp: predictedState.timestamp
        )
    }
    
    // MARK: - BMW-Specific Methods
    func getSmoothedPosition() -> CGPoint {
        return state.position
    }
    
    func getSmoothedVelocity() -> CGPoint {
        return state.velocity
    }
    
    func getPredictedPosition(stepsAhead: Int = 5) -> CGPoint {
        let dt = TimeInterval(stepsAhead) * 0.016 // 60 FPS prediction
        let predicted = predict(dt: dt)
        return predicted.position
    }
    
    func getConfidence() -> Float {
        // Calculate confidence based on covariance
        let positionVariance = state.covariance[0][0] + state.covariance[1][1]
        let normalizedVariance = min(1.0, positionVariance / measurementNoise)
        return max(0.0, 1.0 - normalizedVariance)
    }
    
    func reset(newPosition: CGPoint) {
        state = KalmanState(
            position: newPosition,
            velocity: CGPoint.zero,
            acceleration: CGPoint.zero,
            covariance: [
                [measurementNoise, 0, 0],
                [0, measurementNoise, 0],
                [0, 0, measurementNoise]
            ],
            timestamp: CACurrentMediaTime()
        )
    }
    
    // MARK: - Advanced Features
    func detectAnomaly(measurement: CGPoint) -> Bool {
        let distance = hypot(
            measurement.x - state.position.x,
            measurement.y - state.position.y
        )
        
        // Consider it anomalous if it's too far from predicted position
        let threshold = 3.0 * sqrt(Double(state.covariance[0][0] + state.covariance[1][1]))
        return distance > threshold
    }
    
    func adaptiveNoiseAdjustment(measurements: [CGPoint]) {
        guard measurements.count >= 10 else { return }
        
        // Calculate measurement noise from recent data
        var totalError: Float = 0
        for measurement in measurements {
            let predicted = predict(dt: 0.016)
            let error = hypot(
                measurement.x - predicted.position.x,
                measurement.y - predicted.position.y
            )
            totalError += Float(error * error)
        }
        
        let avgError = totalError / Float(measurements.count)
        // Adjust measurement noise based on observed error
        // (This would normally be done in a more sophisticated way)
    }
}
