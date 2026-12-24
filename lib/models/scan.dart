/// A single operator-chosen camera frame handed from live scan to review.
///
/// In-memory only: it is consumed once and never written to disk here.
library;

import 'dart:typed_data';

class PendingScan {
  const PendingScan(this.bytes, {this.note});

  final Uint8List bytes;
  final String? note;
}
