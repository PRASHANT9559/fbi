/// Settings screen — controls Hybrid Mode (offline shard engine +
/// opt-in online OSINT & enrichment). Offline engine remains authoritative.
library;

import 'package:flutter/material.dart';

import 'package:fbi_intel/data/offline/fbi_repository.dart';
import 'package:fbi_intel/data/online/online_client.dart';
import 'package:fbi_intel/data/online/pincode_service.dart';
import 'package:fbi_intel/theme/fbi_theme.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({
    super.key,
    this.onBack,
    this.onOpenApiKeys,
    this.onOpenOnlineHub,
    this.onOpenSchemaHub,
    this.onOpenDrafts,
  });

  final VoidCallback? onBack;
  final VoidCallback? onOpenApiKeys;
  final VoidCallback? onOpenOnlineHub;
  final VoidCallback? onOpenSchemaHub;
  final VoidCallback? onOpenDrafts;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _onlineEnabled = false;
  bool _loaded = false;
  int _pincodeCached = 0;
  int _onlineCached = 0;
  Map<String, int> _byProvider = const {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final enabled = await OnlineModeService.instance.isEnabled();
    final pinCount = await PincodeService.instance.cachedCount();
    final onlineCount = await OnlineModeService.instance.cacheStore.count();
    final byProv = await OnlineModeService.instance.cacheStore
        .countsByProvider();
    if (!mounted) return;
    setState(() {
      _onlineEnabled = enabled;
      _pincodeCached = pinCount;
      _onlineCached = onlineCount;
      _byProvider = byProv;
      _loaded = true;
    });
  }

  Future<void> _clearCaches() async {
    final pinRemoved = await PincodeService.instance.clearCache();
    final onlineRemoved = await OnlineModeService.instance.cacheStore
        .clearAll();
    if (!mounted) return;
    setState(() {
      _pincodeCached = 0;
      _onlineCached = 0;
      _byProvider = const {};
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Cleared ${pinRemoved + onlineRemoved} cached online result(s)',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final engineReady = FbiRepository.ready();
    final totalCached = _pincodeCached + _onlineCached;
    return Scaffold(
      backgroundColor: FbiColors.bgBase,
      body: SafeArea(
        child: Column(
          children: [
            TacticalHeader(
              title: 'SETTINGS / HYBRID MODE',
              subtitle: 'Offline shard engine + opt-in online OSINT',
              onBack: widget.onBack,
            ),
            const SizedBox(height: 12),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                children: [
                  TacticalCard(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('DATA SOURCES', style: FbiText.titleMedium),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            TacticalBadge(
                              text: engineReady
                                  ? 'ENGINE READY'
                                  : 'DATA UNAVAILABLE',
                              color: engineReady
                                  ? FbiColors.successGreen
                                  : FbiColors.alertCrimson,
                            ),
                            const SizedBox(width: 8),
                            const Expanded(
                              child: Text(
                                'SQLite shards (offline, authoritative)',
                                style: FbiText.bodyMedium,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            TacticalBadge(
                              text: _onlineEnabled
                                  ? 'HYBRID ONLINE'
                                  : 'OFFLINE ONLY',
                              color: _onlineEnabled
                                  ? FbiColors.accentCyan
                                  : FbiColors.textMuted,
                            ),
                            const SizedBox(width: 8),
                            const Expanded(
                              child: Text(
                                '7 free public APIs + keyed HIBP/Maps/X adapters',
                                style: FbiText.bodyMedium,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  TacticalCard(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'ONLINE HYBRID MODE',
                          style: FbiText.titleMedium,
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Disabled by default. When enabled, online lookups enrich '
                          'records and dedicated OSINT tools (India Post Pincode, OSM '
                          'Nominatim/Google Geo, Razorpay IFSC, ipwho.is IP/ASN, Google '
                          'DNS/Gravatar, GitHub/GitLab/Reddit/Keybase/HN username OSINT, '
                          'PwnedPasswords k-anonymity, Blockstream BTC / Blockscout ETH). '
                          'All results cache locally with explicit source labels.',
                          style: FbiText.bodySmall,
                        ),
                        const SizedBox(height: 12),
                        if (!_loaded)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 8),
                            child: TacticalLoadingIndicator(
                              label: 'LOADING SETTINGS...',
                            ),
                          )
                        else
                          Row(
                            children: [
                              const Expanded(
                                child: Text(
                                  'Enable Online Hybrid Enrichment',
                                  style: FbiText.bodyLarge,
                                ),
                              ),
                              Switch(
                                value: _onlineEnabled,
                                activeColor: FbiColors.textInverse,
                                activeTrackColor: FbiColors.accentCyan,
                                onChanged: (value) async {
                                  await OnlineModeService.instance.setEnabled(
                                    value,
                                  );
                                  if (!mounted) return;
                                  setState(() => _onlineEnabled = value);
                                },
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  TacticalButton(
                    text: 'OPEN ONLINE OSINT HUB',
                    icon: Icons.public,
                    expand: true,
                    onClick: () => widget.onOpenOnlineHub?.call(),
                  ),
                  const SizedBox(height: 10),
                  TacticalButton(
                    text: 'MANAGE API KEYS',
                    icon: Icons.key,
                    isPrimary: false,
                    expand: true,
                    onClick: () => widget.onOpenApiKeys?.call(),
                  ),
                  const SizedBox(height: 10),
                  TacticalButton(
                    text: 'PRIVACY, EVIDENCE & SCHEMA HUB',
                    icon: Icons.table_chart,
                    isPrimary: false,
                    expand: true,
                    onClick: () => widget.onOpenSchemaHub?.call(),
                  ),
                  const SizedBox(height: 10),
                  TacticalButton(
                    text: 'ENCRYPTED LOCAL DRAFTS',
                    icon: Icons.lock_outline,
                    isPrimary: false,
                    expand: true,
                    onClick: () => widget.onOpenDrafts?.call(),
                  ),
                  const SizedBox(height: 12),
                  TacticalCard(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'LOCAL HYBRID CACHE',
                          style: FbiText.titleMedium,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '$totalCached cached result(s) ($_pincodeCached pincode, $_onlineCached OSINT/enrichment)',
                          style: FbiText.bodyMedium,
                        ),
                        if (_byProvider.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          for (final entry in _byProvider.entries)
                            Text(
                              '• ${entry.key}: ${entry.value}',
                              style: FbiText.bodySmall,
                            ),
                        ],
                        const SizedBox(height: 12),
                        TacticalButton(
                          text: 'CLEAR ALL ONLINE CACHE',
                          isPrimary: false,
                          expand: true,
                          onClick: _clearCaches,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  const TacticalCollisionAlert(
                    title: 'TRUTH RULE',
                    message:
                        'Offline shards stay authoritative. Online results always '
                        'carry an explicit source label and never auto-overwrite shards.',
                    badgeText: 'POLICY',
                    isCrimson: false,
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
