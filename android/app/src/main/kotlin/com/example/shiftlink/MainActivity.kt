package com.example.shiftlink

import com.google.mlkit.vision.common.InputImage
import com.google.mlkit.vision.face.FaceDetection
import com.google.mlkit.vision.face.FaceDetectorOptions
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    // Finds faces in live selfie-camera frames, so the clock-in selfie can take itself.
    private val faces by lazy {
        FaceDetection.getClient(
            FaceDetectorOptions.Builder()
                .setPerformanceMode(FaceDetectorOptions.PERFORMANCE_MODE_FAST)
                .setMinFaceSize(0.2f)
                .build()
        )
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "cadre/faces").setMethodCallHandler { call, result ->
            if (call.method != "detect") {
                result.notImplemented()
                return@setMethodCallHandler
            }
            try {
                val bytes = call.argument<ByteArray>("bytes")!!
                val width = call.argument<Int>("width")!!
                val height = call.argument<Int>("height")!!
                val rotation = call.argument<Int>("rotation") ?: 0
                val image = InputImage.fromByteArray(bytes, width, height, rotation, InputImage.IMAGE_FORMAT_NV21)
                val turned = rotation == 90 || rotation == 270
                val w = (if (turned) height else width).toDouble()
                val h = (if (turned) width else height).toDouble()
                faces.process(image)
                    .addOnSuccessListener { found ->
                        result.success(found.map { f ->
                            val b = f.boundingBox
                            mapOf("left" to b.left / w, "top" to b.top / h, "width" to b.width() / w, "height" to b.height() / h)
                        })
                    }
                    .addOnFailureListener { result.success(emptyList<Map<String, Double>>()) }
            } catch (e: Exception) {
                result.success(emptyList<Map<String, Double>>())
            }
        }
    }
}
