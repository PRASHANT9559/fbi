import 'package:fbi_intel/data/offline/family_repository.dart';
import 'package:fbi_intel/data/offline/governance_repository.dart';
import 'package:fbi_intel/models/family.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('InMemoryFamilyRelationshipRepository', () {
    test('starts with the database_schema.sql relation types', () async {
      final repo = InMemoryFamilyRelationshipRepository();
      final types = await repo.relationTypes();
      expect(types.length, relationTypeSeeds.length);
      expect(types.map((item) => item.code), contains('chacha'));
    });

    test('rejects a duplicate relation type code', () async {
      final repo = InMemoryFamilyRelationshipRepository();
      final ok = await repo.addRelationType(
        const RelationTypeItem(code: 'chacha', labelHi: 'चाचा'),
      );
      expect(ok, isFalse);
    });

    test('adds and deletes a relation for a subject', () async {
      final repo = InMemoryFamilyRelationshipRepository();
      final id = await repo.addRelation(
        const FamilyRelationItem(
          userUid: 42,
          relatedUserUid: 43,
          relationCode: 'bhai',
        ),
      );
      expect(id, greaterThan(0));
      final rows = await repo.relationsFor(42);
      expect(rows.length, 1);
      expect(rows.first.relationCode, 'bhai');
      expect(await repo.deleteRelation(id), isTrue);
      expect(await repo.relationsFor(42), isEmpty);
    });

    test('preserves optional relatedShardId on cross-shard family links', () async {
      final repo = InMemoryFamilyRelationshipRepository();
      final id = await repo.addRelation(
        const FamilyRelationItem(
          userUid: 42,
          relatedUserUid: 42,
          relatedShardId: 7,
          relationCode: 'chacha',
        ),
      );
      expect(id, greaterThan(0));
      final rows = await repo.relationsFor(42);
      expect(rows.single.relatedShardId, 7);
    });
  });

  group('InMemoryGovernanceRepository', () {
    test('seeds rows for the system tables', () async {
      final repo = InMemoryGovernanceRepository();
      expect((await repo.rows('data_sources')), isNotEmpty);
      expect((await repo.rows('tags')), isNotEmpty);
    });

    test('requires the fields marked required', () async {
      final repo = InMemoryGovernanceRepository();
      expect(await repo.insert('tags', const {'tag_code': 'x'}), isFalse);
    });

    test('inserts a row and lists it first', () async {
      final repo = InMemoryGovernanceRepository();
      final ok = await repo.insert('tags', const {
        'tag_code': 'watch',
        'label': 'Watch',
        'category': 'status',
      });
      expect(ok, isTrue);
      final rows = await repo.rows('tags');
      expect(rows.first.values['tag_code'], 'watch');
    });

    test('refuses a duplicate unique key', () async {
      final repo = InMemoryGovernanceRepository();
      expect(
        await repo.insert('data_sources', const {
          'source_code': 'uidai',
          'source_name': 'Duplicate',
        }),
        isFalse,
      );
    });
  });
}