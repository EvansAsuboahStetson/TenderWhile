import PhotosUI
import SwiftUI
import Vision

struct BelongingPhoto: Sendable {
  let original: Data
  let cutout: Data?

  // Bake orientation into a small, metadata-free image before running Vision.
  static func prepare(_ bytes: Data) throws -> Self {
    guard let source = CGImageSourceCreateWithData(bytes as CFData, nil),
      let image = CGImageSourceCreateThumbnailAtIndex(
        source, 0,
        [
          kCGImageSourceCreateThumbnailFromImageAlways: true,
          kCGImageSourceCreateThumbnailWithTransform: true,
          kCGImageSourceThumbnailMaxPixelSize: 512,
        ] as CFDictionary),
      let original = UIImage(cgImage: image).jpegData(compressionQuality: 0.9)
    else { throw CocoaError(.fileReadCorruptFile) }
    let request = VNGenerateForegroundInstanceMaskRequest()
    let handler = VNImageRequestHandler(cgImage: image)
    do {
      try handler.perform([request])
      guard let mask = request.results?.first, !mask.allInstances.isEmpty else {
        return Self(original: original, cutout: nil)
      }
      let buffer = try mask.generateMaskedImage(
        ofInstances: mask.allInstances, from: handler, croppedToInstancesExtent: true)
      let subject = CIImage(cvPixelBuffer: buffer)
      let context = CIContext()
      if let cg = context.createCGImage(
        subject, from: subject.extent, format: .RGBA8, colorSpace: CGColorSpaceCreateDeviceRGB()),
        let png = UIImage(cgImage: cg).pngData(), png.count <= 1_250_000
      {
        return Self(original: original, cutout: png)
      }
    } catch {
      // Some devices and images cannot supply a foreground mask.
    }
    return Self(original: original, cutout: nil)
  }
}

struct BelongingCamera: UIViewControllerRepresentable {
  let finish: (Data?) -> Void

  func makeCoordinator() -> Coordinator { Coordinator(finish) }
  func makeUIViewController(context: Context) -> UIImagePickerController {
    let picker = UIImagePickerController()
    picker.sourceType = .camera
    picker.delegate = context.coordinator
    return picker
  }
  func updateUIViewController(_ controller: UIImagePickerController, context: Context) {}

  @MainActor
  final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate
  {
    let finish: (Data?) -> Void
    init(_ finish: @escaping (Data?) -> Void) { self.finish = finish }
    func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { finish(nil) }
    func imagePickerController(
      _ picker: UIImagePickerController,
      didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]
    ) {
      finish((info[.originalImage] as? UIImage)?.jpegData(compressionQuality: 0.92))
    }
  }
}
