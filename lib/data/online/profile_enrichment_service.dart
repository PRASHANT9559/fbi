/// Orchestrates opt-in online enrichment for a real shard `RecordDetail`.
///
/// Inspects only the non-empty identifiers already present in the offline
/// shard record (`pincode`, `ifsc_code`, `last_known_ip`, `primary_email`,
/// `twitter_x_handle`/`instagram_id`/`telegram_username`) and attaches
/// clearly source-labelled results without altering the shard automatically.
library;

import 'package:fbi_intel/data/online/breach_service.dart';
import 'package:fbi_intel/data/online/geocoding_service.dart';
import 'package:fbi_intel/data/online/ifsc_service.dart';
import 'package:fbi_intel/data/online/network_intel_service.dart';
import 'package:fbi_intel/data/online/online_client.dart';
import 'package:fbi_intel/data/online/pincode_service.dart';
import 'package:fbi_intel/data/online/username_osint_service.dart';
import 'package:fbi_intel/models/online_intel.dart';
import 'package:fbi_intel/models/pincode.dart';
import 'package:fbi_intel/models/record.dart';
import 'package:fbi_intel/core/result.dart';

class ProfileEnrichmentService {
  ProfileEnrichmentService({
    OnlineModeService? mode,
    PincodeService? pincode,
    GeocodingService? geocoding,
    IfscService? ifsc,
    NetworkIntelService? networkIntel,
    BreachService? breach,
    UsernameOsintService? usernameOsint,
  })  : _mode = mode ?? OnlineModeService.instance,
        _pincode = pincode ?? PincodeService.instance,
        _geocoding = geocoding ?? GeocodingService.instance,
        _ifsc = ifsc ?? IfscService.instance,
        _networkIntel = networkIntel ?? NetworkIntelService.instance,
        _breach = breach ?? BreachService.instance,
        _usernameOsint = usernameOsint ?? UsernameOsintService.instance;

  static final ProfileEnrichmentService instance = ProfileEnrichmentService();

  final OnlineModeService _mode;
  final PincodeService _pincode;
  final GeocodingService _geocoding;
  final IfscService _ifsc;
  final NetworkIntelService _networkIntel;
  final BreachService _breach;
  final UsernameOsintService _usernameOsint;

  Future<RepoResult<ProfileEnrichmentReport>> enrichRecord(
    int uid,
    RecordDetail detail, {
    bool forceRefresh = false,
  }) async {
    if (!await _mode.isEnabled()) {
      return const RepoFailure(
        'Online mode is OFF — enable it in Settings to run hybrid enrichment.',
      );
    }

    final pincodeVal = detail['pincode'].trim();
    final cityVal = detail['village_city'].trim();
    final stateVal = detail['state'].trim();
    final ifscVal = detail['ifsc_code'].trim();
    final ipVal = detail['last_known_ip'].trim();
    final emailVal = detail['primary_email'].trim().isNotEmpty
        ? detail['primary_email'].trim()
        : detail['alt_email'].trim();

    final handleCandidates = [
      detail['twitter_x_handle'].trim(),
      detail['instagram_id'].trim(),
      detail['telegram_username'].trim(),
    ];
    final firstHandle = handleCandidates.firstWhere(
      (h) => h.isNotEmpty,
      orElse: () => '',
    );

    final errors = <String>[];
    PincodeLookup? pincodeRes;
    GeoPointResult? geoRes;
    IfscInfo? ifscRes;
    IpIntelResult? ipRes;
    EmailBreachReport? emailRes;
    UsernameOsintReport? usernameRes;

    final tasks = <Future<void>>[];

    if (pincodeVal.isNotEmpty) {
      tasks.add(() async {
        final r = await _pincode.lookup(pincodeVal, forceRefresh: forceRefresh);
        if (r is RepoSuccess<PincodeLookup>) {
          pincodeRes = r.value;
        } else if (r is RepoFailure<PincodeLookup>) {
          errors.add('Pincode: ${r.message}');
        }
      }());
    }

    final geoParts = [cityVal, stateVal, pincodeVal]
        .where((s) => s.isNotEmpty)
        .join(', ');
    if (geoParts.isNotEmpty) {
      tasks.add(() async {
        final r = await _geocoding.geocode(geoParts, forceRefresh: forceRefresh);
        if (r is RepoSuccess<GeoPointResult>) {
          geoRes = r.value;
        } else if (r is RepoFailure<GeoPointResult>) {
          errors.add('Geocoding: ${r.message}');
        }
      }());
    }

    if (ifscVal.isNotEmpty) {
      tasks.add(() async {
        final r = await _ifsc.lookup(ifscVal, forceRefresh: forceRefresh);
        if (r is RepoSuccess<IfscInfo>) {
          ifscRes = r.value;
        } else if (r is RepoFailure<IfscInfo>) {
          errors.add('IFSC: ${r.message}');
        }
      }());
    }

    if (ipVal.isNotEmpty) {
      tasks.add(() async {
        final r = await _networkIntel.lookupIp(ipVal, forceRefresh: forceRefresh);
        if (r is RepoSuccess<IpIntelResult>) {
          ipRes = r.value;
        } else if (r is RepoFailure<IpIntelResult>) {
          errors.add('IP Intel: ${r.message}');
        }
      }());
    }

    if (emailVal.isNotEmpty) {
      tasks.add(() async {
        final r = await _breach.lookupEmail(emailVal, forceRefresh: forceRefresh);
        if (r is RepoSuccess<EmailBreachReport>) {
          emailRes = r.value;
        } else if (r is RepoFailure<EmailBreachReport>) {
          errors.add('Email Intel: ${r.message}');
        }
      }());
    }

    if (firstHandle.isNotEmpty) {
      tasks.add(() async {
        final r = await _usernameOsint.correlate(
          firstHandle,
          forceRefresh: forceRefresh,
        );
        if (r is RepoSuccess<UsernameOsintReport>) {
          usernameRes = r.value;
        } else if (r is RepoFailure<UsernameOsintReport>) {
          errors.add('Username OSINT: ${r.message}');
        }
      }());
    }

    if (tasks.isEmpty) {
      return const RepoFailure(
        'This record has no pincode, IFSC, IP, email or social handle to enrich online.',
      );
    }

    await Future.wait<void>(tasks);

    return RepoSuccess(
      ProfileEnrichmentReport(
        uid: uid,
        pincode: pincodeRes,
        geo: geoRes,
        ifsc: ifscRes,
        ipIntel: ipRes,
        emailReport: emailRes,
        usernameReport: usernameRes,
        errors: errors,
        checkedAt: DateTime.now(),
      ),
    );
  }
}
