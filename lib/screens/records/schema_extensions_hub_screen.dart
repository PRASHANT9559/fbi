/// Unified Hub for all 9 governance/body domains (77 tables across Privacy,
/// Evidence Chain, RBAC, Data Quality, Import Pipeline, Backup & Recovery,
/// Core Audit & Safeguards, Domain Audit & Integrity and Body Profile).
library;

import 'package:flutter/material.dart';

import 'package:fbi_intel/data/offline/extension_repository.dart';
import 'package:fbi_intel/data/offline/local_database.dart';
import 'package:fbi_intel/models/schema_extensions.dart';
import 'package:fbi_intel/screens/records/schema_domain_screen.dart';
import 'package:fbi_intel/theme/fbi_theme.dart';

class SchemaExtensionsHubScreen extends StatefulWidget {
  const SchemaExtensionsHubScreen({
    super.key,
    this.onBack,
    this.onOpenDomain,
    this.repository,
  });

  final VoidCallback? onBack;
  final ValueChanged<ExtensionDomain>? onOpenDomain;
  final ExtensionRepository? repository;

  @override
  State<SchemaExtensionsHubScreen> createState() =>
      _SchemaExtensionsHubScreenState();
}

class _SchemaExtensionsHubScreenState extends State<SchemaExtensionsHubScreen> {
  late final ExtensionRepository _repo;
  final Map<String, int> _domainRowCounts = {};
  ExtensionDomain? _activeDomain;

  @override
  void initState() {
    super.initState();
    _repo = widget.repository ?? LocalDatabase.extensions();
    _loadCounts();
  }

  Future<void> _loadCounts() async {
    final counts = <String, int>{};
    for (final domain in _repo.domains()) {
      var total = 0;
      for (final table in domain.tables) {
        total += await _repo.count(table.key);
      }
      counts[domain.id] = total;
    }
    if (!mounted) return;
    setState(() {
      _domainRowCounts
        ..clear()
        ..addAll(counts);
    });
  }

  @override
  Widget build(BuildContext context) {
    final active = _activeDomain;
    if (active != null) {
      return SchemaDomainScreen(
        domain: active,
        repository: _repo,
        onBack: () {
          setState(() => _activeDomain = null);
          _loadCounts();
        },
      );
    }

    final domains = _repo.domains();
    final totalTables = domains.fold<int>(0, (sum, d) => sum + d.tables.length);

    return Scaffold(
      backgroundColor: FbiColors.bgBase,
      body: SafeArea(
        child: Column(
          children: [
            TacticalHeader(
              title: 'GOVERNANCE & SCHEMA HUB',
              subtitle: '${domains.length} domains · $totalTables SQLite tables',
              onBack: widget.onBack,
              actions: [
                TacticalBadge(
                  text: '$totalTables TABLES',
                  color: FbiColors.accentCyan,
                ),
              ],
            ),
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                itemCount: domains.length,
                separatorBuilder: (context, index) => const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  final domain = domains[index];
                  final rowCount = _domainRowCounts[domain.id] ?? 0;
                  return TacticalCard(
                    onClick: () {
                      if (widget.onOpenDomain != null) {
                        widget.onOpenDomain!(domain);
                      } else {
                        setState(() => _activeDomain = domain);
                      }
                    },
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: FbiColors.surfaceElevated,
                            borderRadius: FbiShapes.small,
                            border: Border.all(color: FbiColors.surfaceHighlight),
                          ),
                          child: Icon(domain.icon, color: FbiColors.accentCyan, size: 22),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(domain.title, style: FbiText.titleMedium),
                              const SizedBox(height: 2),
                              Text(
                                domain.subtitle,
                                style: FbiText.bodySmall.copyWith(color: FbiColors.textSecondary),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${domain.tables.length} tables · $rowCount row(s)',
                                style: FbiText.labelSmall.copyWith(color: FbiColors.successGreen),
                              ),
                            ],
                          ),
                        ),
                        const Icon(Icons.chevron_right, color: FbiColors.textMuted),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
