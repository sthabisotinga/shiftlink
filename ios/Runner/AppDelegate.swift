import Flutter
import UIKit
import Vision

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "CadreFaces") {
      FaceFinder.register(messenger: registrar.messenger())
    }
  }
}

/// Finds faces in live selfie-camera frames with Apple's Vision, so the clock-in selfie can take itself.
enum FaceFinder {
  static func register(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "cadre/faces", binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      guard call.method == "detect",
        let args = call.arguments as? [String: Any],
        let data = (args["bytes"] as? FlutterStandardTypedData)?.data,
        let width = args["width"] as? Int,
        let height = args["height"] as? Int,
        let bytesPerRow = args["bytesPerRow"] as? Int
      else {
        result(FlutterMethodNotImplemented)
        return
      }
      let rotation = args["rotation"] as? Int ?? 0
      DispatchQueue.global(qos: .userInitiated).async {
        let faces = detect(data: data, width: width, height: height, bytesPerRow: bytesPerRow, rotation: rotation)
        DispatchQueue.main.async { result(faces) }
      }
    }
  }

  /// Faces as boxes from 0 to 1 in the upright picture, measured from the top-left.
  private static func detect(data: Data, width: Int, height: Int, bytesPerRow: Int, rotation: Int) -> [[String: Double]] {
    var made: CVPixelBuffer?
    let attributes = [kCVPixelBufferIOSurfacePropertiesKey: [:]] as CFDictionary
    guard CVPixelBufferCreate(kCFAllocatorDefault, width, height, kCVPixelFormatType_32BGRA, attributes, &made) == kCVReturnSuccess,
      let buffer = made
    else { return [] }
    CVPixelBufferLockBaseAddress(buffer, [])
    if let target = CVPixelBufferGetBaseAddress(buffer) {
      let targetRow = CVPixelBufferGetBytesPerRow(buffer)
      let copy = min(bytesPerRow, targetRow)
      data.withUnsafeBytes { (source: UnsafeRawBufferPointer) in
        guard let base = source.baseAddress else { return }
        for row in 0..<height where (row + 1) * bytesPerRow <= data.count {
          memcpy(target + row * targetRow, base + row * bytesPerRow, copy)
        }
      }
    }
    CVPixelBufferUnlockBaseAddress(buffer, [])

    // Frames already upright (taller than wide) need no turning.
    let orientation: CGImagePropertyOrientation
    if height >= width {
      orientation = .up
    } else {
      switch rotation {
      case 90: orientation = .right
      case 180: orientation = .down
      case 270: orientation = .left
      default: orientation = .up
      }
    }
    let request = VNDetectFaceRectanglesRequest()
    do {
      try VNImageRequestHandler(cvPixelBuffer: buffer, orientation: orientation, options: [:]).perform([request])
    } catch {
      return []
    }
    return (request.results ?? []).map { face in
      let box = face.boundingBox  // 0–1, origin at the bottom-left
      return [
        "left": Double(box.minX),
        "top": Double(1 - box.maxY),
        "width": Double(box.width),
        "height": Double(box.height),
      ]
    }
  }
}
