/// UI repository for `relation_types` and `family_relationships`.
library;

import 'package:sqflite/sqflite.dart';

import '../../models/family.dart';

abstract class FamilyRelationshipRepository {
  Future<List<RelationTypeItem>> relationTypes();

  /// Returns false when code is blank or already exists.
  Future<bool> addRelationType(RelationTypeItem type);

  Future<List<FamilyRelationItem>> relationsFor(int userUid);
  Future<int> addRelation(FamilyRelationItem relation);
  Future<bool> deleteRelation(int relationId);
}

/// Working offline repository seeded with the same 27 rows as `relation_types`
/// in database_schema.sql. Keeps the UI fully usable without a native library.
class InMemoryFamilyRelationshipRepository implements FamilyRelationshipRepository {
  final List<RelationTypeItem> _typeList = List.of(relationTypeSeeds);
  final List<FamilyRelationItem> _relationList = [];
  int _nextRelationId = 1;

  @override
  Future<List<RelationTypeItem>> relationTypes() async => List.of(_typeList);

  @override
  Future<bool> addRelationType(RelationTypeItem type) async {
    final code = type.code.trim().toLowerCase();
    if (code.isEmpty) return false;
    if (_typeList.any((item) => item.code.toLowerCase() == code)) return false;
    _typeList.add(type.copyWith(code: code, isCustom: true));
    return true;
  }

  @override
  Future<List<FamilyRelationItem>> relationsFor(int userUid) async {
    final rows = _relationList.where((item) => item.userUid == userUid).toList()
      ..sort((a, b) => b.relationId.compareTo(a.relationId));
    return rows;
  }

  @override
  Future<int> addRelation(FamilyRelationItem relation) async {
    final id = _nextRelationId++;
    _relationList.add(relation.copyWith(relationId: id));
    return id;
  }

  @override
  Future<bool> deleteRelation(int relationId) async {
    final before = _relationList.length;
    _relationList.removeWhere((item) => item.relationId == relationId);
    return _relationList.length != before;
  }
}

/// SQLite-backed implementation using the same schema as database_schema.sql.
class SqliteFamilyRelationshipRepository implements FamilyRelationshipRepository {
  SqliteFamilyRelationshipRepository(this._db);

  final Database _db;

  @override
  Future<List<RelationTypeItem>> relationTypes() async {
    final rows = await _db.query(
      'relation_types',
      columns: [
        'relation_code',
        'label_hi',
        'label_en',
        'category',
        'reciprocal_code',
        'is_custom',
      ],
      orderBy: 'relation_code',
    );
    return rows.map((row) {
      return RelationTypeItem(
        code: row['relation_code']?.toString() ?? '',
        labelHi: row['label_hi']?.toString() ?? '',
        labelEn: row['label_en']?.toString() ?? '',
        category: row['category']?.toString() ?? 'blood',
        reciprocalCode: row['reciprocal_code']?.toString(),
        isCustom: (row['is_custom'] as int? ?? 0) == 1,
      );
    }).toList();
  }

  @override
  Future<bool> addRelationType(RelationTypeItem type) async {
    final code = type.code.trim().toLowerCase();
    if (code.isEmpty) return false;
    final id = await _db.insert(
      'relation_types',
      {
        'relation_code': code,
        'label_hi': type.labelHi,
        'label_en': type.labelEn,
        'category': type.category,
        'reciprocal_code': type.reciprocalCode,
        'is_custom': type.isCustom ? 1 : 0,
      },
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
    return id != -1;
  }

  @override
  Future<List<FamilyRelationItem>> relationsFor(int userUid) async {
    final rows = await _db.query(
      'family_relationships',
      where: 'user_uid = ?',
      whereArgs: [userUid],
      orderBy: 'relation_id DESC',
    );
    return rows.map((row) {
      return FamilyRelationItem(
        relationId: row['relation_id'] as int? ?? 0,
        userUid: row['user_uid'] as int? ?? 0,
        relatedUserUid: row['related_user_uid'] as int?,
        relatedShardId: row['related_shard_id'] as int?,
        relationCode: row['relation_code']?.toString() ?? 'other',
        customLabel: row['custom_label']?.toString(),
        relativeName: row['relative_name']?.toString(),
        relativeMobile: row['relative_mobile']?.toString(),
        notes: row['notes']?.toString(),
        dataSource: row['data_source']?.toString(),
        createdAt: row['created_at']?.toString(),
      );
    }).toList();
  }

  @override
  Future<int> addRelation(FamilyRelationItem relation) {
    return _db.insert('family_relationships', {
      'user_uid': relation.userUid,
      'related_user_uid': relation.relatedUserUid,
      'related_shard_id': relation.relatedShardId,
      'relation_code': relation.relationCode,
      'custom_label': relation.customLabel,
      'relative_name': relation.relativeName,
      'relative_mobile': relation.relativeMobile,
      'notes': relation.notes,
      'data_source': relation.dataSource,
    });
  }

  @override
  Future<bool> deleteRelation(int relationId) async {
    final count = await _db.delete(
      'family_relationships',
      where: 'relation_id = ?',
      whereArgs: [relationId],
    );
    return count > 0;
  }
}
