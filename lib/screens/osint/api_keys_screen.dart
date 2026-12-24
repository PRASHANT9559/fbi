/// API key management — opt-in credentials for online features.
///
/// Keys are stored in platform secure storage. This screen never logs a key,
/// never writes one to a shard, and never enables a network call by itself.
library;

import 'package:flutter/material.dart';

import 'package:fbi_intel/data/online/api_key_store.dart';
import 'package:fbi_intel/data/online/provider_catalog.dart';
import 'package:fbi_intel/theme/fbi_theme.dart';

class ApiKeysScreen extends StatefulWidget {
  const ApiKeysScreen({super.key, this.onBack});

  final VoidCallback? onBack;

  @override
  State<ApiKeysScreen> createState() => _ApiKeysScreenState();
}

class _ApiKeysScreenState extends State<ApiKeysScreen> {
  final ApiKeyStore _store = ApiKeyStore.instance;
  final Map<String, TextEditingController> _controllers = {};
  final Map<String, bool> _hasKey = {};
  final Map<String, String> _masked = {};
  final Map<String, bool> _obscure = {};
  String? _notice;

  @override
  void initState() {
    super.initState();
    for (final provider in apiProviders) {
      if (!provider.needsKey) continue;
      _controllers[provider.id] = TextEditingController();
      _obscure[provider.id] = true;
    }
    _load();
  }

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    for (final provider in apiProviders) {
      if (!provider.needsKey) continue;
      final value = await _store.read(provider);
      _hasKey[provider.id] = value != null && value.trim().isNotEmpty;
      _masked[provider.id] = value == null ? '' : ApiKeyStore.mask(value);
    }
    if (!mounted) return;
    setState(() {});
  }

  Future<void> _save(ApiProvider provider) async {
    final value = _controllers[provider.id]?.text ?? '';
    if (value.trim().isEmpty) {
      setState(() => _notice = 'Paste a key first, or use Delete to remove it.');
      return;
    }
    await _store.write(provider, value);
    _controllers[provider.id]?.clear();
    if (!mounted) return;
    setState(() {
      _hasKey[provider.id] = true;
      _masked[provider.id] = ApiKeyStore.mask(value);
      _notice = 'Stored ${provider.label} key in secure storage.';
    });
  }

  Future<void> _delete(ApiProvider provider) async {
    await _store.delete(provider);
    _controllers[provider.id]?.clear();
    if (!mounted) return;
    setState(() {
      _hasKey[provider.id] = false;
      _masked[provider.id] = '';
      _notice = 'Removed ${provider.label} key.';
    });
  }

  Widget _providerCard(ApiProvider provider) {
    final stored = _hasKey[provider.id] ?? false;
    final controller = _controllers[provider.id]!;
    final hidden = _obscure[provider.id] ?? true;

    return TacticalCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(provider.label, style: FbiText.titleMedium),
              ),
              TacticalBadge(
                text: stored ? 'KEY STORED' : 'NO KEY',
                color: stored ? FbiColors.successGreen : FbiColors.textMuted,
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            provider.feature,
            style: FbiText.labelSmall.copyWith(color: FbiColors.accentCyan),
          ),
          const SizedBox(height: 6),
          Text(provider.description, style: FbiText.bodySmall),
          const SizedBox(height: 4),
          Text(
            'Get it: ${provider.signupHint}',
            style: FbiText.bodySmall.copyWith(color: FbiColors.textSecondary),
          ),
          if (stored)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'Stored: ${_masked[provider.id]}',
                style: FbiText.labelSmall.copyWith(color: FbiColors.successGreen),
              ),
            ),
          if (provider.available)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                stored
                    ? 'WIRED & READY — active whenever Online Mode is enabled in Settings.'
                    : 'CLIENT WIRED — store key above and enable Online Mode to activate.',
                style: FbiText.bodySmall.copyWith(
                  color: stored ? FbiColors.successGreen : FbiColors.accentCyan,
                ),
              ),
            )
          else
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'UI ONLY — no request is made until this provider is wired.',
                style: FbiText.bodySmall.copyWith(color: FbiColors.accentAmber),
              ),
            ),
          const SizedBox(height: 10),
          TextField(
            controller: controller,
            obscureText: hidden,
            style: FbiText.bodyLarge,
            decoration: InputDecoration(
              labelText: '${provider.keyName} (new value)',
              labelStyle: FbiText.bodyMedium,
              border: const OutlineInputBorder(),
              suffixIcon: IconButton(
                onPressed: () =>
                    setState(() => _obscure[provider.id] = !hidden),
                icon: Icon(hidden ? Icons.visibility : Icons.visibility_off),
                tooltip: hidden ? 'Show key' : 'Hide key',
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TacticalButton(
                  text: 'SAVE KEY',
                  onClick: () => _save(provider),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TacticalButton(
                  text: 'DELETE',
                  isDanger: true,
                  enabled: stored,
                  onClick: () => _delete(provider),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final keyed = apiProviders.where((p) => p.needsKey).toList();
    final keyless = apiProviders.where((p) => !p.needsKey).toList();

    return Scaffold(
      backgroundColor: FbiColors.bgBase,
      body: SafeArea(
        child: Column(
          children: [
            TacticalHeader(
              title: 'API KEYS / ONLINE PROVIDERS',
              subtitle: 'Secure storage · opt-in · never in shards',
              onBack: widget.onBack,
            ),
            const SizedBox(height: 12),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                children: [
                  const TacticalCollisionAlert(
                    title: 'CREDENTIAL HANDLING',
                    message: 'Keys are stored in Android Keystore / iOS Keychain. '
                        'They are never logged, never written to SQLite shards, and '
                        'never sent to the Rust engine. Saving a key alone does not '
                        'enable a network call.',
                    badgeText: 'SECURE',
                    isCrimson: false,
                  ),
                  if (_notice != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      _notice!,
                      style: FbiText.bodyMedium.copyWith(color: FbiColors.successGreen),
                    ),
                  ],
                  const SizedBox(height: 16),
                  Text(
                    'PROVIDERS REQUIRING A KEY (${keyed.length})',
                    style: FbiText.labelLarge.copyWith(color: FbiColors.accentCyan),
                  ),
                  const SizedBox(height: 8),
                  for (final provider in keyed) ...[
                    _providerCard(provider),
                    const SizedBox(height: 12),
                  ],
                  Text(
                    'NO KEY NEEDED (${keyless.length})',
                    style: FbiText.labelLarge.copyWith(color: FbiColors.accentCyan),
                  ),
                  const SizedBox(height: 8),
                  TacticalCard(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final provider in keyless) ...[
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '${provider.label} — ${provider.feature}',
                                  style: FbiText.bodyMedium,
                                ),
                              ),
                              const SizedBox(width: 8),
                              TacticalBadge(
                                text: provider.available ? 'ONLINE WIRED' : 'ON-DEVICE',
                                color: provider.available
                                    ? FbiColors.successGreen
                                    : FbiColors.accentCyan,
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                        ],
                      ],
                    ),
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
