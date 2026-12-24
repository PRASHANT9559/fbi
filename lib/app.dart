/// Application root and navigation. Mirrors the Kotlin `MainActivity.FbiApp`
/// `Screen` sealed class with a single `Screen` value object + enum route.
library;

import 'package:flutter/material.dart';
import 'package:local_auth/local_auth.dart';

import 'package:fbi_intel/core/app_lock.dart';
import 'package:fbi_intel/models/schema_extensions.dart';
import 'package:fbi_intel/data/offline/scan_handoff.dart';
import 'package:fbi_intel/screens/core/index.dart';
import 'package:fbi_intel/screens/records/index.dart';
import 'package:fbi_intel/screens/graph/index.dart';
import 'package:fbi_intel/screens/capture/index.dart';
import 'package:fbi_intel/screens/insights/index.dart';
import 'package:fbi_intel/screens/financial/index.dart';
import 'package:fbi_intel/screens/security/index.dart';
import 'package:fbi_intel/screens/team/index.dart';
import 'package:fbi_intel/screens/osint/index.dart';
import 'package:fbi_intel/screens/field/index.dart';
import 'package:fbi_intel/theme/fbi_theme.dart';

enum Route {
  lock,
  search,
  ocrScan,
  liveOcr,
  qrScan,
  drafts,
  profile,
  graph,
  map,
  caseBoard,
  familyRelationship,
  batchSearch,
  reverseSearch,
  fuzzySearch,
  crossFieldSearch,
  searchHistory,
  bookmarks,
  graphCommunity,
  graphTemporal,
  graphComparison,
  egoNetwork,
  ai,
  predictiveLink,
  anomalyDetection,
  faceRecognition,
  ner,
  duplicateScore,
  autoCategorize,
  comms,
  cdrAnalysis,
  simSwap,
  towerMapping,
  imeiTracking,
  telecomMigration,
  financial,
  upiFlow,
  moneyMule,
  benamiNetwork,
  multiBankLink,
  gstPanCrossRef,
  digital,
  usernameCorrelation,
  emailBreach,
  deviceFingerprint,
  darkWebScanner,
  socialMediaTimeline,
  team,
  p2pSync,
  roleBasedAccess,
  sharedCaseBoard,
  activityLog,
  taskAssignment,
  fieldOps,
  geofence,
  proximity,
  fieldReport,
  voiceToText,
  liveGps,
  reports,
  intelligenceDashboard,
  autoIntelReport,
  timelineVisualization,
  networkStatistics,
  comparativeAnalysis,
  security,
  tamperDetection,
  steganography,
  qrShare,
  selfDestruct,
  deadMansSwitch,
  dataGovernance,
  settings,
  apiKeys,
  onlineHub,
  schemaExtensions,
  privacyCompliance,
  evidenceChain,
  rbacControl,
  dataQuality,
  importPipeline,
  backupRecovery,
  coreHardening,
  domainAudit,
  bodyProfile,
  crypto,
}

class Screen {
  const Screen(this.route, {this.uid = -1, this.name = '', this.caseName = ''});

  final Route route;
  final int uid;
  final String name;
  final String caseName;
}

class FbiApp extends StatefulWidget {
  const FbiApp({super.key, required this.engineStatus});

  /// Set once at startup from FbiRepository.shardPath()/configure().
  final String engineStatus;

  @override
  State<FbiApp> createState() => _FbiAppState();
}

class _FbiAppState extends State<FbiApp> with WidgetsBindingObserver {
  Screen _screen = const Screen(Route.lock);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) {
      _lock();
    }
  }

  void _lock() {
    if (_screen.route == Route.lock) return;
    setState(() => _screen = const Screen(Route.lock));
  }

  void _go(
    Route route, {
    int uid = -1,
    String name = '',
    String caseName = '',
  }) {
    setState(
      () => _screen = Screen(route, uid: uid, name: name, caseName: caseName),
    );
  }

  void _back() => _go(Route.search);

  Future<void> _authenticate(BuildContext context) async {
    final lock = AppLock.instance;
    bool enrolled;
    Duration lockout;
    try {
      enrolled = await lock.isEnrolled();
      lockout = enrolled ? await lock.remainingLockout() : Duration.zero;
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Secure storage unavailable')),
      );
      return;
    }
    if (!mounted) return;
    if (!enrolled) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Create a security PIN before using biometric unlock'),
        ),
      );
      return;
    }
    if (lockout > Duration.zero) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('PIN entry is temporarily locked — try again shortly'),
        ),
      );
      return;
    }
    final auth = LocalAuthentication();
    try {
      final ok = await auth.authenticate(
        localizedReason: 'Unlock the field intelligence vault',
        options: const AuthenticationOptions(
          biometricOnly: true,
          stickyAuth: true,
        ),
      );
      if (!mounted) return;
      if (ok) {
        _go(Route.search);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Biometric authentication failed')),
        );
      }
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Biometric authentication unavailable: $error')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return FbiTheme(
      darkTheme: true,
      child: Builder(
        builder: (context) {
          final route = _screen.route;
          final hideDemoBanner =
              route == Route.search ||
              route == Route.ocrScan ||
              route == Route.liveOcr ||
              route == Route.qrScan ||
              route == Route.drafts ||
              route == Route.qrShare ||
              route == Route.cdrAnalysis ||
              route == Route.faceRecognition ||
              route == Route.voiceToText ||
              route == Route.profile ||
              route == Route.graph ||
              route == Route.settings ||
              route == Route.apiKeys ||
              route == Route.onlineHub ||
              route == Route.schemaExtensions ||
              route == Route.privacyCompliance ||
              route == Route.evidenceChain ||
              route == Route.rbacControl ||
              route == Route.dataQuality ||
              route == Route.importPipeline ||
              route == Route.backupRecovery ||
              route == Route.coreHardening ||
              route == Route.domainAudit ||
              route == Route.bodyProfile ||
              route == Route.crypto ||
              route == Route.familyRelationship ||
              route == Route.dataGovernance ||
              route == Route.map;
          final ready = widget.engineStatus.startsWith('ENGINE READY');
          return Scaffold(
            body: Column(
              children: [
                if (hideDemoBanner)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 2,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            widget.engineStatus,
                            style: FbiText.labelSmall.copyWith(
                              color: ready
                                  ? const Color(0xFF69F0AE)
                                  : const Color(0xFFFF8A65),
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: () => _go(Route.onlineHub),
                          icon: const Icon(
                            Icons.public,
                            size: 16,
                            color: FbiColors.accentCyan,
                          ),
                          tooltip: 'Online OSINT Hub',
                          constraints: const BoxConstraints(
                            minWidth: 32,
                            minHeight: 32,
                          ),
                          padding: EdgeInsets.zero,
                        ),
                        IconButton(
                          onPressed: () => _go(Route.settings),
                          icon: const Icon(
                            Icons.settings,
                            size: 16,
                            color: FbiColors.textMuted,
                          ),
                          tooltip: 'Settings / hybrid mode',
                          constraints: const BoxConstraints(
                            minWidth: 32,
                            minHeight: 32,
                          ),
                          padding: EdgeInsets.zero,
                        ),
                      ],
                    ),
                  )
                else
                  const DemoDataBanner(),
                Expanded(child: _buildScreen(context)),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildScreen(BuildContext context) {
    final route = _screen.route;
    switch (route) {
      // Core
      case Route.lock:
        return LockScreen(
          onUnlock: () => _go(Route.search),
          onFingerprint: () => _authenticate(context),
        );
      case Route.search:
        return SearchScreen(
          onResultClick: (row) =>
              _go(Route.profile, uid: row.uid, name: row.name),
          onScanRecord: () => _go(Route.ocrScan),
          onBatchSearch: () => _go(Route.batchSearch),
          onReverseSearch: () => _go(Route.reverseSearch),
          onOnlineOsint: () => _go(Route.onlineHub),
          onGraphView: (row) => _go(Route.graph, uid: row.uid),
          onPinToCase: (row) => _go(Route.caseBoard),
        );
      case Route.ocrScan:
        return OcrScanScreen(
          onBack: () => _go(Route.search),
          onOpenDossier: (uid) => _go(Route.profile, uid: uid),
          onLiveScan: () => _go(Route.liveOcr),
          onOpenDrafts: () => _go(Route.drafts),
        );
      case Route.liveOcr:
        return LiveOcrScreen(
          onBack: () => _go(Route.ocrScan),
          onUseFrame: (bytes) {
            ScanHandoff.setImage(bytes, note: 'LIVE CAMERA FRAME — REVIEW');
            _go(Route.ocrScan);
          },
        );
      case Route.qrScan:
        return QrScanScreen(
          onBack: () => _go(Route.qrShare),
          onOpenRecord: (uid) => _go(Route.profile, uid: uid),
        );
      case Route.drafts:
        return DraftsScreen(
          onBack: _back,
          onOpenRecord: (uid) => _go(Route.profile, uid: uid),
        );
      case Route.profile:
        return ProfileScreen(
          uid: _screen.uid,
          name: _screen.name,
          onBack: _back,
          onEdit: () => _go(Route.dataGovernance),
          onShowGraph: () => _go(Route.graph, uid: _screen.uid),
          onShowMap: () => _go(Route.map, uid: _screen.uid),
          onManageRelations: () => _go(Route.familyRelationship),
          onOpenGovernance: () => _go(Route.dataGovernance),
        );
      case Route.graph:
        return GraphScreen(
          uid: _screen.uid,
          onBack: _back,
          onCommunityView: () => _go(Route.graphCommunity),
          onTemporalView: () => _go(Route.graphTemporal),
          onCompareView: () => _go(Route.graphComparison),
          onEgoView: () => _go(Route.egoNetwork),
          onPinToCase: () => _go(Route.caseBoard),
        );

      // Hubs
      case Route.ai:
        return _aiHub();
      case Route.comms:
        return _commsHub();
      case Route.financial:
        return _financialHub();
      case Route.digital:
        return _digitalHub();
      case Route.team:
        return _teamHub();
      case Route.fieldOps:
        return _fieldOpsHub();
      case Route.reports:
        return _reportsHub();
      case Route.security:
        return _securityHub();

      // Advanced search
      case Route.batchSearch:
        return PlaceholderScreen(title: 'Batch Search', onBack: _back);
      case Route.reverseSearch:
        return ReverseSearchScreen(onBack: _back);
      case Route.fuzzySearch:
        return PlaceholderScreen(
          title: 'Fuzzy Address Matching',
          onBack: _back,
        );
      case Route.crossFieldSearch:
        return PlaceholderScreen(
          title: 'Cross-Field Smart Search',
          onBack: _back,
        );
      case Route.searchHistory:
        return PlaceholderScreen(
          title: 'Search History + Saved',
          onBack: _back,
        );
      case Route.bookmarks:
        return PlaceholderScreen(title: 'Bookmarks / Favorites', onBack: _back);

      // Graph advanced
      case Route.graphCommunity:
        return GraphCommunityScreen(onBack: () => _go(Route.graph));
      case Route.graphTemporal:
        return GraphTemporalScreen(onBack: () => _go(Route.graph));
      case Route.graphComparison:
        return GraphComparisonScreen(onBack: () => _go(Route.graph));
      case Route.egoNetwork:
        return PlaceholderScreen(title: 'Ego Network', onBack: _back);

      // AI / ML
      case Route.predictiveLink:
        return PredictiveLinkScreen(onBack: () => _go(Route.ai));
      case Route.anomalyDetection:
        return AnomalyDetectionScreen(onBack: () => _go(Route.ai));
      case Route.faceRecognition:
        return FaceRecognitionScreen(onBack: () => _go(Route.ai));
      case Route.ner:
        return NERScreen(onBack: () => _go(Route.ai));
      case Route.duplicateScore:
        return PlaceholderScreen(
          title: 'Duplicate Probability Score',
          onBack: _back,
        );
      case Route.autoCategorize:
        return PlaceholderScreen(
          title: 'Auto-Categorize Records',
          onBack: _back,
        );

      // Communications
      case Route.cdrAnalysis:
        return CdrAnalysisScreen(onBack: () => _go(Route.comms));
      case Route.simSwap:
        return SimSwapScreen(onBack: () => _go(Route.comms));
      case Route.towerMapping:
        return PlaceholderScreen(
          title: 'Tower/Cell Location Mapping',
          onBack: _back,
        );
      case Route.imeiTracking:
        return ImeiTrackingScreen(onBack: () => _go(Route.comms));
      case Route.telecomMigration:
        return PlaceholderScreen(
          title: 'Telecom Circle Migration',
          onBack: _back,
        );

      // Financial
      case Route.upiFlow:
        return UpiFlowScreen(onBack: () => _go(Route.financial));
      case Route.moneyMule:
        return MoneyMuleScreen(onBack: () => _go(Route.financial));
      case Route.benamiNetwork:
        return BenamiNetworkScreen(onBack: () => _go(Route.financial));
      case Route.multiBankLink:
        return PlaceholderScreen(
          title: 'Multi-Bank Account Link',
          onBack: _back,
        );
      case Route.gstPanCrossRef:
        return PlaceholderScreen(
          title: 'GST/PAN Cross-Reference',
          onBack: _back,
        );

      // Digital
      case Route.usernameCorrelation:
        return UsernameCorrelationScreen(onBack: () => _go(Route.digital));
      case Route.emailBreach:
        return EmailBreachScreen(onBack: () => _go(Route.digital));
      case Route.deviceFingerprint:
        return DeviceFingerprintScreen(onBack: () => _go(Route.digital));
      case Route.darkWebScanner:
        return PlaceholderScreen(
          title: 'Dark Web Mention Scanner',
          onBack: _back,
        );
      case Route.socialMediaTimeline:
        return PlaceholderScreen(
          title: 'Social Media Activity Timeline',
          onBack: _back,
        );

      // Team
      case Route.p2pSync:
        return P2pSyncScreen(onBack: () => _go(Route.team));
      case Route.roleBasedAccess:
        return RoleBasedAccessScreen(
          onBack: () => _go(Route.team),
          onManageRbacTables: () => _go(Route.rbacControl),
        );
      case Route.sharedCaseBoard:
        return PlaceholderScreen(title: 'Shared Case Boards', onBack: _back);
      case Route.activityLog:
        return ActivityLogScreen(onBack: () => _go(Route.team));
      case Route.taskAssignment:
        return PlaceholderScreen(title: 'Task Assignment', onBack: _back);

      // Field Ops
      case Route.geofence:
        return GeofenceAlertScreen(onBack: () => _go(Route.fieldOps));
      case Route.proximity:
        return ProximityAlertScreen(onBack: () => _go(Route.fieldOps));
      case Route.fieldReport:
        return PlaceholderScreen(title: 'Field Report Template', onBack: _back);
      case Route.voiceToText:
        return VoiceToTextScreen(
          onBack: () => _go(Route.fieldOps),
          onOpenDrafts: () => _go(Route.drafts),
        );
      case Route.liveGps:
        return PlaceholderScreen(title: 'Live GPS Pin Drop', onBack: _back);

      // Reports
      case Route.intelligenceDashboard:
        return IntelligenceDashboardScreen(onBack: () => _go(Route.reports));
      case Route.autoIntelReport:
        return PlaceholderScreen(
          title: 'Auto-Generated Intel Report',
          onBack: _back,
        );
      case Route.timelineVisualization:
        return TimelineVisualizationScreen(onBack: () => _go(Route.reports));
      case Route.networkStatistics:
        return PlaceholderScreen(title: 'Network Statistics', onBack: _back);
      case Route.comparativeAnalysis:
        return ComparativeAnalysisScreen(onBack: () => _go(Route.reports));

      // Security
      case Route.tamperDetection:
        return TamperDetectionScreen(onBack: () => _go(Route.security));
      case Route.steganography:
        return SteganographyScreen(onBack: () => _go(Route.security));
      case Route.qrShare:
        return QrShareScreen(
          onBack: () => _go(Route.security),
          onScanQr: () => _go(Route.qrScan),
        );
      case Route.selfDestruct:
        return SelfDestructScreen(onBack: () => _go(Route.security));
      case Route.deadMansSwitch:
        return PlaceholderScreen(title: 'Dead Man\'s Switch', onBack: _back);

      // Map, case board, local data
      case Route.map:
        return MapScreen(onBack: _back, uid: _screen.uid);
      case Route.caseBoard:
        return CaseBoardScreen(caseName: 'Operation Delta', onBack: _back);
      case Route.familyRelationship:
        return FamilyRelationshipScreen(onBack: _back);
      case Route.dataGovernance:
        return DataGovernanceScreen(onBack: _back);
      case Route.crypto:
        return CryptoScreen(onBack: () => _go(Route.financial));
      case Route.settings:
        return SettingsScreen(
          onBack: _back,
          onOpenApiKeys: () => _go(Route.apiKeys),
          onOpenOnlineHub: () => _go(Route.onlineHub),
          onOpenSchemaHub: () => _go(Route.schemaExtensions),
          onOpenDrafts: () => _go(Route.drafts),
        );
      case Route.apiKeys:
        return ApiKeysScreen(onBack: () => _go(Route.settings));
      case Route.schemaExtensions:
        return SchemaExtensionsHubScreen(
          onBack: _back,
          onOpenDomain: (domain) {
            switch (domain.id) {
              case 'privacy':
                _go(Route.privacyCompliance);
              case 'evidence':
                _go(Route.evidenceChain);
              case 'rbac':
                _go(Route.rbacControl);
              case 'quality':
                _go(Route.dataQuality);
              case 'imports':
                _go(Route.importPipeline);
              case 'backup':
                _go(Route.backupRecovery);
              case 'domain_audit':
                _go(Route.domainAudit);
              case 'body':
                _go(Route.bodyProfile);
              default:
                _go(Route.coreHardening);
            }
          },
        );
      case Route.privacyCompliance:
        return SchemaDomainScreen(
          domain: extensionDomainById('privacy')!,
          onBack: () => _go(Route.schemaExtensions),
        );
      case Route.evidenceChain:
        return SchemaDomainScreen(
          domain: extensionDomainById('evidence')!,
          onBack: () => _go(Route.schemaExtensions),
        );
      case Route.rbacControl:
        return SchemaDomainScreen(
          domain: extensionDomainById('rbac')!,
          onBack: () => _go(Route.schemaExtensions),
        );
      case Route.dataQuality:
        return SchemaDomainScreen(
          domain: extensionDomainById('quality')!,
          onBack: () => _go(Route.schemaExtensions),
        );
      case Route.importPipeline:
        return SchemaDomainScreen(
          domain: extensionDomainById('imports')!,
          onBack: () => _go(Route.schemaExtensions),
        );
      case Route.backupRecovery:
        return SchemaDomainScreen(
          domain: extensionDomainById('backup')!,
          onBack: () => _go(Route.schemaExtensions),
        );
      case Route.coreHardening:
        return SchemaDomainScreen(
          domain: extensionDomainById('hardening')!,
          onBack: () => _go(Route.schemaExtensions),
        );
      case Route.domainAudit:
        return SchemaDomainScreen(
          domain: extensionDomainById('domain_audit')!,
          onBack: () => _go(Route.schemaExtensions),
        );
      case Route.bodyProfile:
        return SchemaDomainScreen(
          domain: extensionDomainById('body')!,
          onBack: () => _go(Route.schemaExtensions),
        );
      case Route.onlineHub:
        return OnlineOsintHubScreen(
          onBack: _back,
          onOpenSettings: () => _go(Route.settings),
          onOpenApiKeys: () => _go(Route.apiKeys),
          onOpenUsernameOsint: () => _go(Route.usernameCorrelation),
          onOpenEmailBreach: () => _go(Route.emailBreach),
          onOpenDeviceIp: () => _go(Route.deviceFingerprint),
          onOpenCrypto: () => _go(Route.crypto),
          onOpenMap: () => _go(Route.map),
        );
    }
  }

  HubScreen _hub(String title, String subtitle, List<HubItem> items) {
    return HubScreen(
      title: title,
      subtitle: subtitle,
      items: items,
      onBack: _back,
    );
  }

  Widget _aiHub() => _hub('AI / ML MODULES', 'Predictive analytics · staging', [
    HubItem(
      title: 'Predictive Link',
      description: 'Link probability scoring',
      icon: Icons.hub,
      onTap: () => _go(Route.predictiveLink),
    ),
    HubItem(
      title: 'Anomaly Detection',
      description: 'Pattern anomaly review',
      icon: Icons.warning_amber,
      onTap: () => _go(Route.anomalyDetection),
    ),
    HubItem(
      title: 'Face Recognition',
      description: 'Image capture and match',
      icon: Icons.face,
      onTap: () => _go(Route.faceRecognition),
    ),
    HubItem(
      title: 'Named Entity Recognition',
      description: 'Extract entities from text',
      icon: Icons.text_fields,
      onTap: () => _go(Route.ner),
    ),
    HubItem(
      title: 'Duplicate Probability Score',
      description: 'Record de-duplication',
      icon: Icons.copy,
      onTap: () => _go(Route.duplicateScore),
    ),
    HubItem(
      title: 'Auto-Categorize Records',
      description: 'Record classification',
      icon: Icons.category,
      onTap: () => _go(Route.autoCategorize),
    ),
  ]);

  Widget _commsHub() => _hub('COMMUNICATIONS', 'CDR · SIM · IMEI', [
    HubItem(
      title: 'CDR Analysis',
      description: 'Call detail record review',
      icon: Icons.call,
      onTap: () => _go(Route.cdrAnalysis),
    ),
    HubItem(
      title: 'SIM Swap',
      description: 'SIM change detection',
      icon: Icons.sim_card,
      onTap: () => _go(Route.simSwap),
    ),
    HubItem(
      title: 'Tower Mapping',
      description: 'Cell site mapping',
      icon: Icons.cell_wifi,
      onTap: () => _go(Route.towerMapping),
    ),
    HubItem(
      title: 'IMEI Tracking',
      description: 'Device identifier lookup',
      icon: Icons.smartphone,
      onTap: () => _go(Route.imeiTracking),
    ),
    HubItem(
      title: 'Telecom Circle Migration',
      description: 'Circle reassignment',
      icon: Icons.swap_horiz,
      onTap: () => _go(Route.telecomMigration),
    ),
  ]);

  Widget _financialHub() =>
      _hub('FINANCIAL INTELLIGENCE', 'UPI · mule · benami', [
        HubItem(
          title: 'UPI Flow',
          description: 'Payment flow analysis',
          icon: Icons.payments,
          onTap: () => _go(Route.upiFlow),
        ),
        HubItem(
          title: 'Money Mule',
          description: 'Mule network detection',
          icon: Icons.account_balance,
          onTap: () => _go(Route.moneyMule),
        ),
        HubItem(
          title: 'Benami Network',
          description: 'Benami asset networks',
          icon: Icons.domain,
          onTap: () => _go(Route.benamiNetwork),
        ),
        HubItem(
          title: 'Multi-Bank Link',
          description: 'Cross-bank account links',
          icon: Icons.account_balance_wallet,
          onTap: () => _go(Route.multiBankLink),
        ),
        HubItem(
          title: 'GST/PAN Cross-Reference',
          description: 'Tax identifier cross-check',
          icon: Icons.receipt_long,
          onTap: () => _go(Route.gstPanCrossRef),
        ),
        HubItem(
          title: 'Crypto Wallets',
          description: 'On-chain wallet & transaction review',
          icon: Icons.currency_bitcoin,
          onTap: () => _go(Route.crypto),
        ),
      ]);

  Widget _digitalHub() => _hub('DIGITAL FOOTPRINT', 'Social · devices · web', [
    HubItem(
      title: 'Username Correlation',
      description: 'Handle correlation',
      icon: Icons.alternate_email,
      onTap: () => _go(Route.usernameCorrelation),
    ),
    HubItem(
      title: 'Email Breach',
      description: 'Breach exposure lookup',
      icon: Icons.email,
      onTap: () => _go(Route.emailBreach),
    ),
    HubItem(
      title: 'Device Fingerprint',
      description: 'Device identity',
      icon: Icons.fingerprint,
      onTap: () => _go(Route.deviceFingerprint),
    ),
    HubItem(
      title: 'Dark Web Scanner',
      description: 'Mention monitoring',
      icon: Icons.public,
      onTap: () => _go(Route.darkWebScanner),
    ),
    HubItem(
      title: 'Social Media Timeline',
      description: 'Activity timeline',
      icon: Icons.timeline,
      onTap: () => _go(Route.socialMediaTimeline),
    ),
  ]);

  Widget _teamHub() => _hub('TEAM COLLABORATION', 'Sync · access · audit', [
    HubItem(
      title: 'P2P Sync',
      description: 'Multi-user synchronisation',
      icon: Icons.sync,
      onTap: () => _go(Route.p2pSync),
    ),
    HubItem(
      title: 'Role-Based Access',
      description: 'Schema reference only (not enforced)',
      icon: Icons.admin_panel_settings,
      onTap: () => _go(Route.roleBasedAccess),
    ),
    HubItem(
      title: 'Shared Case Boards',
      description: 'Collaborative boards',
      icon: Icons.dashboard,
      onTap: () => _go(Route.sharedCaseBoard),
    ),
    HubItem(
      title: 'Activity Log',
      description: 'Agent activity audit',
      icon: Icons.history,
      onTap: () => _go(Route.activityLog),
    ),
    HubItem(
      title: 'Task Assignment',
      description: 'Case task routing',
      icon: Icons.assignment_ind,
      onTap: () => _go(Route.taskAssignment),
    ),
  ]);

  Widget _fieldOpsHub() =>
      _hub('FIELD OPERATIONS', 'Geofence · proximity · field', [
        HubItem(
          title: 'Geofence Alert',
          description: 'Zone entry/exit alerts',
          icon: Icons.location_on,
          onTap: () => _go(Route.geofence),
        ),
        HubItem(
          title: 'Proximity Alert',
          description: 'Suspect proximity watch',
          icon: Icons.near_me,
          onTap: () => _go(Route.proximity),
        ),
        HubItem(
          title: 'Field Report',
          description: 'Report template',
          icon: Icons.description,
          onTap: () => _go(Route.fieldReport),
        ),
        HubItem(
          title: 'Voice to Text',
          description: 'Field transcription',
          icon: Icons.mic,
          onTap: () => _go(Route.voiceToText),
        ),
        HubItem(
          title: 'Live GPS Pin Drop',
          description: 'Location capture',
          icon: Icons.gps_fixed,
          onTap: () => _go(Route.liveGps),
        ),
      ]);

  Widget _reportsHub() =>
      _hub('REPORTS & ANALYTICS', 'Dashboards · timelines', [
        HubItem(
          title: 'Intelligence Dashboard',
          description: 'Operational overview',
          icon: Icons.insert_chart,
          onTap: () => _go(Route.intelligenceDashboard),
        ),
        HubItem(
          title: 'Auto-Generated Intel Report',
          description: 'Report builder',
          icon: Icons.description,
          onTap: () => _go(Route.autoIntelReport),
        ),
        HubItem(
          title: 'Timeline Visualization',
          description: 'Event timeline',
          icon: Icons.timeline,
          onTap: () => _go(Route.timelineVisualization),
        ),
        HubItem(
          title: 'Network Statistics',
          description: 'Graph metrics',
          icon: Icons.analytics,
          onTap: () => _go(Route.networkStatistics),
        ),
        HubItem(
          title: 'Comparative Analysis',
          description: 'Case comparison',
          icon: Icons.compare_arrows,
          onTap: () => _go(Route.comparativeAnalysis),
        ),
      ]);

  Widget _securityHub() =>
      _hub('SECURITY & VAULT', 'Tamper · QR · self-destruct · compliance', [
        HubItem(
          title: 'Tamper Detection',
          description: 'No integrity provider connected',
          icon: Icons.security,
          onTap: () => _go(Route.tamperDetection),
        ),
        HubItem(
          title: 'Steganography',
          description: 'Not implemented in this build',
          icon: Icons.visibility_off,
          onTap: () => _go(Route.steganography),
        ),
        HubItem(
          title: 'QR Share',
          description: 'Checksum-verified QR exchange',
          icon: Icons.qr_code,
          onTap: () => _go(Route.qrShare),
        ),
        HubItem(
          title: 'Self Destruct',
          description: 'Not implemented in this build',
          icon: Icons.delete_forever,
          onTap: () => _go(Route.selfDestruct),
        ),
        HubItem(
          title: 'Dead Man\'s Switch',
          description: 'Access fallback',
          icon: Icons.alarm,
          onTap: () => _go(Route.deadMansSwitch),
        ),
        HubItem(
          title: 'Privacy & Compliance',
          description: 'Retention, DPDP & deletion requests',
          icon: Icons.privacy_tip,
          onTap: () => _go(Route.privacyCompliance),
        ),
        HubItem(
          title: 'Evidence Chain',
          description: 'Custody, hashes & transfers',
          icon: Icons.verified_user,
          onTap: () => _go(Route.evidenceChain),
        ),
        HubItem(
          title: 'Backup & Recovery',
          description: 'Snapshots, restores & DB health',
          icon: Icons.backup,
          onTap: () => _go(Route.backupRecovery),
        ),
      ]);
}
