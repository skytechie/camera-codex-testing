//
//  CameraSession.swift
//  Camera
//
//  Created by steve on 10/22/25.
//

import AVFoundation
import UIKit

final class CameraSession: NSObject {
    let session = AVCaptureSession()
    private let sessionQueue = DispatchQueue(label: "camera.session.queue")
    private let photoOutput = AVCapturePhotoOutput()
    private var videoDeviceInput: AVCaptureDeviceInput?
    // Retain delegate for the duration of a capture
    private var inFlightPhotoCaptureDelegate: PhotoCaptureDelegate?

    override init() {
        super.init()
        session.sessionPreset = .photo
    }

    func configureSession() async throws {
        try await withCheckedThrowingContinuation { (cont: CheckedContinuation<Void, Error>) in
            sessionQueue.async {
                do {
                    self.session.beginConfiguration()

                    // Input
                    let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back)
                    guard let device else { throw CameraError.noCameraDevice }
                    let input = try AVCaptureDeviceInput(device: device)

                    if self.session.canAddInput(input) {
                        self.session.addInput(input)
                        self.videoDeviceInput = input
                    } else {
                        throw CameraError.cannotAddInput
                    }

                    // Output
                    if self.session.canAddOutput(self.photoOutput) {
                        self.session.addOutput(self.photoOutput)

                        // iOS 17+: defaults to maximum dimensions automatically.
                        if #available(iOS 17.0, *) {
                            // No explicit setting needed.
                        } else if #available(iOS 16.0, *) {
                            // On iOS 16 we will set settings.maxPhotoDimensions per capture.
                            // Ensure legacy high-res flag is OFF (not needed here).
                            self.photoOutput.isHighResolutionCaptureEnabled = false
                        } else {
                            // iOS 15 and earlier need the legacy high-res capture flag on the output.
                            self.photoOutput.isHighResolutionCaptureEnabled = true
                        }
                    } else {
                        throw CameraError.cannotAddPhotoOutput
                    }

                    self.session.commitConfiguration()
                    cont.resume(returning: ())
                } catch {
                    self.session.commitConfiguration()
                    cont.resume(throwing: error)
                }
            }
        }
    }

    func startRunning() {
        sessionQueue.async {
            if !self.session.isRunning {
                self.session.startRunning()
            }
        }
    }

    func stopRunning() {
        sessionQueue.async {
            if self.session.isRunning {
                self.session.stopRunning()
            }
        }
    }

    func capturePhoto() async throws -> UIImage {
        try await withCheckedThrowingContinuation { (cont: CheckedContinuation<UIImage, Error>) in
            let settings = AVCapturePhotoSettings()
            configure(settings: settings, for: photoOutput)

            settings.flashMode = .auto

            let completion: (Result<UIImage, Error>) -> Void = { [weak self] result in
                // Clear strong reference before resuming
                self?.inFlightPhotoCaptureDelegate = nil
                switch result {
                case .success(let image):
                    cont.resume(returning: image)
                case .failure(let error):
                    cont.resume(throwing: error)
                }
            }

            let delegate = PhotoCaptureDelegate(completion: completion)

            // Retain delegate for duration of capture
            self.inFlightPhotoCaptureDelegate = delegate
            self.photoOutput.capturePhoto(with: settings, delegate: delegate)
        }
    }

    private func configure(settings: AVCapturePhotoSettings, for output: AVCapturePhotoOutput) {
        // Configure for highest quality without tripping runtime assertions.
        if #available(iOS 17.0, *) {
            // iOS 17+: leaving maxPhotoDimensions unset uses maximum automatically.
        } else if #available(iOS 16.0, *) {
            // iOS 16: directly assign the maximum supported dimensions.
            settings.maxPhotoDimensions = output.maxPhotoDimensions
            // Do NOT set settings.isHighResolutionPhotoEnabled on iOS 16.
        } else {
            // iOS 15 and earlier: use legacy high-resolution flag on settings.
            settings.isHighResolutionPhotoEnabled = true
        }
    }
}

private final class PhotoCaptureDelegate: NSObject, AVCapturePhotoCaptureDelegate {
    private let completion: (Result<UIImage, Error>) -> Void

    init(completion: @escaping (Result<UIImage, Error>) -> Void) {
        self.completion = completion
    }

    func photoOutput(_ output: AVCapturePhotoOutput,
                     didFinishProcessingPhoto photo: AVCapturePhoto,
                     error: Error?) {
        if let error {
            completion(.failure(error))
            return
        }
        guard let data = photo.fileDataRepresentation(),
              let image = UIImage(data: data) else {
            completion(.failure(CameraError.cannotCreateImage))
            return
        }
        completion(.success(image))
    }

    func photoOutput(_ output: AVCapturePhotoOutput,
                     didFinishCaptureFor resolvedSettings: AVCaptureResolvedPhotoSettings,
                     error: Error?) {
        // No-op: completion handled in didFinishProcessingPhoto
    }
}

enum CameraError: LocalizedError {
    case noCameraDevice
    case cannotAddInput
    case cannotAddPhotoOutput
    case cannotCreateImage

    var errorDescription: String? {
        switch self {
        case .noCameraDevice: return "No camera device available."
        case .cannotAddInput: return "Cannot add camera input."
        case .cannotAddPhotoOutput: return "Cannot add photo output."
        case .cannotCreateImage: return "Failed to create image from capture."
        }
    }
}

