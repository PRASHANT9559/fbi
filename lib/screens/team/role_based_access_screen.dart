/// Port of the Kotlin/Compose `RoleBasedAccessScreen`.
///
/// DEMO / REFERENCE SCREEN: the roles and permission tables below are
/// illustrative schema reference data, not a live authorization policy. The
/// Flutter client does not enforce RBAC at runtime; local data is gated only by
/// the app lock, and the native `fbi_check_user_role` export is unavailable.
library;

import 'package:flutter/material.dart';

import 'package:fbi_intel/theme/fbi_theme.dart';

class _Role {
  const _Role({
    required this.name,
    required this.description,
    required this.accessLevel,
    required this.badgeColor,
  });

  final String name;
  final String description;
  final String accessLevel;
  final Color badgeColor;
}

const List<_Role> _roles = <_Role>[
  _Role(
    name: 'Commander / Admin',
    description:
        'Reference role definition: full local data access after the app-lock gate.',
    accessLevel: 'ILLUSTRATIVE',
    badgeColor: FbiColors.successGreen,
  ),
  _Role(
    name: 'Field Intelligence Analyst',
    description:
        'Reference role definition: search, graph and case workflows after unlock.',
    accessLevel: 'ILLUSTRATIVE',
    badgeColor: FbiColors.accentCyan,
  ),
  _Role(
    name: 'Field Officer / Viewer',
    description:
        'Reference role definition: direct lookup and profile view after unlock.',
    accessLevel: 'ILLUSTRATIVE',
    badgeColor: FbiColors.textSecondary,
  ),
];

class RoleBasedAccessScreen extends StatelessWidget {
  const RoleBasedAccessScreen({
    super.key,
    this.onBack,
    this.onManageRbacTables,
  });

  final VoidCallback? onBack;
  final VoidCallback? onManageRbacTables;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: FbiColors.bgBase,
      body: SafeArea(
        child: Column(
          children: [
            TacticalHeader(
              title: 'ROLE-BASED ACCESS CONTROL',
              subtitle: 'Schema Reference Only — No Runtime Authorization Boundary',
              onBack: onBack,
              actions: const [
                TacticalBadge(
                  text: 'NOT ENFORCED',
                  color: FbiColors.accentAmber,
                ),
              ],
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(
                  horizontal: FbiSpacing.spaceMd,
                  vertical: 8,
                ),
                children: [
                  const _NotEnforcedCard(),
                  const SizedBox(height: 14),
                  Text(
                    'ILLUSTRATIVE ROLE DEFINITIONS — NOT AN AUTHORIZATION BOUNDARY',
                    style: FbiText.labelSmall.copyWith(
                      color: FbiColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  for (final role in _roles) ...[
                    _RoleCard(role: role),
                    const SizedBox(height: 14),
                  ],
                  if (onManageRbacTables != null)
                    TacticalButton(
                      text: 'OPEN RBAC SCHEMA TABLES (MANUAL CRUD — NOT ENFORCED)',
                      icon: Icons.admin_panel_settings,
                      expand: true,
                      onClick: onManageRbacTables!,
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NotEnforcedCard extends StatelessWidget {
  const _NotEnforcedCard();

  @override
  Widget build(BuildContext context) {
    return TacticalCard(
      borderColor: FbiColors.accentAmber,
      padding: const EdgeInsets.all(16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          const Icon(
            Icons.lock_outline,
            size: 28,
            color: FbiColors.accentAmber,
            semanticLabel: 'RBAC not enforced',
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'RBAC IS NOT ENFORCED IN THIS BUILD',
                  style: FbiText.titleMedium.copyWith(
                    fontWeight: FontWeight.bold,
                    color: FbiColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Role and permission tables (24_access_control.sql) are '
                  'available for manual CRUD only. Every local dossier is '
                  'accessible after the app-lock gate; no per-user runtime '
                  'authorization check runs.',
                  style: FbiText.bodySmall.copyWith(
                    color: FbiColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RoleCard extends StatelessWidget {
  const _RoleCard({required this.role});

  final _Role role;

  @override
  Widget build(BuildContext context) {
    return TacticalCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  role.name,
                  style: FbiText.titleMedium.copyWith(
                    fontWeight: FontWeight.bold,
                    color: FbiColors.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              TacticalBadge(
                text: role.accessLevel,
                color: role.badgeColor,
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            role.description,
            style: FbiText.bodyMedium.copyWith(color: FbiColors.textSecondary),
          ),
        ],
      ),
    );
  }
}
