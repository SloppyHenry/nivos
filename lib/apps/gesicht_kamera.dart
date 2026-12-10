import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:camera/camera.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';

import 'gesicht.dart';

/// Face tracking with the front camera and ML Kit (Android and iOS). The picture is processed
/// in memory on the device; it is neither stored nor sent anywhere.
class KameraMimik implements MimikQuelle {
  CameraController? _kamera;
  FaceDetector? _erkennung;
  StreamController<Mimik>? _aus;
  bool _beschaeftigt = false;

  @override
  Future<Stream<Mimik>?> starten() async {
    if (!Platform.isAndroid && !Platform.isIOS) return null;
    try {
      final kameras = await availableCameras();
      final vorn = kameras.firstWhere(
        (k) => k.lensDirection == CameraLensDirection.front,
      );
      final kamera = CameraController(
        vorn,
        ResolutionPreset.medium,
        enableAudio: false,
        imageFormatGroup: Platform.isAndroid
            ? ImageFormatGroup.nv21
            : ImageFormatGroup.bgra8888,
      );
      await kamera.initialize();
      _kamera = kamera;
      _erkennung = FaceDetector(
        options: FaceDetectorOptions(
          enableClassification: true,
          enableLandmarks: true,
        ),
      );
      final aus = _aus = StreamController<Mimik>();
      await kamera.startImageStream((bild) => _bild(bild, vorn));
      return aus.stream;
    } catch (_) {
      // No camera, or the permission was refused.
      await stoppen();
      return null;
    }
  }

  Future<void> _bild(CameraImage bild, CameraDescription kamera) async {
    if (_beschaeftigt || _erkennung == null) return;
    _beschaeftigt = true;
    try {
      final gesichter = await _erkennung!.processImage(
        InputImage.fromBytes(
          bytes: bild.planes.first.bytes,
          metadata: InputImageMetadata(
            size: Size(bild.width.toDouble(), bild.height.toDouble()),
            rotation:
                InputImageRotationValue.fromRawValue(
                  kamera.sensorOrientation,
                ) ??
                InputImageRotation.rotation0deg,
            format: Platform.isAndroid
                ? InputImageFormat.nv21
                : InputImageFormat.bgra8888,
            bytesPerRow: bild.planes.first.bytesPerRow,
          ),
        ),
      );
      if (gesichter.isNotEmpty && !(_aus?.isClosed ?? true)) {
        _aus!.add(_mimik(gesichter.first));
      }
    } catch (_) {
      // A single unreadable frame is no reason to stop.
    } finally {
      _beschaeftigt = false;
    }
  }

  Mimik _mimik(Face g) {
    // Mouth opening: how far the lower lip is below the line of the mouth corners.
    final unten = g.landmarks[FaceLandmarkType.bottomMouth]?.position;
    final links = g.landmarks[FaceLandmarkType.leftMouth]?.position;
    final rechts = g.landmarks[FaceLandmarkType.rightMouth]?.position;
    var mund = 0.0;
    if (unten != null && links != null && rechts != null) {
      final breite = sqrt(
        pow(rechts.x - links.x, 2) + pow(rechts.y - links.y, 2),
      );
      final tief = sqrt(
        pow(unten.x - (links.x + rechts.x) / 2, 2) +
            pow(unten.y - (links.y + rechts.y) / 2, 2),
      );
      if (breite > 0) mund = ((tief / breite - 0.3) / 0.4).clamp(0.0, 1.0);
    }
    return Mimik(
      laecheln: g.smilingProbability ?? 0,
      augeLinks: g.leftEyeOpenProbability ?? 1,
      augeRechts: g.rightEyeOpenProbability ?? 1,
      mund: mund,
      neigung: g.headEulerAngleZ ?? 0,
    );
  }

  @override
  Future<void> stoppen() async {
    final kamera = _kamera;
    _kamera = null;
    await kamera?.dispose();
    await _erkennung?.close();
    _erkennung = null;
    await _aus?.close();
    _aus = null;
  }
}
