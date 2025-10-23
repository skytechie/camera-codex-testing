//
//  ContentView.swift
//  Camera
//
//  Created by steve on 10/22/25.
//

import SwiftUI
import AVFoundation

private extension EnvironmentValues {
    var isXcodePreview: Bool {
        ProcessInfo.processInfo.environment["XCODE_RUNNING_FOR_PREVIEWS"] == "1"
    }
}

struct ContentView: View {
    @StateObject private var viewModel = CameraViewModel()
    private let isPreview = ProcessInfo.processInfo.environment["XCODE_RUNNING_FOR_PREVIEWS"] == "1"

    var body: some View {
        ZStack {
            if isPreview {
                // Placeholder for Xcode canvas to avoid using camera hardware
                Color.black.ignoresSafeArea()
                VStack {
                    Image(systemName: "camera.viewfinder")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 120, height: 120)
                        .foregroundStyle(.white.opacity(0.8))
                    Text("Camera Preview")
                        .foregroundStyle(.white.opacity(0.8))
                        .padding(.top, 8)
                }
            } else if let session = viewModel.session {
                CameraPreviewView(session: session)
                    .ignoresSafeArea()
                    .onAppear {
                        viewModel.startSession()
                    }
                    .onDisappear {
                        viewModel.stopSession()
                    }
            } else {
                Color.black.ignoresSafeArea()
            }

            VStack {
                Spacer()
                HStack {
                    Spacer()

                    Button {
                        if !isPreview {
                            Task { await viewModel.capturePhoto() }
                        }
                    } label: {
                        ZStack {
                            Circle()
                                .strokeBorder(Color.white.opacity(0.8), lineWidth: 4)
                                .frame(width: 80, height: 80)
                            Circle()
                                .fill(Color.white)
                                .frame(width: 64, height: 64)
                        }
                    }
                    .padding(.bottom, 32)
                    .disabled(isPreview || !viewModel.isReady || viewModel.isSaving)
                    .opacity(isPreview ? 1 : (viewModel.isReady ? 1 : 0.5))

                    Spacer()
                }
            }
        }
        // Avoid kicking off permissions/session work in the preview host
        .task {
            if !isPreview {
                await viewModel.requestPermissionsIfNeeded()
            }
        }
        .alert(item: $viewModel.errorMessage) { message in
            Alert(title: Text("Error"), message: Text(message.text), dismissButton: .default(Text("OK")))
        }
    }
}

#Preview {
    ContentView()
}
