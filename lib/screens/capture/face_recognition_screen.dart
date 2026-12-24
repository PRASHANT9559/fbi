/// Offline face detection with ML Kit (no cloud, no identity claim).
///
/// The photo is decoded locally, ML Kit returns real face boxes and attributes,
/// and the detected faces are cropped on-device. ML Kit does not produce a
/// 512-D identity embedding, so this screen never shows a match percentage or a
/// name. Crops and their SHA-256 manifest are written only when the operator
/// asks for them.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'package:fbi_intel/theme/fbi_theme.dart';

class FaceRecognitionScreen extends StatefulWidget {
  const FaceRecognitionScreen({
    super.key,
    this.onBack,
    this.onCapture,
    this.onAttachToCase,
    this.onAutoLink,
  });

  final VoidCallback? onBack;
  final VoidCallback? onCapture;
  final VoidCallback? onAttachToCase;
  final VoidCallback? onAutoLink;

  @override
  State<FaceRecognitionScreen> createState() => _FaceRecognitionScreenState();
}

class _FaceRecognitionScreenState extends State<FaceRecognitionScreen> {
  final ImagePicker _picker = ImagePicker();

  late final FaceDetector _detector = FaceDetector(
    options: FaceDetectorOptions(
      performanceMode: FaceDetectorMode.accurate,
      enableClassification: true,
      minFaceSize: 0.1,
    ),
  );

  Uint8List? _displayBytes;
  Size? _imageSize;
  List<Face> _faces = const <Face>[];
  List<Uint8List> _crops = const <Uint8List>[];
  String? _error;
  String? _status;
  bool _busy = false;

  @override
  void dispose() {
    _detector.close();
    super.dispose();
  }

  Future<void> _pick(ImageSource source) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
      _status = null;
    });

    XFile? picked;
    try {
      picked = await _picker.pickImage(
        source: source,
        maxWidth: 2000,
        imageQuality: 95,
      );
      if (picked == null) {
        if (!mounted) return;
        setState(() => _busy = false);
        return;
      }

      final bytes = await picked.readAsBytes();
      final decoded = img.decodeImage(bytes);
      if (decoded == null) {
        throw const FormatException('The selected image could not be decoded.');
      }
      final oriented = img.bakeOrientation(decoded);
      final display = Uint8List.fromList(img.encodeJpg(oriented, quality: 92));

      final faces = await _detector.processImage(
        InputImage.fromFilePath(picked.path),
      );
      final crops = _cropFaces(oriented, faces);

      if (!mounted) return;
      setState(() {
        _busy = false;
        _displayBytes = display;
        _imageSize = Size(
          oriented.width.toDouble(),
          oriented.height.toDouble(),
        );
        _faces = faces;
        _crops = crops;
        _status = faces.isEmpty
            ? 'NO FACE DETECTED IN THIS IMAGE'
            : '${faces.length} FACE(S) DETECTED · ${crops.length} CROP(S) READY';
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = 'Face detection failed: $error';
      });
    }
  }

  List<Uint8List> _cropFaces(img.Image source, List<Face> faces) {
    final crops = <Uint8List>[];
    for (final face in faces.take(8)) {
      final box = face.boundingBox;
      final left = box.left
          .round()
          .clamp(0, math.max(0, source.width - 1))
          .toInt();
      final top = box.top
          .round()
          .clamp(0, math.max(0, source.height - 1))
          .toInt();
      final width = box.width
          .round()
          .clamp(1, math.max(1, source.width - left))
          .toInt();
      final height = box.height
          .round()
          .clamp(1, math.max(1, source.height - top))
          .toInt();
      try {
        final crop = img.copyCrop(
          source,
          x: left,
          y: top,
          width: width,
          height: height,
        );
        crops.add(Uint8List.fromList(img.encodeJpg(crop, quality: 90)));
      } catch (_) {
        // A box that falls outside the image is skipped instead of cropped
        // with invented pixels.
      }
    }
    return crops;
  }

  Future<void> _saveCrops() async {
    if (_crops.isEmpty || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final base = await getApplicationSupportDirectory();
      final directory = Directory(p.join(base.path, 'face_crops'));
      if (!await directory.exists()) {
        await directory.create(recursive: true);
      }
      final stamp = DateTime.now().toUtc().toIso8601String().replaceAll(
        ':',
        '-',
      );
      final manifest = <Map<String, String>>[];
      for (var i = 0; i < _crops.length; i++) {
        final bytes = _crops[i];
        final file = File(p.join(directory.path, '${stamp}_face_$i.jpg'));
        await file.writeAsBytes(bytes, flush: true);
        manifest.add(<String, String>{
          'file': file.path,
          'sha256': sha256.convert(bytes).toString(),
        });
      }
      final manifestFile = File(
        p.join(directory.path, '${stamp}_manifest.json'),
      );
      await manifestFile.writeAsString(
        const JsonEncoder.withIndent('  ').convert(manifest),
        flush: true,
      );
      if (!mounted) return;
      setState(() {
        _busy = false;
        _status = 'SAVED ${_crops.length} CROP(S) + SHA-256 MANIFEST';
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = 'Could not save crops: $error';
      });
    }
  }

  void _actOrNotify(BuildContext context, VoidCallback? callback) {
    if (callback != null) {
      callback();
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('This module is not connected in this build.'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: FbiColors.bgBase,
      body: SafeArea(
        child: Column(
          children: [
            TacticalHeader(
              title: 'OFFLINE FACE DETECTION',
              subtitle: 'ML Kit on-device · boxes, crops & attributes',
              onBack: widget.onBack,
              actions: [
                TacticalBadge(
                  text: _faces.isEmpty ? 'NO FACE' : '${_faces.length} FACE(S)',
                  color: _faces.isEmpty
                      ? FbiColors.textMuted
                      : FbiColors.successGreen,
                  icon: Icons.face,
                ),
              ],
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(FbiSpacing.spaceMd),
                children: [
                  _viewport(),
                  const SizedBox(height: 12),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: TacticalButton(
                          text: 'Camera',
                          icon: Icons.camera_alt,
                          enabled: !_busy,
                          onClick: () => _pick(ImageSource.camera),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TacticalButton(
                          text: 'Gallery',
                          icon: Icons.photo_library,
                          isPrimary: false,
                          enabled: !_busy,
                          onClick: () => _pick(ImageSource.gallery),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TacticalButton(
                          text: 'Save crops',
                          icon: Icons.save_alt,
                          isPrimary: false,
                          enabled: !_busy && _crops.isNotEmpty,
                          onClick: _saveCrops,
                        ),
                      ),
                    ],
                  ),
                  if (_status != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      _status!,
                      style: FbiText.bodyMedium.copyWith(
                        color: FbiColors.accentCyan,
                      ),
                    ),
                  ],
                  if (_error != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      _error!,
                      style: FbiText.bodyMedium.copyWith(
                        color: FbiColors.alertCrimson,
                      ),
                    ),
                  ],
                  if (_crops.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(
                      'DETECTED FACE CROPS',
                      style: FbiText.labelLarge.copyWith(
                        color: FbiColors.accentCyan,
                      ),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 120,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: _crops.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 8),
                        itemBuilder: (context, index) => ClipRRect(
                          borderRadius: FbiShapes.small,
                          child: Image.memory(
                            _crops[index],
                            width: 110,
                            height: 120,
                            fit: BoxFit.cover,
                          ),
                        ),
                      ),
                    ),
                  ],
                  if (_faces.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    TacticalCard(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            'REAL ML KIT ATTRIBUTES',
                            style: FbiText.labelLarge.copyWith(
                              color: FbiColors.accentCyan,
                            ),
                          ),
                          const SizedBox(height: 6),
                          for (var i = 0; i < _faces.length && i < 4; i++)
                            Text(
                              'Face ${i + 1}: box ${_faces[i].boundingBox.width.round()}×'
                              '${_faces[i].boundingBox.height.round()} · '
                              'smile ${_percent(_faces[i].smilingProbability)} · '
                              'eyes ${_percent(_faces[i].leftEyeOpenProbability)}'
                              '/${_percent(_faces[i].rightEyeOpenProbability)} · '
                              'yaw ${_angle(_faces[i].headEulerAngleY)}',
                              style: FbiText.bodySmall.copyWith(
                                color: FbiColors.textPrimary,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: TacticalButton(
                          text: 'Attach to Case',
                          icon: Icons.push_pin,
                          isPrimary: false,
                          onClick: () =>
                              _actOrNotify(context, widget.onAttachToCase),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TacticalButton(
                          text: 'Auto-Link Graph',
                          icon: Icons.hub,
                          isPrimary: false,
                          onClick: () =>
                              _actOrNotify(context, widget.onAutoLink),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const TacticalCollisionAlert(
                    title: 'No identity match is performed',
                    message:
                        'ML Kit Face Detection returns boxes and attributes, not '
                        'a face embedding. This screen never shows a match score '
                        'or a name. Crops are local evidence and carry SHA-256 '
                        'hashes in the manifest.',
                    badgeText: 'DETECTION ONLY',
                    isCrimson: false,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _viewport() {
    if (_busy) {
      return const SizedBox(
        height: 300,
        child: Center(
          child: TacticalLoadingIndicator(label: 'DETECTING FACES...'),
        ),
      );
    }
    final bytes = _displayBytes;
    final size = _imageSize;
    if (bytes == null || size == null) {
      return SizedBox(
        height: 300,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Icon(
                Icons.face_retouching_natural,
                size: 64,
                color: FbiColors.accentCyan,
              ),
              const SizedBox(height: 10),
              Text(
                'Capture or pick a photo to detect faces on this device.',
                textAlign: TextAlign.center,
                style: FbiText.bodyMedium.copyWith(
                  color: FbiColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      );
    }
    return SizedBox(
      height: 320,
      child: ClipRRect(
        borderRadius: FbiShapes.large,
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            Image.memory(bytes, fit: BoxFit.contain),
            CustomPaint(
              painter: _FaceBoxPainter(faces: _faces, imageSize: size),
            ),
          ],
        ),
      ),
    );
  }

  String _percent(double? value) {
    if (value == null) return '—';
    return '${(value * 100).round()}%';
  }

  String _angle(double? value) {
    if (value == null) return '—';
    return '${value.toStringAsFixed(1)}°';
  }
}

class _FaceBoxPainter extends CustomPainter {
  _FaceBoxPainter({required this.faces, required this.imageSize});

  final List<Face> faces;
  final Size imageSize;

  @override
  void paint(Canvas canvas, Size size) {
    if (imageSize.width <= 0 || imageSize.height <= 0) return;
    final scale = math.min(
      size.width / imageSize.width,
      size.height / imageSize.height,
    );
    final dx = (size.width - imageSize.width * scale) / 2;
    final dy = (size.height - imageSize.height * scale) / 2;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = FbiColors.successGreen;

    for (var i = 0; i < faces.length; i++) {
      final box = faces[i].boundingBox;
      final rect = Rect.fromLTWH(
        dx + box.left * scale,
        dy + box.top * scale,
        box.width * scale,
        box.height * scale,
      );
      canvas.drawRect(rect, paint);

      final label = TextPainter(
        text: TextSpan(
          text: ' FACE ${i + 1} ',
          style: const TextStyle(
            color: FbiColors.textInverse,
            fontSize: 10,
            fontWeight: FontWeight.bold,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final labelRect = Rect.fromLTWH(
        rect.left,
        math.max(0, rect.top - label.height),
        label.width,
        label.height,
      );
      canvas.drawRect(labelRect, Paint()..color = FbiColors.successGreen);
      label.paint(canvas, labelRect.topLeft);
    }
  }

  @override
  bool shouldRepaint(covariant _FaceBoxPainter oldDelegate) {
    return oldDelegate.faces != faces || oldDelegate.imageSize != imageSize;
  }
}
