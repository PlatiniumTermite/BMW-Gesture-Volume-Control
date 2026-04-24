//
//  DebugView.swift
//  GestureVolumeControl
//
//  Debug visualization window
//

import SwiftUI

struct DebugView: View {
    @ObservedObject var engine: GestureEngine
    @State private var timer = Timer.publish(every: 0.1, on: .main, in: .common).autoconnect()
    @State private var refreshTrigger = false
    
    var body: some View {
        VStack(spacing: 20) {
            // Header
            HStack {
                Image(systemName: "brain.head.profile")
                    .font(.largeTitle)
                    .foregroundColor(engine.handDetected ? .green : .gray)
                
                VStack(alignment: .leading) {
                    Text("BMW ML Gesture Control")
                        .font(.headline)
                    HStack {
                        Text(engine.isRunning ? "Running" : "Stopped")
                            .font(.caption)
                            .foregroundColor(engine.isRunning ? .green : .red)
                        Text("•")
                            .foregroundColor(.secondary)
                        Text(engine.useAdvancedMode ? "🧠 ML Mode" : "🎛️ Traditional")
                            .font(.caption)
                            .foregroundColor(engine.useAdvancedMode ? .blue : .orange)
                    }
                }
                
                Spacer()
                
                // Toggle ML Mode
                Button(action: {
                    engine.toggleAdvancedMode()
                }) {
                    Text(engine.useAdvancedMode ? "🧠" : "🎛️")
                        .font(.title2)
                }
                .buttonStyle(.bordered)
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
                    StatusRow(label: "Mode", value: engine.useAdvancedMode ? "Deep Learning" : "Traditional",
                              color: engine.useAdvancedMode ? .purple : .cyan)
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
            
            // ML & Advanced Info
            if engine.useAdvancedMode {
                GroupBox("🧠 Deep Learning Metrics") {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Neural Network: Active")
                            .foregroundColor(.green)
                        Text("Kalman Filter: Active")
                            .foregroundColor(.green)
                        Text("BMW Patterns: Loaded")
                            .foregroundColor(.green)
                        Text("Ensemble Decision: Active")
                            .foregroundColor(.blue)
                    }
                    .font(.system(.caption, design: .monospaced))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 4)
                }
            }
            
            // Debug Info
            GroupBox("Gesture Detection") {
                Text(engine.debugText.isEmpty ? "Waiting for hand..." : engine.debugText)
                    .font(.system(.body, design: .monospaced))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 4)
            }
            
            // Instructions
            GroupBox("Instructions") {
                VStack(alignment: .leading, spacing: 4) {
                    Label("Hold your hand in front of camera", systemImage: "hand.raised")
                    Label("Extend index finger", systemImage: "hand.point.up.left")
                    Label("Make circular motion", systemImage: "arrow.triangle.2.circlepath")
                    Label("Clockwise = Volume Up", systemImage: "speaker.plus")
                    Label("Counter-clockwise = Volume Down", systemImage: "speaker.minus")
                    if engine.useAdvancedMode {
                        Label("🧠 ML Mode: Enhanced accuracy", systemImage: "brain.head.profile")
                            .foregroundColor(.blue)
                    }
                }
                .font(.caption)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 4)
            }
            
            Spacer()
        }
        .padding()
        .frame(minWidth: 400, minHeight: 550)
        .onReceive(timer) { _ in
            refreshTrigger.toggle()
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

struct DebugView_Previews: PreviewProvider {
    static var previews: some View {
        DebugView(engine: GestureEngine())
    }
}
