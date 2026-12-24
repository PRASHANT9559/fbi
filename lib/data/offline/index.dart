// Public surface of the device-only data layer.
// Import this instead of reaching into individual files.
// `rust_bridge_ffi.dart` / `rust_bridge_stub.dart` are intentionally NOT
// exported here — `rust_bridge.dart` selects one of them conditionally.

export 'attachment_store.dart';
export 'cdr_csv_importer.dart';
export 'crypto_repository.dart';
export 'dossier_pdf.dart';
export 'draft_store.dart';
export 'duplicate_guard.dart';
export 'extension_repository.dart';
export 'family_repository.dart';
export 'fbi_repository.dart';
export 'governance_repository.dart';
export 'indian_validators.dart';
export 'local_database.dart';
export 'ocr_record_mapper.dart';
export 'qr_payload.dart';
export 'rust_bridge.dart';
export 'scan_handoff.dart';
