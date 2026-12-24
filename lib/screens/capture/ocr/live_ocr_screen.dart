/// Live camera preview with continuous on-device OCR.
///
/// The camera plugin renders the preview; every capture is a real still frame
/// that is passed to `flutter_ocr_native`. No cloud call is made and no text is
/// invented. The operator chooses one recognised frame and sends its bytes to
/// the Scan & Add review screen through [ScanHandoff].
library;

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter_ocr_native/flutter_ocr_native.dart';

import 'package:fbi_intel/theme/fbi_theme.dart';

class LiveOcrScreen extends StatefulWidget {
  const LiveOcrScreen({super.key, this.onBack, this.onUseFrame});

  final VoidCallback? onBack;
  final ValueChanged<Uint8List>? onUseFrame;

  @override
  State<LiveOcrScreen> createState() => _LiveOcrScreenState();
}

class _LiveOcrScreenState extends State<LiveOcrScreen> {
  final OcrReader _reader = OcrReader(validateDocument: false);

  CameraController? _controller;
  List<CameraDescription> _cameras = const <CameraDescription>[];
  int _cameraIndex = 0;
  bool _initialising = true;
  bool _auto = false;
  bool _capturing = false;
  String? _error;
  String _text = '';
  Uint8List? _lastFrame;
  int _captures = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _initialise();
  }

  Future<void> _initialise() async {
    setState(() {
      _initialising = true;
      _error = null;
    });
    try {
      _cameras = await availableCameras();
      if (_cameras.isEmpty) {
        throw CameraException(
          'no_camera',
          'No camera is available on this device.',
        );
      }
      final backIndex = _cameras.indexWhere(
        (camera) => camera.lensDirection == CameraLensDirection.back,
      );
      _cameraIndex = backIndex >= 0 ? backIndex : 0;
      await _openCamera(_cameras[_cameraIndex]);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _initialising = false;
        _error = _cameraError(error);
      });
    }
  }

  Future<void> _openCamera(CameraDescription description) async {
    _timer?.cancel();
    final previous = _controller;
    _controller = null;
    await previous?.dispose();

    final controller = CameraController(
      description,
      ResolutionPreset.high,
      enableAudio: false,
    );
    await controller.initialize();
    if (!mounted) {
      await controller.dispose();
      return;
    }
    setState(() {
      _controller = controller;
      _initialising = false;
      _error = null;
    });
    if (_auto) _startTimer();
  }

  String _cameraError(Object error) {
    final text = error.toString();
    if (text.contains('CameraAccessDenied') ||
        text.contains('Permission') ||
        text.contains('denied')) {
      return 'Camera permission was denied. Grant it in system settings and retry.';
    }
    return text;
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 2), (_) {
      if (mounted && _auto) _capture();
    });
  }

  void _toggleAuto() {
    setState(() => _auto = !_auto);
    if (_auto) {
      _startTimer();
      _capture();
    } else {
      _timer?.cancel();
      _timer = null;
    }
  }

  Future<void> _capture() async {
    if (_capturing) return;
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;

    setState(() => _capturing = true);
    XFile? shot;
    try {
      shot = await controller.takePicture();
      final bytes = await shot.readAsBytes();
      final result = await _reader.readFromBytes(bytes);
      if (!mounted) return;
      setState(() {
        _capturing = false;
        _lastFrame = bytes;
        _text = result.text.trim();
        _captures++;
        if (_text.isEmpty) {
          _error = 'No text in this frame — move closer and hold steady.';
        } else {
          _error = null;
        }
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _capturing = false;
        _error = _cameraError(error);
      });
    } finally {
      if (shot != null) {
        final file = File(shot.path);
        if (await file.exists()) {
          try {
            await file.delete();
          } catch (_) {
            // The temp file is cleaned by the OS if deletion is not allowed.
          }
        }
      }
    }
  }

  Future<void> _switchCamera() async {
    if (_cameras.length < 2) return;
    setState(() => _initialising = true);
    _cameraIndex = (_cameraIndex + 1) % _cameras.length;
    try {
      await _openCamera(_cameras[_cameraIndex]);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _initialising = false;
        _error = _cameraError(error);
      });
    }
  }

  void _useFrame() {
    final frame = _lastFrame;
    if (frame == null) {
      setState(() => _error = 'Capture a frame first.');
      return;
    }
    widget.onUseFrame?.call(frame);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller?.dispose();
    unawaited(_reader.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    return Scaffold(
      backgroundColor: FbiColors.bgBase,
      body: SafeArea(
        child: Column(
          children: [
            TacticalHeader(
              title: 'LIVE CAMERA OCR',
              subtitle: 'Continuous on-device text recognition',
              onBack: widget.onBack,
              actions: [
                TacticalBadge(
                  text: _auto ? 'AUTO SCAN' : 'MANUAL',
                  color: _auto ? FbiColors.successGreen : FbiColors.accentCyan,
                  icon: Icons.videocam,
                ),
              ],
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(FbiSpacing.spaceMd),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: FbiShapes.large,
                        child: Container(
                          color: FbiColors.surfacePrimary,
                          child: _preview(controller),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    if (_error != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(
                          _error!,
                          style: FbiText.bodySmall.copyWith(
                            color: FbiColors.accentAmber,
                          ),
                        ),
                      ),
                    TacticalCard(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'RECOGNISED TEXT',
                                  style: FbiText.labelSmall.copyWith(
                                    color: FbiColors.accentCyan,
                                  ),
                                ),
                              ),
                              TacticalBadge(
                                text: '$_captures FRAME(S)',
                                color: FbiColors.accentCyan,
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxHeight: 120),
                            child: SingleChildScrollView(
                              child: SelectableText(
                                _text.isEmpty
                                    ? 'Tap Capture, or enable Auto scan, and hold '
                                          'the document inside the frame.'
                                    : _text,
                                style: FbiText.bodySmall.copyWith(
                                  color: FbiColors.textPrimary,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TacticalButton(
                            text: _auto ? 'Auto: ON' : 'Auto: OFF',
                            icon: Icons.autorenew,
                            isPrimary: false,
                            enabled: !_initialising,
                            onClick: _toggleAuto,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TacticalButton(
                            text: 'Capture',
                            icon: Icons.camera_alt,
                            enabled: !_initialising && !_capturing,
                            onClick: _capture,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TacticalButton(
                            text: 'Flip',
                            icon: Icons.flip_camera_android,
                            isPrimary: false,
                            enabled: !_initialising,
                            onClick: _switchCamera,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    TacticalButton(
                      text: 'USE THIS FRAME → REVIEW',
                      icon: Icons.check_circle_outline,
                      expand: true,
                      enabled: _lastFrame != null,
                      onClick: _useFrame,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _preview(CameraController? controller) {
    if (_initialising) {
      return const Center(
        child: TacticalLoadingIndicator(label: 'STARTING CAMERA...'),
      );
    }
    if (_error != null && controller == null) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: Center(
          child: Text(
            _error!,
            textAlign: TextAlign.center,
            style: FbiText.bodyMedium.copyWith(color: FbiColors.accentAmber),
          ),
        ),
      );
    }
    if (controller == null || !controller.value.isInitialized) {
      return const Center(
        child: Text('Camera unavailable', style: FbiText.bodyMedium),
      );
    }
    return Stack(
      fit: StackFit.expand,
      children: [
        Center(
          child: AspectRatio(
            aspectRatio: controller.value.aspectRatio,
            child: CameraPreview(controller),
          ),
        ),
        Positioned(
          left: 10,
          top: 10,
          child: TacticalBadge(
            text: _auto ? 'AUTO · 2s' : 'PREVIEW',
            color: _auto ? FbiColors.successGreen : FbiColors.accentCyan,
          ),
        ),
        if (_capturing)
          const Positioned(
            right: 10,
            top: 10,
            child: SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          ),
      ],
    );
  }
}
