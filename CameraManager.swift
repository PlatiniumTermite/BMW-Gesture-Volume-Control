//
//  CameraManager.swift
//  GestureVolumeControl
//
//  Handles MacBook camera capture
//

import AVFoundation
import AppKit

final class CameraManager: NSObject {
    
    // MARK: - Properties
    private let captureSession = AVCaptureSession()
    private let videoOutput = AVCaptureVideoDataOutput()
    private let processingQueue = DispatchQueue(label: "com.gesture.camera", qos: .userInteractive)
    
    var onFrameCaptured: ((CVPixelBuffer, CMTime) -> Void)?
    
    private(set) var isRunning = false
    private(set) var hasPermission = false
    
    // MARK: - Public Methods
    func start() {
        checkPermissions { [weak self] granted in
            guard granted else {
                print("❌ Camera permission denied")
                self?.showPermissionAlert()
                return
            }
            self?.hasPermission = true
            self?.setupCamera()
        }
    }
    
    func stop() {
        processingQueue.async { [weak self] in
            self?.captureSession.stopRunning()
            self?.isRunning = false
            print("📷 Camera stopped")
        }
    }
    
    // MARK: - Permissions
    private func checkPermissions(completion: @escaping (Bool) -> Void) {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            completion(true)
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { granted in
                DispatchQueue.main.async {
                    completion(granted)
                }
            }
        case .denied, .restricted:
            completion(false)
        @unknown default:
            completion(false)
        }
    }
    
    private func showPermissionAlert() {
        DispatchQueue.main.async {
            let alert = NSAlert()
            alert.messageText = "Camera Access Required"
            alert.informativeText = "GestureVolumeControl needs camera access to detect hand gestures. Please enable it in System Preferences → Privacy & Security → Camera."
            alert.alertStyle = .warning
            alert.addButton(withTitle: "Open Settings")
            alert.addButton(withTitle: "Cancel")
            
            if alert.runModal() == .alertFirstButtonReturn {
                if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Camera") {
                    NSWorkspace.shared.open(url)
                }
            }
        }
    }
    
    // MARK: - Camera Setup
    private func setupCamera() {
        processingQueue.async { [weak self] in
            guard let self = self else { return }
            
            self.captureSession.beginConfiguration()
            self.captureSession.sessionPreset = .medium // Balance quality vs performance
            
            // Get camera
            guard let camera = self.getCamera() else {
                print("❌ No camera found")
                self.captureSession.commitConfiguration()
                return
            }
            
            // Add input
            do {
                let input = try AVCaptureDeviceInput(device: camera)
                if self.captureSession.canAddInput(input) {
                    self.captureSession.addInput(input)
                    print("✅ Camera input added: \(camera.localizedName)")
                }
            } catch {
                print("❌ Camera input error: \(error)")
                self.captureSession.commitConfiguration()
                return
            }
            
            // Add output
            self.videoOutput.alwaysDiscardsLateVideoFrames = true
            self.videoOutput.videoSettings = [
                kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA
            ]
            self.videoOutput.setSampleBufferDelegate(self, queue: self.processingQueue)
            
            if self.captureSession.canAddOutput(self.videoOutput) {
                self.captureSession.addOutput(self.videoOutput)
                print("✅ Video output configured")
            }
            
            // Set frame rate
            do {
                try camera.lockForConfiguration()
                camera.activeVideoMinFrameDuration = CMTime(value: 1, timescale: 30) // 30 FPS
                camera.activeVideoMaxFrameDuration = CMTime(value: 1, timescale: 30)
                camera.unlockForConfiguration()
            } catch {
                print("⚠️ Could not set frame rate: \(error)")
            }
            
            self.captureSession.commitConfiguration()
            self.captureSession.startRunning()
            self.isRunning = true
            
            print("📷 Camera started successfully")
        }
    }
    
    private func getCamera() -> AVCaptureDevice? {
        // Prefer FaceTime camera (built-in)
        if let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .front) {
            return device
        }
        // Fallback to any available camera
        return AVCaptureDevice.default(for: .video)
    }
}

// MARK: - AVCaptureVideoDataOutputSampleBufferDelegate
extension CameraManager: AVCaptureVideoDataOutputSampleBufferDelegate {
    
    func captureOutput(_ output: AVCaptureOutput, 
                      didOutput sampleBuffer: CMSampleBuffer, 
                      from connection: AVCaptureConnection) {
        
        guard let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else {
            return
        }
        
        let timestamp = CMSampleBufferGetPresentationTimeStamp(sampleBuffer)
        onFrameCaptured?(pixelBuffer, timestamp)
    }
    
    func captureOutput(_ output: AVCaptureOutput, 
                      didDrop sampleBuffer: CMSampleBuffer, 
                      from connection: AVCaptureConnection) {
        // Frame dropped - this is fine, we prioritize real-time processing
    }
}
