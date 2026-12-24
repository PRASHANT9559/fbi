import 'package:fbi_intel/data/offline/extension_repository.dart';
import 'package:fbi_intel/models/schema_extensions.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Schema extension metadata', () {
    test('covers all 9 domains and 77 unique tables', () {
      expect(extensionDomains.length, 9);
      final keys = allExtensionTableSpecs.map((t) => t.key).toList();
      expect(keys.toSet().length, keys.length);
      expect(keys.length, 77);
    });

    test('domain lookup resolves by id', () {
      expect(extensionDomainById('privacy')?.tables.length, 5);
      expect(extensionDomainById('evidence')?.tables.length, 4);
      expect(extensionDomainById('rbac')?.tables.length, 4);
      expect(extensionDomainById('quality')?.tables.length, 4);
      expect(extensionDomainById('imports')?.tables.length, 4);
      expect(extensionDomainById('backup')?.tables.length, 4);
      expect(extensionDomainById('hardening')?.tables.length, 18);
      expect(extensionDomainById('domain_audit')?.tables.length, 24);
      expect(extensionDomainById('body')?.tables.length, 10);
      expect(extensionDomainById('missing'), isNull);
    });
  });

  group('InMemoryExtensionRepository', () {
    test('starts with seeded policies, RBAC rules, validation rules & PII classifications', () async {
      final repo = InMemoryExtensionRepository();
      expect(await repo.count('retention_policies'), 3);
      expect(await repo.count('processing_purposes'), 2);
      expect(await repo.count('role_permissions'), 11);
      expect(await repo.count('access_policies'), 3);
      expect(await repo.count('validation_rules'), 4);
      expect(await repo.count('field_classifications'), 8);
      expect(await repo.count('database_config_profiles'), 1);
      expect(await repo.count('geo_data_sources'), 3);
      expect(await repo.count('body_part_catalog'), 16);
    });

    test('rejects missing required fields and duplicate unique keys', () async {
      final repo = InMemoryExtensionRepository();
      expect(await repo.insert('evidence_chain', const {'item_label': 'Only label'}), isFalse);
      expect(
        await repo.insert('retention_policies', const {
          'policy_code': 'online_cache_default',
          'data_category': 'online_cache',
          'retention_days': '10',
        }),
        isFalse,
      );
    });

    test('inserts a body profile row with required-field validation', () async {
      final repo = InMemoryExtensionRepository();
      expect(await repo.insert('body_profiles', const {'height_cm': '170'}), isFalse);
      expect(
        await repo.insert('body_profiles', const {
          'user_uid': '1',
          'height_cm': '170.5',
          'blood_group': 'O+',
        }),
        isTrue,
      );
      expect(await repo.insert('body_profiles', const {'user_uid': '1'}), isFalse);
      expect(await repo.rows('body_profiles').then((r) => r.single.values['blood_group']), 'O+');
    });

    test('inserts a domain audit row with required-field validation', () async {
      final repo = InMemoryExtensionRepository();
      expect(
        await repo.insert('relationship_evidence', const {'relation_id': '1'}),
        isFalse,
      );
      expect(
        await repo.insert('relationship_evidence', const {
          'relation_id': '1',
          'evidence_type': 'document',
          'collected_by': 'agent_alpha',
        }),
        isTrue,
      );
      final rows = await repo.rows('relationship_evidence');
      expect(rows.single.values['evidence_type'], 'document');
    });

    test('inserts, reads and deletes a record in evidence_chain', () async {
      final repo = InMemoryExtensionRepository();
      final ok = await repo.insert('evidence_chain', const {
        'case_id': '1',
        'item_label': 'Tower dump CSV',
        'sha256_hash': 'abcdef123456',
        'collected_by': 'agent_alpha',
        'custody_status': 'sealed',
        'current_custodian': 'agent_alpha',
      });
      expect(ok, isTrue);
      final rows = await repo.rows('evidence_chain');
      expect(rows.length, 1);
      expect(rows.first.values['item_label'], 'Tower dump CSV');
      expect(await repo.delete('evidence_chain', rows.first.id), isTrue);
      expect(await repo.rows('evidence_chain'), isEmpty);
    });
  });
}
