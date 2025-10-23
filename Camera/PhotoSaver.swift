//
//  PhotoSaver.swift
//  Camera
//
//  Created by steve on 10/22/25.
//

import Photos
import UIKit

enum PhotoSaveError: LocalizedError {
    case notAuthorized
    case saveFailed

    var errorDescription: String? {
        switch self {
        case .notAuthorized: return "Not authorized to save to Photos."
        case .saveFailed: return "Failed to save photo."
        }
    }
}

struct PhotoSaver {
    static func requestAddOnlyAuthorization() async -> PHAuthorizationStatus {
        await withCheckedContinuation { cont in
            PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
                cont.resume(returning: status)
            }
        }
    }

    static func save(_ image: UIImage) async throws {
        let status = PHPhotoLibrary.authorizationStatus(for: .addOnly)
        guard status == .authorized || status == .limited else {
            throw PhotoSaveError.notAuthorized
        }

        try await withCheckedThrowingContinuation { (cont: CheckedContinuation<Void, Error>) in
            PHPhotoLibrary.shared().performChanges({
                PHAssetChangeRequest.creationRequestForAsset(from: image)
            }) { success, error in
                if let error {
                    cont.resume(throwing: error)
                    return
                }
                guard success else {
                    cont.resume(throwing: PhotoSaveError.saveFailed)
                    return
                }
                cont.resume(returning: ())
            }
        }
    }
}
