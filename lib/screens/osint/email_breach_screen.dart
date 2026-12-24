/// Hybrid Email Breach & Credential Exposure Radar:
/// - Live Email Check: free DNS MX/SPF + Gravatar check + HIBP v3 breaches when `hibp_api_key` is stored
/// - Live Password Exposure Check: zero-key HIBP Pwned Passwords k-anonymity API (5-char SHA-1 prefix only)
/// - Below live tools, keeps the original illustrative demo section clearly labelled.
library;

import 'dart:async';

import 'package:flutter/material.dart';

import 'package:fbi_intel/data/offline/indian_validators.dart';
import 'package:fbi_intel/data/online/breach_service.dart';
import 'package:fbi_intel/data/online/online_client.dart';
import 'package:fbi_intel/models/online_intel.dart';
import 'package:fbi_intel/models/record.dart';
import 'package:fbi_intel/theme/fbi_theme.dart';
import 'package:fbi_intel/core/result.dart';

class _DemoBreach {
  const _DemoBreach({
    required this.year,
    required this.source,
    required this.exposedData,
    required this.riskLevel,
    required this.riskColor,
  });

  final String year;
  final String source;
  final String exposedData;
  final String riskLevel;
  final Color riskColor;
}

const List<_DemoBreach> _demoBreaches = [
  _DemoBreach(
    year: '2019',
    source: 'LinkedIn Data Leak (Sample)',
    exposedData: 'Email + SHA-1 Password Hash',
    riskLevel: 'ELEVATED',
    riskColor: FbiColors.accentAmber,
  ),
  _DemoBreach(
    year: '2020',
    source: 'BigBasket E-Commerce Dump (Sample)',
    exposedData: 'Email + Phone Number + Delivery Address',
    riskLevel: 'HIGH RISK',
    riskColor: FbiColors.alertCrimson,
  ),
];

class EmailBreachScreen extends StatefulWidget {
  const EmailBreachScreen({super.key, this.onBack, this.initialEmail});

  final VoidCallback? onBack;
  final String? initialEmail;

  @override
  State<EmailBreachScreen> createState() => _EmailBreachScreenState();
}

class _EmailBreachScreenState extends State<EmailBreachScreen> {
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  Timer? _autoTimer;
  String? _lastAutoEmail;

  bool _checkingEmail = false;
  EmailBreachReport? _emailReport;
  String? _emailError;

  bool _checkingPassword = false;
  PasswordExposureResult? _passwordResult;
  String? _passwordError;

  @override
  void initState() {
    super.initState();
    final seed = widget.initialEmail?.trim() ?? '';
    if (seed.isNotEmpty) {
      _emailController.text = seed;
    }
    _emailController.addListener(_onEmailChanged);
    if (seed.isNotEmpty) {
      _onEmailChanged();
    }
  }

  void _onEmailChanged() {
    final email = _emailController.text.trim().toLowerCase();
    if (email == _lastAutoEmail ||
        IndianValidators.validate('primary_email', email) != null) {
      return;
    }
    _autoTimer?.cancel();
    _autoTimer = Timer(const Duration(milliseconds: 600), () async {
      if (!mounted || _checkingEmail) return;
      if (!await OnlineModeService.instance.isEnabled() || !mounted) return;
      _lastAutoEmail = email;
      await _lookupEmail();
    });
  }

  @override
  void dispose() {
    _autoTimer?.cancel();
    _emailController.removeListener(_onEmailChanged);
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _lookupEmail() async {
    if (_checkingEmail) return;
    setState(() {
      _checkingEmail = true;
      _emailError = null;
    });
    final res = await BreachService.instance.lookupEmail(_emailController.text);
    if (!mounted) return;
    setState(() {
      _checkingEmail = false;
      if (res is RepoSuccess<EmailBreachReport>) {
        _emailReport = res.value;
      } else if (res is RepoFailure<EmailBreachReport>) {
        _emailError = res.message;
      }
    });
  }

  Future<void> _checkPassword() async {
    if (_checkingPassword) return;
    setState(() {
      _checkingPassword = true;
      _passwordError = null;
    });
    final res =
        await BreachService.instance.checkPasswordExposure(_passwordController.text);
    if (!mounted) return;
    setState(() {
      _checkingPassword = false;
      if (res is RepoSuccess<PasswordExposureResult>) {
        _passwordResult = res.value;
      } else if (res is RepoFailure<PasswordExposureResult>) {
        _passwordError = res.message;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final report = _emailReport;
    final badgeText = report == null
        ? 'LIVE + DEMO'
        : report.hibpChecked
            ? '${report.breaches.length} BREACHES'
            : 'DNS CHECKED';
    final badgeColor = report != null && report.breaches.isNotEmpty
        ? FbiColors.alertCrimson
        : FbiColors.accentCyan;

    return Scaffold(
      backgroundColor: FbiColors.bgBase,
      body: SafeArea(
        child: Column(
          children: [
            TacticalHeader(
              title: 'BREACH & EXPOSURE RADAR',
              subtitle: 'HIBP v3 + DNS MX/Gravatar + k-Anonymity Password Check',
              onBack: widget.onBack,
              actions: [
                TacticalBadge(text: badgeText, color: badgeColor),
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
                          'LIVE EMAIL EXPOSURE CHECK (ONLINE)',
                          style: FbiText.titleMedium,
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Runs free DNS MX/SPF + Gravatar check immediately, plus '
                          'HIBP v3 breach lookup whenever hibp_api_key is saved.',
                          style: FbiText.bodySmall,
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: _emailController,
                          keyboardType: TextInputType.emailAddress,
                          style: FbiText.bodyLarge,
                          decoration: const InputDecoration(
                            labelText: 'Target email address',
                            border: OutlineInputBorder(),
                          ),
                          onSubmitted: (_) => _lookupEmail(),
                        ),
                        const SizedBox(height: 8),
                        TacticalButton(
                          text: _checkingEmail ? 'CHECKING...' : 'CHECK EMAIL ONLINE',
                          icon: Icons.security,
                          expand: true,
                          onClick: _lookupEmail,
                        ),
                        if (_emailError != null) ...[
                          const SizedBox(height: 8),
                          Text(
                            _emailError!,
                            style: FbiText.bodySmall.copyWith(color: FbiColors.accentAmber),
                          ),
                        ],
                        if (report != null) ...[
                          const SizedBox(height: 12),
                          _LiveEmailReportView(report: report),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  TacticalCard(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: const [
                            Expanded(
                              child: Text(
                                'PASSWORD / HASH EXPOSURE (ZERO KEY)',
                                style: FbiText.titleMedium,
                              ),
                            ),
                            TacticalBadge(
                              text: 'K-ANONYMITY',
                              color: FbiColors.successGreen,
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Hashes locally with SHA-1 and sends only the first 5 hex '
                          'chars to api.pwnedpasswords.com. Raw input never leaves device.',
                          style: FbiText.bodySmall,
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: _passwordController,
                          obscureText: true,
                          style: FbiText.bodyLarge,
                          decoration: const InputDecoration(
                            labelText: 'Suspect password / credential string',
                            border: OutlineInputBorder(),
                          ),
                          onSubmitted: (_) => _checkPassword(),
                        ),
                        const SizedBox(height: 8),
                        TacticalButton(
                          text: _checkingPassword ? 'CHECKING...' : 'CHECK EXPOSURE COUNT',
                          isPrimary: false,
                          expand: true,
                          onClick: _checkPassword,
                        ),
                        if (_passwordError != null) ...[
                          const SizedBox(height: 8),
                          Text(
                            _passwordError!,
                            style: FbiText.bodySmall.copyWith(color: FbiColors.accentAmber),
                          ),
                        ],
                        if (_passwordResult != null) ...[
                          const SizedBox(height: 10),
                          TacticalCollisionAlert(
                            title: _passwordResult!.isPwned
                                ? 'COMPROMISED IN BREACH CORPUS'
                                : 'NOT FOUND IN PWNED PASSWORDS',
                            message: _passwordResult!.isPwned
                                ? 'Seen ${_passwordResult!.occurrences} time(s) · '
                                    'prefix ${_passwordResult!.hashPrefix} · source: ${_passwordResult!.source}'
                                : '0 occurrences · prefix ${_passwordResult!.hashPrefix} · '
                                    'source: ${_passwordResult!.source}',
                            badgeText: _passwordResult!.isPwned ? 'EXPOSED' : 'CLEAN',
                            isCrimson: _passwordResult!.isPwned,
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    'ILLUSTRATIVE DEMO REFERENCE (NOT REAL INTELLIGENCE)',
                    style: FbiText.labelSmall.copyWith(color: FbiColors.textMuted),
                  ),
                  for (final breach in _demoBreaches) ...[
                    const SizedBox(height: 10),
                    _DemoBreachCard(breach: breach),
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

class _LiveEmailReportView extends StatelessWidget {
  const _LiveEmailReportView({required this.report});

  final EmailBreachReport report;

  @override
  Widget build(BuildContext context) {
    final dns = report.domainIntel;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                report.email,
                style: FbiText.titleMedium.copyWith(fontFamily: 'monospace'),
              ),
            ),
            TacticalBadge(text: report.source, color: FbiColors.accentCyan),
          ],
        ),
        const SizedBox(height: 6),
        if (dns != null) ...[
          Text(
            'Domain ${dns.domain}: MX ${dns.hasMx ? 'ACTIVE' : 'MISSING'}'
            '${dns.mxHosts.isNotEmpty ? ' (${dns.mxHosts.first})' : ''}'
            ' · SPF ${dns.hasSpf ? 'YES' : 'NO'}',
            style: FbiText.bodySmall.copyWith(color: FbiColors.textPrimary),
          ),
          if (dns.hasGravatar)
            Text(
              'Gravatar profile found: ${dns.gravatarDisplayName.isEmpty ? dns.gravatarUrl : dns.gravatarDisplayName}',
              style: FbiText.bodySmall.copyWith(color: FbiColors.successGreen),
            ),
        ],
        const SizedBox(height: 6),
        Text(
          report.hibpNote,
          style: FbiText.bodySmall.copyWith(
            color: report.hibpChecked ? FbiColors.textPrimary : FbiColors.accentAmber,
          ),
        ),
        for (final breach in report.breaches) ...[
          const SizedBox(height: 8),
          TacticalCard(
            backgroundColor: FbiColors.surfaceElevated,
            borderColor: FbiColors.alertCrimson.withValues(alpha: 0.5),
            padding: const EdgeInsets.all(10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${breach.breachDate} · ${breach.title}',
                        style: FbiText.titleMedium,
                      ),
                    ),
                    TacticalBadge(
                      text: breach.isVerified ? 'VERIFIED' : 'UNVERIFIED',
                      color: FbiColors.alertCrimson,
                    ),
                  ],
                ),
                if (breach.dataClasses.isNotEmpty)
                  Text(
                    'Exposed: ${breach.dataClasses.join(', ')}',
                    style: FbiText.bodySmall.copyWith(color: FbiColors.textSecondary),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _DemoBreachCard extends StatelessWidget {
  const _DemoBreachCard({required this.breach});

  final _DemoBreach breach;

  @override
  Widget build(BuildContext context) {
    return TacticalCard(
      borderColor: breach.riskColor.withValues(alpha: 0.4),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                breach.year,
                style: FbiText.labelSmall.copyWith(color: FbiColors.accentCyan),
              ),
              const SizedBox(width: 8),
              Expanded(child: Text(breach.source, style: FbiText.titleMedium)),
              TacticalBadge(text: breach.riskLevel, color: breach.riskColor),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Exposed Fields: ${breach.exposedData}',
            style: FbiText.bodySmall.copyWith(color: FbiColors.textSecondary),
          ),
        ],
      ),
    );
  }
}
