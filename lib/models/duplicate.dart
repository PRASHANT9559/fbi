/// A shard record that matched the identifiers of a record about to be saved.
///
/// The UI offers "open existing" or "save anyway"; nothing is merged or dropped
/// silently by the guard.
library;

import 'package:fbi_intel/models/record.dart';

class DuplicateMatch {
  DuplicateMatch(this.record, this.matchedOn);

  final RecordSummary record;

  /// Search terms (mobile/PAN/Aadhaar/email) that produced this hit.
  final List<String> matchedOn;
}
