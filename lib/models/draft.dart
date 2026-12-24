/// Lightweight descriptor for an encrypted local draft.
///
/// Lives in `models/` so a screen can name the type without importing the
/// store that persists it.
library;

class DraftSummary {
  const DraftSummary({
    required this.id,
    required this.kind,
    required this.title,
    required this.createdAt,
  });

  final int id;
  final String kind;
  final String title;
  final String createdAt;
}
