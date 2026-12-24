/// Hybrid Device & IP Network Intelligence screen:
/// - Live IPv4 Geolocation + ASN + ISP + Proxy/Hosting check via ipwho.is (zero key)
/// - Keeps illustrative handset migration sample cards clearly labelled below.
library;

import 'dart:async';

import 'package:flutter/material.dart';

import 'package:fbi_intel/data/offline/indian_validators.dart';
import 'package:fbi_intel/data/online/network_intel_service.dart';
import 'package:fbi_intel/data/online/online_client.dart';
import 'package:fbi_intel/models/online_intel.dart';
import 'package:fbi_intel/models/record.dart';
import 'package:fbi_intel/theme/fbi_theme.dart';
import 'package:fbi_intel/core/result.dart';

class DeviceFingerprintScreen extends StatefulWidget {
  const DeviceFingerprintScreen({super.key, this.onBack, this.initialIp});

  final VoidCallback? onBack;
  final String? initialIp;

  @override
  State<DeviceFingerprintScreen> createState() =>
      _DeviceFingerprintScreenState();
}

class _DeviceFingerprintScreenState extends State<DeviceFingerprintScreen> {
  final TextEditingController _ipController = TextEditingController();
  Timer? _autoTimer;
  String? _lastAutoIp;
  bool _loading = false;
  IpIntelResult? _ipResult;
  String? _error;

  @override
  void initState() {
    super.initState();
    final seed = widget.initialIp?.trim() ?? '';
    if (seed.isNotEmpty) {
      _ipController.text = seed;
    }
    _ipController.addListener(_onIpChanged);
    if (seed.isNotEmpty) {
      _onIpChanged();
    }
  }

  void _onIpChanged() {
    final ip = _ipController.text.trim();
    if (ip == _lastAutoIp ||
        !RegExp(r'^\d{1,3}(?:\.\d{1,3}){3}$').hasMatch(ip) ||
        IndianValidators.validate('last_known_ip', ip) != null ||
        NetworkIntelService.isPrivateOrReservedIpv4(ip)) {
      return;
    }
    _autoTimer?.cancel();
    _autoTimer = Timer(const Duration(milliseconds: 550), () async {
      if (!mounted || _loading) return;
      if (!await OnlineModeService.instance.isEnabled() || !mounted) return;
      _lastAutoIp = ip;
      await _lookupIp();
    });
  }

  @override
  void dispose() {
    _autoTimer?.cancel();
    _ipController.removeListener(_onIpChanged);
    _ipController.dispose();
    super.dispose();
  }

  Future<void> _lookupIp() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    final res = await NetworkIntelService.instance.lookupIp(_ipController.text);
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (res is RepoSuccess<IpIntelResult>) {
        _ipResult = res.value;
      } else if (res is RepoFailure<IpIntelResult>) {
        _error = res.message;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final ip = _ipResult;
    return Scaffold(
      backgroundColor: FbiColors.bgBase,
      body: SafeArea(
        child: Column(
          children: [
            TacticalHeader(
              title: 'DEVICE & IP INTELLIGENCE',
              subtitle: 'Live IPv4 Geo/ASN Trace + Handset Timeline',
              onBack: widget.onBack,
              actions: [
                TacticalBadge(
                  text: ip == null ? 'HYBRID READY' : ip.source.toUpperCase(),
                  color: FbiColors.accentCyan,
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
                  TacticalCard(
                    borderColor: FbiColors.accentCyan,
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text(
                          'LIVE PUBLIC IP GEOLOCATION & ASN (ZERO KEY)',
                          style: FbiText.titleMedium,
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Traces public IPv4 addresses via ipwho.is (ISP, ASN, city, '
                          'coordinates, mobile/proxy flags). Private RFC1918 IPs are rejected locally.',
                          style: FbiText.bodySmall,
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: _ipController,
                          keyboardType: TextInputType.number,
                          style: FbiText.bodyLarge,
                          decoration: const InputDecoration(
                            labelText: 'Public IPv4 (e.g. 8.8.8.8)',
                            border: OutlineInputBorder(),
                          ),
                          onSubmitted: (_) => _lookupIp(),
                        ),
                        const SizedBox(height: 8),
                        TacticalButton(
                          text: _loading ? 'TRACING IP...' : 'TRACE IP & ASN (ONLINE)',
                          icon: Icons.router,
                          expand: true,
                          onClick: _lookupIp,
                        ),
                        if (_error != null) ...[
                          const SizedBox(height: 8),
                          Text(
                            _error!,
                            style: FbiText.bodySmall.copyWith(color: FbiColors.accentAmber),
                          ),
                        ],
                        if (ip != null) ...[
                          const SizedBox(height: 12),
                          TacticalCard(
                            backgroundColor: FbiColors.surfaceElevated,
                            borderColor: ip.isProxy
                                ? FbiColors.alertCrimson
                                : FbiColors.successGreen,
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        ip.ip,
                                        style: FbiText.titleMedium.copyWith(
                                          fontFamily: 'monospace',
                                        ),
                                      ),
                                    ),
                                    TacticalBadge(
                                      text: ip.source,
                                      color: FbiColors.accentCyan,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Location: ${ip.city}, ${ip.region}, ${ip.country} (${ip.countryCode})',
                                  style: FbiText.bodyMedium.copyWith(color: FbiColors.textPrimary),
                                ),
                                Text(
                                  'ISP / Org: ${ip.isp} · ${ip.org} (${ip.asn})',
                                  style: FbiText.bodySmall,
                                ),
                                if (ip.latitude != null && ip.longitude != null)
                                  Text(
                                    'Coords: ${ip.latitude!.toStringAsFixed(4)}, ${ip.longitude!.toStringAsFixed(4)} · TZ ${ip.timezone}',
                                    style: FbiText.bodySmall.copyWith(fontFamily: 'monospace'),
                                  ),
                                const SizedBox(height: 6),
                                Wrap(
                                  spacing: 6,
                                  children: [
                                    if (ip.isMobile)
                                      const TacticalBadge(
                                        text: 'MOBILE CARRIER',
                                        color: FbiColors.infoBlue,
                                      ),
                                    if (ip.isProxy)
                                      const TacticalBadge(
                                        text: 'PROXY / VPN / TOR',
                                        color: FbiColors.alertCrimson,
                                      ),
                                    if (ip.isHosting)
                                      const TacticalBadge(
                                        text: 'DATACENTER / HOSTING',
                                        color: FbiColors.accentAmber,
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'ILLUSTRATIVE DEMO TIMELINE (NOT REAL INTELLIGENCE)',
                    style: FbiText.labelSmall.copyWith(color: FbiColors.textMuted),
                  ),
                  const SizedBox(height: 10),
                  for (var i = 0; i < _demoDevices.length; i++) ...[
                    _DeviceCard(device: _demoDevices[i]),
                    if (i < _demoDevices.length - 1) const SizedBox(height: 12),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DeviceEntry {
  const _DeviceEntry({
    required this.year,
    required this.model,
    required this.os,
    required this.ipRange,
    this.alert,
    this.isInternational = false,
  });

  final String year;
  final String model;
  final String os;
  final String ipRange;
  final String? alert;
  final bool isInternational;
}

const List<_DeviceEntry> _demoDevices = [
  _DeviceEntry(
    year: '2020',
    model: 'OnePlus 7T (HD1901)',
    os: 'Android 10',
    ipRange: 'Delhi NCR (182.72.x.x)',
  ),
  _DeviceEntry(
    year: '2022',
    model: 'Apple iPhone 13 Pro',
    os: 'iOS 16.4',
    ipRange: 'Mumbai MMR (49.36.x.x)',
    alert: 'SAMPLE UPGRADE',
  ),
];

class _DeviceCard extends StatelessWidget {
  const _DeviceCard({required this.device});

  final _DeviceEntry device;

  @override
  Widget build(BuildContext context) {
    final hasAlert = device.alert != null;
    return TacticalCard(
      shape: FbiShapes.medium,
      borderColor: hasAlert
          ? FbiColors.accentAmber.withValues(alpha: 0.5)
          : FbiColors.surfaceHighlight,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${device.year} · ${device.model}',
                  style: FbiText.titleMedium,
                ),
              ),
              if (hasAlert)
                TacticalBadge(text: device.alert!, color: FbiColors.accentAmber),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'OS: ${device.os} · ${device.ipRange}',
            style: FbiText.bodySmall,
          ),
        ],
      ),
    );
  }
}
