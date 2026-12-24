/// In-memory hand-off from the live camera screen to the scan review screen.
///
/// Only a frame that the operator explicitly chose is kept, and it is consumed
/// once. Nothing is written to disk here.
library;

import 'dart:typed_data';

import '../../models/scan.dart';

abstract final class ScanHandoff {
  static PendingScan? _pending;

  static void setImage(Uint8List bytes, {String? note}) {
    _pending = PendingScan(bytes, note: note);
  }

  static PendingScan? take() {
    final pending = _pending;
    _pending = null;
    return pending;
  }
}
