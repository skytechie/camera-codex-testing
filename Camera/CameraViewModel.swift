//
//  CameraViewModel.swift
//  Camera
//
//  Created by steve on 10/22/25.
//

import Foundation
import AVFoundation
import Photos
import UIKit
import Combine

@MainActor
final class CameraViewModel: ObservableObject {
    @Published var session: AVCaptureSession?
    @Published var isReady = false
    @Published var isSaving = false
    @Published var errorMessage: IdentifiableMessage?

    private let cameraSession = CameraSession()

    func requestPermissionsIfNeeded() async {
        // Camera permission
        let cameraStatus = AVCaptureDevice.authorizationStatus(for: .video)
        switch cameraStatus {
        case .authorized:
            break
        case .notDetermined:
            let granted = await withCheckedContinuation { cont in
                AVCaptureDevice.requestAccess(for: .video) { cont.resume(returning: $0) }
            }
            if !granted {
                errorMessage = IdentifiableMessage("Camera access denied.")
                return
            }
        default:
            errorMessage = IdentifiableMessage("Camera access denied.")
            return
        }

        // Photos add-only permission (we can also request on first save attempt)
        let photosStatus = PHPhotoLibrary.authorizationStatus(for: .addOnly)
        if photosStatus == .notDetermined {
            _ = await PhotoSaver.requestAddOnlyAuthorization()
        }

        do {
            try await cameraSession.configureSession()
            session = cameraSession.session
            isReady = true
        } catch {
            errorMessage = IdentifiableMessage(error.localizedDescription)
        }
    }

    func startSession() {
        cameraSession.startRunning()
    }

    func stopSession() {
        cameraSession.stopRunning()
    }

    func capturePhoto() async {
        guard isReady else { return }
        do {
            let image = try await cameraSession.capturePhoto()
            isSaving = true
            defer { isSaving = false }
            // Request Photos add-only if still not authorized
            let status = PHPhotoLibrary.authorizationStatus(for: .addOnly)
            if status == .notDetermined {
                _ = await PhotoSaver.requestAddOnlyAuthorization()
            }
            try await PhotoSaver.save(image)
        } catch {
            errorMessage = IdentifiableMessage(error.localizedDescription)
        }
    }
}

struct IdentifiableMessage: Identifiable {
    let id = UUID()
    let text: String
    init(_ text: String) { self.text = text }
}
