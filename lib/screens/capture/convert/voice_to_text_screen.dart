/// Field voice note → on-device speech recognition → encrypted draft.
///
/// The recognizer is asked to stay on-device (`SpeechListenOptions.onDevice`).
/// If the platform has no on-device engine the plugin reports an error and the
/// screen shows it; the transcript is never fabricated. Keeping a transcript is
/// an explicit action that writes an AES-encrypted local draft.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_to_text.dart';

import 'package:fbi_intel/data/offline/draft_store.dart';
import 'package:fbi_intel/models/record.dart';
import 'package:fbi_intel/theme/fbi_theme.dart';
import 'package:fbi_intel/core/result.dart';

class VoiceToTextScreen extends StatefulWidget {
  const VoiceToTextScreen({
    super.key,
    this.onBack,
    this.onRecord,
    this.onStop,
    this.onOpenDrafts,
  });

  final VoidCallback? onBack;
  final VoidCallback? onRecord;
  final VoidCallback? onStop;
  final VoidCallback? onOpenDrafts;

  @override
  State<VoiceToTextScreen> createState() => _VoiceToTextScreenState();
}

class _VoiceToTextScreenState extends State<VoiceToTextScreen> {
  final SpeechToText _speech = SpeechToText();
  final TextEditingController _controller = TextEditingController();

  bool _available = false;
  bool _listening = false;
  bool _busy = false;
  String _transcript = '';
  String? _error;
  String? _status;
  int? _draftId;

  @override
  void initState() {
    super.initState();
    _initialise();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _initialise() async {
    try {
      final available = await _speech.initialize(
        onError: _onSpeechError,
        onStatus: _onSpeechStatus,
      );
      if (!mounted) return;
      setState(() {
        _available = available;
        if (!available) {
          _error = 'Speech recognition is not available on this device.';
        }
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = 'Could not initialise speech: $error');
    }
  }

  void _onSpeechError(SpeechRecognitionError error) {
    if (!mounted) return;
    setState(() {
      _error = 'Speech error: ${error.errorMsg}';
      if (error.permanent) {
        _listening = false;
        _available = false;
      }
    });
  }

  void _onSpeechStatus(String status) {
    if (!mounted) return;
    if (status == SpeechToText.doneStatus ||
        status == SpeechToText.notListeningStatus) {
      setState(() => _listening = false);
    }
  }

  Future<void> _toggle() async {
    if (_busy) return;
    if (_listening) {
      await _speech.stop();
      if (!mounted) return;
      setState(() => _listening = false);
      widget.onStop?.call();
      return;
    }

    if (!_available) {
      await _initialise();
      if (!mounted || !_available) return;
    }

    setState(() {
      _error = null;
      _status = null;
      _draftId = null;
      _transcript = '';
      _controller.clear();
    });
    try {
      await _speech.listen(
        onResult: (result) {
          if (!mounted) return;
          setState(() {
            _transcript = result.recognizedWords;
            _controller.text = result.recognizedWords;
            _controller.selection = TextSelection.collapsed(
              offset: _controller.text.length,
            );
            _listening = true;
          });
        },
        listenOptions: SpeechListenOptions(
          onDevice: true,
          partialResults: true,
          listenMode: ListenMode.dictation,
          cancelOnError: true,
        ),
      );
      if (!mounted) return;
      setState(() => _listening = true);
      widget.onRecord?.call();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _listening = false;
        _error = 'Could not start listening: $error';
      });
    }
  }

  Future<void> _saveDraft() async {
    final text = _transcript.trim();
    if (text.isEmpty) {
      setState(() => _error = 'Speak or type a note before saving.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _status = null;
    });
    final result = await DraftStore.instance.save(
      kind: 'voice_note',
      title:
          'Voice note ${DateTime.now().toLocal().toString().split('.').first}',
      data: <String, dynamic>{
        'text': text,
        'captured_at': DateTime.now().toUtc().toIso8601String(),
      },
    );
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (result is RepoSuccess<int>) {
        _draftId = result.value;
        _status = 'VOICE NOTE ENCRYPTED — draft ${result.value}';
      } else if (result is RepoFailure<int>) {
        _error = 'Draft failed: ${result.message}';
      } else {
        _error = 'Draft failed: local database is not available.';
      }
    });
  }

  Future<void> _copy() async {
    final text = _transcript.trim();
    if (text.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    setState(() => _status = 'TRANSCRIPT COPIED TO CLIPBOARD');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: FbiColors.bgBase,
      body: SafeArea(
        child: Column(
          children: [
            TacticalHeader(
              title: 'VOICE-TO-INTEL RECORDER',
              subtitle: 'On-device speech recognition · encrypted note draft',
              onBack: widget.onBack,
              actions: [
                TacticalBadge(
                  text: _listening
                      ? 'LISTENING'
                      : _available
                      ? 'MIC READY'
                      : 'MIC UNAVAILABLE',
                  color: _listening
                      ? FbiColors.alertCrimson
                      : _available
                      ? FbiColors.accentCyan
                      : FbiColors.accentAmber,
                  icon: Icons.mic,
                ),
              ],
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(FbiSpacing.spaceMd),
                children: [
                  TacticalCard(
                    padding: const EdgeInsets.all(20),
                    borderColor: _listening
                        ? FbiColors.alertCrimson
                        : FbiColors.surfaceHighlight,
                    child: Column(
                      children: <Widget>[
                        Container(
                          width: 80,
                          height: 80,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: _listening
                                ? FbiColors.alertCrimson.withValues(alpha: 0.2)
                                : FbiColors.surfaceElevated,
                            border: Border.all(
                              color: _listening
                                  ? FbiColors.alertCrimson
                                  : FbiColors.accentCyan,
                              width: 2,
                            ),
                          ),
                          child: Icon(
                            _listening ? Icons.graphic_eq : Icons.mic,
                            size: 36,
                            color: _listening
                                ? FbiColors.alertCrimson
                                : FbiColors.accentCyan,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          _listening
                              ? 'RECORDING FIELD NOTE...'
                              : 'TAP TO START DICTATION',
                          textAlign: TextAlign.center,
                          style: FbiText.titleMedium.copyWith(
                            fontFamily: 'monospace',
                            fontWeight: FontWeight.bold,
                            color: _listening
                                ? FbiColors.alertCrimson
                                : FbiColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'The recognizer is requested in on-device mode. '
                          'Nothing is generated when the platform cannot listen.',
                          textAlign: TextAlign.center,
                          style: FbiText.bodySmall.copyWith(
                            color: FbiColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 16),
                        TacticalButton(
                          text: _listening
                              ? 'STOP & KEEP TRANSCRIPT'
                              : 'START DICTATION',
                          icon: _listening ? Icons.stop : Icons.mic,
                          isDanger: _listening,
                          isPrimary: !_listening,
                          expand: true,
                          onClick: _toggle,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  TacticalCard(
                    padding: const EdgeInsets.all(FbiSpacing.spaceMd),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: Text(
                                'TRANSCRIPT',
                                style: FbiText.labelLarge.copyWith(
                                  color: FbiColors.accentCyan,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            TacticalBadge(
                              text: '${_transcript.trim().length} CHARS',
                              color: FbiColors.accentCyan,
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        if (_transcript.trim().isEmpty)
                          Text(
                            'No speech captured yet.',
                            style: FbiText.bodyMedium.copyWith(
                              color: FbiColors.textSecondary,
                            ),
                          )
                        else
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxHeight: 180),
                            child: SingleChildScrollView(
                              child: SelectableText(
                                _transcript,
                                style: FbiText.bodyLarge,
                              ),
                            ),
                          ),
                        const SizedBox(height: 12),
                        TextField(
                          minLines: 3,
                          maxLines: 6,
                          controller: _controller,
                          onChanged: (value) => setState(() {
                            _transcript = value;
                          }),
                          style: FbiText.bodyMedium,
                          decoration: const InputDecoration(
                            labelText: 'Edit / type the field note',
                            border: OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: TacticalButton(
                                text: 'ENCRYPT DRAFT',
                                icon: Icons.lock_outline,
                                enabled: !_busy,
                                onClick: _saveDraft,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: TacticalButton(
                                text: 'COPY',
                                icon: Icons.copy,
                                isPrimary: false,
                                enabled: _transcript.trim().isNotEmpty,
                                onClick: _copy,
                              ),
                            ),
                          ],
                        ),
                        if (widget.onOpenDrafts != null &&
                            _draftId != null) ...[
                          const SizedBox(height: 8),
                          TextButton(
                            onPressed: widget.onOpenDrafts,
                            child: const Text('VIEW ENCRYPTED DRAFTS'),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      _error!,
                      style: FbiText.bodyMedium.copyWith(
                        color: FbiColors.alertCrimson,
                      ),
                    ),
                  ],
                  if (_status != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      _status!,
                      style: FbiText.bodyMedium.copyWith(
                        color: FbiColors.accentCyan,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
