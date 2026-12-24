/// Unified Online OSINT & Enrichment Hub.
///
/// Brings together all zero-key public lookups (India Post Pincode, OSM
/// Nominatim Geocoding, Razorpay IFSC Bank Directory, ipwho.is IP/ASN trace,
/// Google DoH Email MX/Gravatar) and shortcuts to specialized hybrid screens.
/// Never invents data; always labels results with `source`.
library;

import 'dart:async';

import 'package:flutter/material.dart';

import 'package:fbi_intel/data/offline/indian_validators.dart';
import 'package:fbi_intel/data/online/geocoding_service.dart';
import 'package:fbi_intel/data/online/ifsc_service.dart';
import 'package:fbi_intel/data/online/network_intel_service.dart';
import 'package:fbi_intel/data/online/online_client.dart';
import 'package:fbi_intel/data/online/pincode_service.dart';
import 'package:fbi_intel/models/online_intel.dart';
import 'package:fbi_intel/models/pincode.dart';
import 'package:fbi_intel/models/record.dart';
import 'package:fbi_intel/theme/fbi_theme.dart';
import 'package:fbi_intel/core/result.dart';

class OnlineOsintHubScreen extends StatefulWidget {
  const OnlineOsintHubScreen({
    super.key,
    this.initialTab = 0,
    this.initialQuery,
    this.onBack,
    this.onOpenSettings,
    this.onOpenApiKeys,
    this.onOpenUsernameOsint,
    this.onOpenEmailBreach,
    this.onOpenDeviceIp,
    this.onOpenCrypto,
    this.onOpenMap,
  });

  final int initialTab;
  final String? initialQuery;
  final VoidCallback? onBack;
  final VoidCallback? onOpenSettings;
  final VoidCallback? onOpenApiKeys;
  final VoidCallback? onOpenUsernameOsint;
  final VoidCallback? onOpenEmailBreach;
  final VoidCallback? onOpenDeviceIp;
  final VoidCallback? onOpenCrypto;
  final VoidCallback? onOpenMap;

  @override
  State<OnlineOsintHubScreen> createState() => _OnlineOsintHubScreenState();
}

class _OnlineOsintHubScreenState extends State<OnlineOsintHubScreen> {
  int _tab = 0; // 0 IFSC | 1 Geo/PIN | 2 IP/Email | 3 Tools
  bool _onlineEnabled = false;

  // IFSC state
  final TextEditingController _ifscCtrl = TextEditingController();
  bool _loadingIfsc = false;
  IfscInfo? _ifscInfo;
  String? _ifscError;

  // Geo / PIN state
  final TextEditingController _geoCtrl = TextEditingController();
  bool _loadingGeo = false;
  PincodeLookup? _pincodeResult;
  GeoPointResult? _geoResult;
  String? _geoError;

  // IP / Email Domain state
  final TextEditingController _netCtrl = TextEditingController();
  bool _loadingNet = false;
  IpIntelResult? _ipResult;
  EmailDomainIntel? _emailDnsResult;
  String? _netError;

  Timer? _autoTimer;
  String? _lastAutoIfsc;
  String? _lastAutoGeo;
  String? _lastAutoNet;

  @override
  void initState() {
    super.initState();
    _tab = widget.initialTab.clamp(0, 3);
    final seed = widget.initialQuery?.trim() ?? '';
    if (seed.isNotEmpty) {
      if (_tab == 0) _ifscCtrl.text = seed;
      if (_tab == 1) _geoCtrl.text = seed;
      if (_tab == 2) _netCtrl.text = seed;
    }
    _ifscCtrl.addListener(_onIfscChanged);
    _geoCtrl.addListener(_onGeoChanged);
    _netCtrl.addListener(_onNetChanged);
    _refreshStatus(autoTriggerInitial: seed.isNotEmpty);
  }

  @override
  void dispose() {
    _autoTimer?.cancel();
    _ifscCtrl.removeListener(_onIfscChanged);
    _geoCtrl.removeListener(_onGeoChanged);
    _netCtrl.removeListener(_onNetChanged);
    _ifscCtrl.dispose();
    _geoCtrl.dispose();
    _netCtrl.dispose();
    super.dispose();
  }

  void _onIfscChanged() {
    final val = _ifscCtrl.text.trim().toUpperCase();
    if (!_onlineEnabled ||
        val == _lastAutoIfsc ||
        IndianValidators.validate('ifsc_code', val) != null) {
      return;
    }
    _scheduleAuto(() {
      _lastAutoIfsc = val;
      _runIfsc();
    });
  }

  void _onGeoChanged() {
    final val = _geoCtrl.text.trim();
    if (!_onlineEnabled ||
        val == _lastAutoGeo ||
        !RegExp(r'^[1-9]\d{5}$').hasMatch(val)) {
      return;
    }
    _scheduleAuto(() {
      _lastAutoGeo = val;
      _runGeo();
    });
  }

  void _onNetChanged() {
    final val = _netCtrl.text.trim();
    final isIp = RegExp(r'^\d{1,3}(?:\.\d{1,3}){3}$').hasMatch(val) &&
        IndianValidators.validate('last_known_ip', val) == null &&
        !NetworkIntelService.isPrivateOrReservedIpv4(val);
    final isEmail = val.contains('@') &&
        IndianValidators.validate('primary_email', val) == null;
    if (!_onlineEnabled || val == _lastAutoNet || (!isIp && !isEmail)) {
      return;
    }
    _scheduleAuto(() {
      _lastAutoNet = val;
      _runNet();
    });
  }

  void _scheduleAuto(VoidCallback action) {
    _autoTimer?.cancel();
    _autoTimer = Timer(const Duration(milliseconds: 550), () {
      if (mounted && _onlineEnabled) action();
    });
  }

  Future<void> _refreshStatus({bool autoTriggerInitial = false}) async {
    final enabled = await OnlineModeService.instance.isEnabled();
    if (!mounted) return;
    setState(() => _onlineEnabled = enabled);
    if (autoTriggerInitial && enabled) {
      if (_tab == 0) _onIfscChanged();
      if (_tab == 1) _onGeoChanged();
      if (_tab == 2) _onNetChanged();
    }
  }

  Future<void> _runIfsc() async {
    if (_loadingIfsc) return;
    setState(() {
      _loadingIfsc = true;
      _ifscError = null;
    });
    final res = await IfscService.instance.lookup(_ifscCtrl.text);
    if (!mounted) return;
    setState(() {
      _loadingIfsc = false;
      if (res is RepoSuccess<IfscInfo>) {
        _ifscInfo = res.value;
      } else if (res is RepoFailure<IfscInfo>) {
        _ifscError = res.message;
      }
    });
  }

  Future<void> _runGeo() async {
    if (_loadingGeo) return;
    final query = _geoCtrl.text.trim();
    if (query.isEmpty) {
      setState(() => _geoError = 'Enter a 6-digit pincode or Indian address.');
      return;
    }
    setState(() {
      _loadingGeo = true;
      _geoError = null;
      _pincodeResult = null;
      _geoResult = null;
    });

    final isPin = RegExp(r'^[1-9]\d{5}$').hasMatch(query);
    if (isPin) {
      final pinRes = await PincodeService.instance.lookup(query);
      if (!mounted) return;
      if (pinRes is RepoSuccess<PincodeLookup>) {
        _pincodeResult = pinRes.value;
      } else if (pinRes is RepoFailure<PincodeLookup>) {
        _geoError = pinRes.message;
      }
    }

    final geoRes = await GeocodingService.instance.geocode(query);
    if (!mounted) return;
    setState(() {
      _loadingGeo = false;
      if (geoRes is RepoSuccess<GeoPointResult>) {
        _geoResult = geoRes.value;
        if (_pincodeResult != null) _geoError = null;
      } else if (geoRes is RepoFailure<GeoPointResult> && _pincodeResult == null) {
        _geoError ??= geoRes.message;
      }
    });
  }

  Future<void> _runNet() async {
    if (_loadingNet) return;
    final query = _netCtrl.text.trim();
    if (query.isEmpty) {
      setState(() => _netError = 'Enter a public IPv4 address or email address.');
      return;
    }
    setState(() {
      _loadingNet = true;
      _netError = null;
      _ipResult = null;
      _emailDnsResult = null;
    });

    if (query.contains('@')) {
      final res = await NetworkIntelService.instance.inspectEmailDomain(query);
      if (!mounted) return;
      setState(() {
        _loadingNet = false;
        if (res is RepoSuccess<EmailDomainIntel>) {
          _emailDnsResult = res.value;
        } else if (res is RepoFailure<EmailDomainIntel>) {
          _netError = res.message;
        }
      });
    } else {
      final res = await NetworkIntelService.instance.lookupIp(query);
      if (!mounted) return;
      setState(() {
        _loadingNet = false;
        if (res is RepoSuccess<IpIntelResult>) {
          _ipResult = res.value;
        } else if (res is RepoFailure<IpIntelResult>) {
          _netError = res.message;
        }
      });
    }
  }

  Widget _tabChip(String label, int index) {
    return Expanded(
      child: TacticalChip(
        text: label,
        isSelected: _tab == index,
        onClick: () => setState(() => _tab = index),
      ),
    );
  }

  Widget _ifscTab() {
    final info = _ifscInfo;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TacticalCard(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('IFSC BANK BRANCH LOOKUP (ZERO KEY)', style: FbiText.titleMedium),
              const SizedBox(height: 6),
              const Text(
                'Resolves RBI IFSC code via ifsc.razorpay.com — bank, branch, address, '
                'contact, MICR and UPI/IMPS/NEFT/RTGS support.',
                style: FbiText.bodySmall,
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _ifscCtrl,
                textCapitalization: TextCapitalization.characters,
                style: FbiText.bodyLarge,
                decoration: const InputDecoration(
                  labelText: 'IFSC code (e.g. SBIN0000691)',
                  border: OutlineInputBorder(),
                ),
                onSubmitted: (_) => _runIfsc(),
              ),
              const SizedBox(height: 8),
              TacticalButton(
                text: _loadingIfsc ? 'LOOKING UP...' : 'LOOKUP IFSC',
                icon: Icons.account_balance,
                expand: true,
                onClick: _runIfsc,
              ),
              if (_ifscError != null) ...[
                const SizedBox(height: 8),
                Text(_ifscError!, style: FbiText.bodySmall.copyWith(color: FbiColors.accentAmber)),
              ],
            ],
          ),
        ),
        if (info != null) ...[
          const SizedBox(height: 12),
          TacticalCard(
            borderColor: FbiColors.accentCyan,
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(child: Text(info.bank, style: FbiText.titleMedium)),
                    TacticalBadge(text: info.source, color: FbiColors.accentCyan),
                  ],
                ),
                const SizedBox(height: 4),
                Text('${info.ifsc} · Branch: ${info.branch}', style: FbiText.bodyMedium),
                if (info.address.isNotEmpty)
                  Text(info.address, style: FbiText.bodySmall),
                Text(
                  '${info.city}, ${info.district}, ${info.state}',
                  style: FbiText.bodySmall.copyWith(color: FbiColors.textPrimary),
                ),
                if (info.micr.isNotEmpty || info.swift.isNotEmpty)
                  Text(
                    'MICR: ${info.micr.isEmpty ? '—' : info.micr} · '
                    'SWIFT: ${info.swift.isEmpty ? '—' : info.swift}',
                    style: FbiText.bodySmall.copyWith(fontFamily: 'monospace'),
                  ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    if (info.upi) const TacticalBadge(text: 'UPI', color: FbiColors.successGreen),
                    if (info.imps) const TacticalBadge(text: 'IMPS', color: FbiColors.successGreen),
                    if (info.neft) const TacticalBadge(text: 'NEFT', color: FbiColors.infoBlue),
                    if (info.rtgs) const TacticalBadge(text: 'RTGS', color: FbiColors.infoBlue),
                  ],
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _geoTab() {
    final pin = _pincodeResult;
    final geo = _geoResult;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TacticalCard(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('HYBRID GEO & PINCODE LOOKUP', style: FbiText.titleMedium),
              const SizedBox(height: 6),
              const Text(
                '6-digit pincode checks India Post + Geocoder (Google Maps if key stored, '
                'else free OpenStreetMap Nominatim).',
                style: FbiText.bodySmall,
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _geoCtrl,
                style: FbiText.bodyLarge,
                decoration: const InputDecoration(
                  labelText: '6-digit pincode or address',
                  border: OutlineInputBorder(),
                ),
                onSubmitted: (_) => _runGeo(),
              ),
              const SizedBox(height: 8),
              TacticalButton(
                text: _loadingGeo ? 'RESOLVING...' : 'RESOLVE LOCATION',
                icon: Icons.place,
                expand: true,
                onClick: _runGeo,
              ),
              if (_geoError != null) ...[
                const SizedBox(height: 8),
                Text(_geoError!, style: FbiText.bodySmall.copyWith(color: FbiColors.accentAmber)),
              ],
            ],
          ),
        ),
        if (pin != null && pin.primary != null) ...[
          const SizedBox(height: 12),
          TacticalCard(
            borderColor: FbiColors.successGreen,
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text('India Post: ${pin.pincode}', style: FbiText.titleMedium),
                    ),
                    TacticalBadge(text: pin.source, color: FbiColors.successGreen),
                  ],
                ),
                Text(
                  '${pin.primary!.name} · ${pin.primary!.district}, ${pin.primary!.state}',
                  style: FbiText.bodyMedium,
                ),
                Text(
                  '${pin.postOffices.length} post office(s) found',
                  style: FbiText.bodySmall,
                ),
              ],
            ),
          ),
        ],
        if (geo != null) ...[
          const SizedBox(height: 12),
          TacticalCard(
            borderColor: FbiColors.accentCyan,
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Expanded(child: Text('GEOCODED COORDINATES', style: FbiText.titleMedium)),
                    TacticalBadge(text: geo.source, color: FbiColors.accentCyan),
                  ],
                ),
                const SizedBox(height: 4),
                Text(geo.displayName, style: FbiText.bodyMedium),
                Text(
                  '${geo.latitude.toStringAsFixed(5)}° N, ${geo.longitude.toStringAsFixed(5)}° E',
                  style: FbiText.bodySmall.copyWith(fontFamily: 'monospace'),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _netTab() {
    final ip = _ipResult;
    final email = _emailDnsResult;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TacticalCard(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('IP / EMAIL DOMAIN OSINT (ZERO KEY)', style: FbiText.titleMedium),
              const SizedBox(height: 6),
              const Text(
                'Enter a public IPv4 (geo, ISP, ASN, proxy flags via ipwho.is) or an '
                'email address (MX, SPF & Gravatar via dns.google).',
                style: FbiText.bodySmall,
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _netCtrl,
                style: FbiText.bodyLarge,
                decoration: const InputDecoration(
                  labelText: 'Public IPv4 or email address',
                  border: OutlineInputBorder(),
                ),
                onSubmitted: (_) => _runNet(),
              ),
              const SizedBox(height: 8),
              TacticalButton(
                text: _loadingNet ? 'QUERYING...' : 'RUN NETWORK CHECK',
                icon: Icons.lan,
                expand: true,
                onClick: _runNet,
              ),
              if (_netError != null) ...[
                const SizedBox(height: 8),
                Text(_netError!, style: FbiText.bodySmall.copyWith(color: FbiColors.accentAmber)),
              ],
            ],
          ),
        ),
        if (ip != null) ...[
          const SizedBox(height: 12),
          TacticalCard(
            borderColor: FbiColors.accentCyan,
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(child: Text(ip.ip, style: FbiText.titleMedium)),
                    TacticalBadge(text: ip.source, color: FbiColors.accentCyan),
                  ],
                ),
                Text('${ip.city}, ${ip.region}, ${ip.country}', style: FbiText.bodyMedium),
                Text('${ip.isp} · ${ip.asn}', style: FbiText.bodySmall),
              ],
            ),
          ),
        ],
        if (email != null) ...[
          const SizedBox(height: 12),
          TacticalCard(
            borderColor: FbiColors.successGreen,
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(child: Text(email.email, style: FbiText.titleMedium)),
                    TacticalBadge(text: email.source, color: FbiColors.successGreen),
                  ],
                ),
                Text(
                  'Domain ${email.domain} · MX: ${email.hasMx ? 'ACTIVE' : 'NONE'} · SPF: ${email.hasSpf ? 'YES' : 'NO'}',
                  style: FbiText.bodyMedium,
                ),
                if (email.mxHosts.isNotEmpty)
                  Text('MX Host: ${email.mxHosts.join(', ')}', style: FbiText.bodySmall),
                if (email.hasGravatar)
                  Text(
                    'Gravatar: ${email.gravatarDisplayName.isEmpty ? email.gravatarUrl : email.gravatarDisplayName}',
                    style: FbiText.bodySmall.copyWith(color: FbiColors.accentCyan),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _toolsTab() {
    Widget linkCard(String title, String sub, IconData icon, VoidCallback? onTap) {
      return TacticalCard(
        onClick: onTap,
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Icon(icon, color: FbiColors.accentCyan, size: 24),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: FbiText.titleMedium),
                  Text(sub, style: FbiText.bodySmall),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: FbiColors.textMuted),
          ],
        ),
      );
    }

    return Column(
      children: [
        linkCard(
          'Username OSINT Correlation',
          'GitHub, GitLab, Reddit, Keybase, HN + X API v2',
          Icons.alternate_email,
          widget.onOpenUsernameOsint,
        ),
        const SizedBox(height: 10),
        linkCard(
          'Email Breach & Password Radar',
          'DNS MX/Gravatar, k-Anonymity PwnedPasswords + HIBP v3',
          Icons.email,
          widget.onOpenEmailBreach,
        ),
        const SizedBox(height: 10),
        linkCard(
          'Crypto On-Chain Explorer',
          'Live BTC (Blockstream), ETH (Blockscout) & CoinGecko INR',
          Icons.currency_bitcoin,
          widget.onOpenCrypto,
        ),
        const SizedBox(height: 10),
        linkCard(
          'Device & IP Trace',
          'Live IPv4 geolocation, ASN, ISP & proxy/VPN flags',
          Icons.router,
          widget.onOpenDeviceIp,
        ),
        const SizedBox(height: 10),
        linkCard(
          'Hybrid Map Geocoding',
          'India Post centroids + OSM Nominatim / Google Maps',
          Icons.map,
          widget.onOpenMap,
        ),
        const SizedBox(height: 10),
        linkCard(
          'Manage API Keys',
          'Configure optional HIBP, Google Maps & X API v2 keys',
          Icons.key,
          widget.onOpenApiKeys,
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: FbiColors.bgBase,
      body: SafeArea(
        child: Column(
          children: [
            TacticalHeader(
              title: 'ONLINE OSINT HUB',
              subtitle: 'Hybrid enrichment · free public APIs + keyed adapters',
              onBack: widget.onBack,
              actions: [
                TacticalBadge(
                  text: _onlineEnabled ? 'ONLINE ON' : 'OFFLINE ONLY',
                  color: _onlineEnabled ? FbiColors.successGreen : FbiColors.accentAmber,
                ),
              ],
            ),
            if (!_onlineEnabled)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: TacticalCard(
                  borderColor: FbiColors.accentAmber,
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Online Mode is OFF by default. Enable it in Settings to query live APIs.',
                          style: FbiText.bodySmall,
                        ),
                      ),
                      const SizedBox(width: 8),
                      TacticalButton(
                        text: 'SETTINGS',
                        onClick: () => widget.onOpenSettings?.call(),
                      ),
                    ],
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: Row(
                children: [
                  _tabChip('IFSC', 0),
                  const SizedBox(width: 6),
                  _tabChip('Geo/PIN', 1),
                  const SizedBox(width: 6),
                  _tabChip('IP/Email', 2),
                  const SizedBox(width: 6),
                  _tabChip('Tools', 3),
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                child: _tab == 0
                    ? _ifscTab()
                    : _tab == 1
                        ? _geoTab()
                        : _tab == 2
                            ? _netTab()
                            : _toolsTab(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
