//
//  SimpleDebugView.swift
//  GestureVolumeControl
//
//  Simplified debug visualization window
//

import SwiftUI

struct SimpleDebugView: View {
    @ObservedObject var engine: SimpleGestureEngine
    @State private var timer = Timer.publish(every: 0.1, on: .main, in: .common).autoconnect()
    
    var body: some View {
        VStack(spacing: 20) {
            // Header
            HStack {
                Image(systemName: "hand.raised.circle.fill")
                    .font(.largeTitle)
                    .foregroundColor(engine.handDetected ? .green : .gray)
                
                VStack(alignment: .leading) {
                    Text("🎛️ BMW Gesture Control")
                        .font(.headline)
                    Text(engine.isRunning ? "Running" : "Stopped")
                        .font(.caption)
                        .foregroundColor(engine.isRunning ? .green : .red)
                }
                
                Spacer()
            }
            .padding()
            .background(Color.gray.opacity(0.1))
            .cornerRadius(10)
            
            // Status
            GroupBox("Status") {
                VStack(alignment: .leading, spacing: 8) {
                    StatusRow(label: "Camera", value: engine.isRunning ? "Active" : "Inactive",
                              color: engine.isRunning ? .green : .red)
                    StatusRow(label: "Hand", value: engine.handDetected ? "Detected" : "Not Found",
                              color: engine.handDetected ? .green : .orange)
                    StatusRow(label: "Last Gesture", value: engine.lastGestureDirection,
                              color: .blue)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 4)
            }
            
            // Volume
            GroupBox("Volume") {
                VStack(spacing: 10) {
                    HStack {
                        Image(systemName: "speaker.fill")
                        ProgressView(value: Double(engine.currentVolume))
                            .progressViewStyle(.linear)
                        Image(systemName: "speaker.wave.3.fill")
                    }
                    
                    Text("\(Int(engine.currentVolume * 100))%")
                        .font(.title)
                        .fontWeight(.bold)
                }
                .padding(.vertical, 4)
            }
            
            // Debug Info
            GroupBox("BMW Gesture Detection") {
                Text(engine.debugText.isEmpty ? "Waiting for hand..." : engine.debugText)
                    .font(.system(.body, design: .monospaced))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 4)
            }
            
            // Instructions
            GroupBox("BMW Instructions") {
                VStack(alignment: .leading, spacing: 4) {
                    Label("Hold your hand in front of camera", systemImage: "hand.raised")
                    Label("Extend index finger", systemImage: "hand.point.up.left")
                    Label("Make circular motion", systemImage: "arrow.triangle.2.circlepath")
                    Label("Clockwise = Volume Up", systemImage: "speaker.plus")
                    Label("Counter-clockwise = Volume Down", systemImage: "speaker.minus")
                    Label("🎛️ BMW-style precision control", systemImage: "car.fill")
                        .foregroundColor(.blue)
                }
                .font(.caption)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 4)
            }
            
            Spacer()
        }
        .padding()
        .frame(minWidth: 400, minHeight: 450)
        .onReceive(timer) { _ in
            // Refresh
        }
    }
}

struct StatusRow: View {
    let label: String
    let value: String
    let color: Color
    
    var body: some View {
        HStack {
            Text(label)
                .foregroundColor(.secondary)
            Spacer()
            Text(value)
                .fontWeight(.medium)
                .foregroundColor(color)
        }
    }
}

struct SimpleDebugView_Previews: PreviewProvider {
    static var previews: some View {
        SimpleDebugView(engine: SimpleGestureEngine())
    }
}
