/// Duplicate guard for records about to be written to the real shards.
///
/// It searches the same Rust engine that owns the data — never a local index —
/// so a "no duplicate" answer is just as real as a hit. The UI decides what to
/// do with the matches; this class never silently drops a record.
library;

import '../../models/duplicate.dart';
import '../../models/record.dart';
import 'fbi_repository.dart';
import 'package:fbi_intel/core/result.dart';

abstract final class DuplicateGuard {
  /// Terms that identify a person strongly enough to be worth a shard lookup.
  /// Blank values are ignored; mobile is reduced to its last 10 digits, PAN is
  /// upper-cased and Aadhaar to its 12 digits, matching the engine's format.
  static List<String> searchTerms(Map<String, dynamic> payload) {
    final terms = <String>[];

    void add(String? raw) {
      final value = (raw ?? '').trim().toLowerCase();
      if (value.isEmpty) return;
      if (!terms.contains(value)) terms.add(value);
    }

    String digits(Object? raw) =>
        (raw ?? '').toString().replaceAll(RegExp(r'\D'), '');

    String? last10(Object? raw) {
      final value = digits(raw);
      if (value.isEmpty) return null;
      return value.length > 10 ? value.substring(value.length - 10) : value;
    }

    add(last10(payload['primary_mobile']));
    add(last10(payload['alt_mobile']));
    add((payload['pan_number'] ?? '').toString().trim().toLowerCase());
    add(digits(payload['aadhaar_id']));
    add((payload['primary_email'] ?? '').toString().trim().toLowerCase());

    return terms;
  }

  /// Looks every identifying term up in the shard FTS index and merges hits by
  /// uid. An empty term list is a valid "nothing to check" answer.
  static Future<RepoResult<List<DuplicateMatch>>> check(
    Map<String, dynamic> payload,
  ) async {
    if (!FbiRepository.ready()) return const RepoNotReady();

    final terms = searchTerms(payload);
    if (terms.isEmpty) return RepoSuccess(<DuplicateMatch>[]);

    final byUid = <int, DuplicateMatch>{};
    for (final term in terms) {
      final result = await FbiRepository.search(term, limit: 10);
      if (result is RepoNotReady) return const RepoNotReady();
      if (result is RepoFailure<List<RecordSummary>>) {
        return RepoFailure<List<DuplicateMatch>>(result.message);
      }
      if (result is! RepoSuccess<List<RecordSummary>>) continue;
      for (final record in result.value) {
        if (record.uid <= 0) continue;
        final existing = byUid[record.uid];
        if (existing == null) {
          byUid[record.uid] = DuplicateMatch(record, <String>[term]);
        } else if (!existing.matchedOn.contains(term)) {
          existing.matchedOn.add(term);
        }
      }
    }

    final matches = byUid.values.toList()
      ..sort((a, b) => b.matchedOn.length.compareTo(a.matchedOn.length));
    return RepoSuccess(matches);
  }
}
