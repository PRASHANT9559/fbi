/// Camera/gallery photo attachments for a real record.
///
/// The file is copied into the app support directory and its SHA-256 is stored
/// in the local `record_attachments` table, so the dossier can prove the bytes
/// it shows are the bytes that were captured. Attachments are local evidence;
/// they are never written into the shard tables behind the operator's back.
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../models/attachment.dart';
import '../../models/record.dart';
import 'local_database.dart';
import 'package:fbi_intel/core/result.dart';

class AttachmentStore {
  AttachmentStore._();

  static final AttachmentStore instance = AttachmentStore._();

  Future<RepoResult<AttachmentInfo>> addPhoto({
    required int userUid,
    required Uint8List bytes,
    String source = 'camera',
  }) async {
    final db = LocalDatabase.db;
    if (db == null) {
      return const RepoFailure('Local database is not available');
    }
    if (userUid <= 0) {
      return const RepoFailure('Open a real record before attaching a photo');
    }
    if (bytes.isEmpty) {
      return const RepoFailure('The selected photo is empty');
    }

    try {
      final decoded = img.decodeImage(bytes);
      if (decoded == null) {
        return const RepoFailure(
          'The selected photo could not be decoded. Use a JPEG or PNG image.',
        );
      }
      // Re-encode orientation-corrected JPEG so the stored bytes, the SHA-256
      // and what the dossier renders are exactly the same file.
      final stored = Uint8List.fromList(
        img.encodeJpg(img.bakeOrientation(decoded), quality: 92),
      );
      final digest = sha256.convert(stored).toString();
      const extension = '.jpg';
      const mime = 'image/jpeg';

      final base = await getApplicationSupportDirectory();
      final directory = Directory(p.join(base.path, 'attachments'));
      if (!await directory.exists()) {
        await directory.create(recursive: true);
      }
      final file = File(
        p.join(
          directory.path,
          '${userUid}_${digest.substring(0, 16)}$extension',
        ),
      );
      final existed = await file.exists();
      if (!existed) {
        await file.writeAsBytes(stored, flush: true);
      }

      final now = DateTime.now().toUtc().toIso8601String();
      final id = await db.insert('record_attachments', <String, Object?>{
        'user_uid': userUid,
        'file_path': file.path,
        'sha256': digest,
        'mime': mime,
        'size_bytes': stored.length,
        'source': source,
        'created_at': now,
      });

      return RepoSuccess(
        AttachmentInfo(
          id: id,
          userUid: userUid,
          filePath: file.path,
          sha256: digest,
          mime: mime,
          sizeBytes: stored.length,
          source: source,
          createdAt: now,
        ),
      );
    } catch (error) {
      return RepoFailure('Could not store the photo: $error');
    }
  }

  Future<RepoResult<List<AttachmentInfo>>> listFor(int userUid) async {
    final db = LocalDatabase.db;
    if (db == null) {
      return const RepoFailure('Local database is not available');
    }
    if (userUid <= 0) return RepoSuccess(<AttachmentInfo>[]);
    try {
      final rows = await db.query(
        'record_attachments',
        where: 'user_uid = ?',
        whereArgs: <Object?>[userUid],
        orderBy: 'id DESC',
      );
      return RepoSuccess(
        rows
            .map(
              (row) => AttachmentInfo(
                id: (row['id'] as num?)?.toInt() ?? 0,
                userUid: (row['user_uid'] as num?)?.toInt() ?? 0,
                filePath: row['file_path']?.toString() ?? '',
                sha256: row['sha256']?.toString() ?? '',
                mime: row['mime']?.toString() ?? '',
                sizeBytes: (row['size_bytes'] as num?)?.toInt() ?? 0,
                source: row['source']?.toString() ?? '',
                createdAt: row['created_at']?.toString() ?? '',
              ),
            )
            .toList(),
      );
    } catch (error) {
      return RepoFailure('Could not read attachments: $error');
    }
  }

  Future<RepoResult<bool>> delete(AttachmentInfo attachment) async {
    final db = LocalDatabase.db;
    if (db == null) {
      return const RepoFailure('Local database is not available');
    }
    try {
      final removed = await db.delete(
        'record_attachments',
        where: 'id = ?',
        whereArgs: <Object?>[attachment.id],
      );
      final file = File(attachment.filePath);
      if (await file.exists()) await file.delete();
      return RepoSuccess(removed > 0);
    } catch (error) {
      return RepoFailure('Could not delete the attachment: $error');
    }
  }
}
