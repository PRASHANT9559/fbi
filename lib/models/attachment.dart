/// Metadata for a locally stored photo attachment of a real record.
///
/// The SHA-256 lets the dossier prove the bytes it shows are the bytes that
/// were captured. Attachments never enter a shard table.
library;

class AttachmentInfo {
  const AttachmentInfo({
    required this.id,
    required this.userUid,
    required this.filePath,
    required this.sha256,
    required this.mime,
    required this.sizeBytes,
    required this.source,
    required this.createdAt,
  });

  final int id;
  final int userUid;
  final String filePath;
  final String sha256;
  final String mime;
  final int sizeBytes;
  final String source;
  final String createdAt;
}
