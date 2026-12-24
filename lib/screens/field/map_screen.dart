/// Tactical map screen.
///
/// Real data paths: the selected profile's stored coordinates (via
/// [FbiRepository.record], with optional opt-in pincode/geocode centroid) and
/// explicit address/pincode geocoding. Heatmap aggregation, geofencing and
/// proximity/live-GPS/pin-drop controls are not implemented in this build and
/// are shown as unavailable instead of fabricated pins or alerts.
library;

import 'package:flutter/material.dart';

import 'package:fbi_intel/data/offline/fbi_repository.dart';
import 'package:fbi_intel/data/online/geocoding_service.dart';
import 'package:fbi_intel/data/online/online_client.dart';
import 'package:fbi_intel/data/online/pincode_service.dart';
import 'package:fbi_intel/models/online_intel.dart';
import 'package:fbi_intel/models/pincode.dart';
import 'package:fbi_intel/models/record.dart';
import 'package:fbi_intel/theme/fbi_theme.dart';
import 'package:fbi_intel/core/result.dart';

class _MapPin {
  const _MapPin({
    required this.lat,
    required this.lng,
    required this.label,
    required this.color,
    required this.recordId,
    this.isFlagged = false,
  });

  final double lat;
  final double lng;
  final String label;
  final Color color;
  final int recordId;
  final bool isFlagged;
}

class MapScreen extends StatefulWidget {
  const MapScreen({
    super.key,
    this.uid = -1,
    this.onBack,
    this.onPinClick,
    this.onGeofenceCreated,
    this.onProximityCheck,
  });

  /// uid of the profile that opened this screen. When > 0 the real stored
  /// coordinates are resolved through FbiRepository — nothing is invented.
  final int uid;
  final VoidCallback? onBack;
  final ValueChanged<int>? onPinClick;
  final VoidCallback? onGeofenceCreated;
  final VoidCallback? onProximityCheck;

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  String _selectedView = 'Pins'; // Pins | Heatmap | Geofence
  bool _onlineEnabled = false;

  _MapPin? _subjectPin;
  bool _loadingSubject = false;
  String? _subjectError;
  String? _subjectSourceNote;

  final TextEditingController _geoQueryController = TextEditingController();
  _MapPin? _geoPin;
  String? _geoNote;
  String? _geoError;
  bool _geocoding = false;

  @override
  void initState() {
    super.initState();
    _loadMode();
    _loadSubject();
  }

  @override
  void dispose() {
    _geoQueryController.dispose();
    super.dispose();
  }

  Future<void> _loadMode() async {
    final enabled = await OnlineModeService.instance.isEnabled();
    if (!mounted) return;
    setState(() => _onlineEnabled = enabled);
  }

  @override
  void didUpdateWidget(covariant MapScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.uid != widget.uid) _loadSubject();
  }

  /// Resolves the selected profile's real coordinates from the engine.
  /// If the record has no stored lat/long we say so — no guessed position.
  Future<void> _loadSubject() async {
    if (widget.uid <= 0) {
      setState(() => _subjectError = 'No profile selected — open a record from Search first');
      return;
    }
    if (!FbiRepository.ready()) {
      setState(() => _subjectError = 'DATA UNAVAILABLE — engine not initialised');
      return;
    }
    setState(() {
      _loadingSubject = true;
      _subjectError = null;
      _subjectPin = null;
    });
    final result = await FbiRepository.record(widget.uid);
    if (!mounted) return;

    double? lat;
    double? lng;
    String? sourceNote;
    String? error;

    if (result is RepoSuccess<RecordDetail>) {
      final detail = result.value;
      lat = double.tryParse(detail['latitude']);
      lng = double.tryParse(detail['longitude']);

      // Optional online enrichment: pincode centroid first, then OSM/Google geocoding.
      if ((lat == null || lng == null) && await PincodeService.instance.isEnabled()) {
        final pincode = detail['pincode'].trim();
        if (pincode.isNotEmpty) {
          final lookup = await PincodeService.instance.lookup(pincode);
          if (lookup is RepoSuccess<PincodeLookup>) {
            final office = lookup.value.primary;
            lat = office?.latitude ?? lat;
            lng = office?.longitude ?? lng;
            if (lat != null && lng != null) {
              sourceNote = 'Approximate pincode centroid from ${lookup.value.source}';
            }
          }
        }
        if (lat == null || lng == null) {
          final geoParts = [
            detail['village_city'].trim(),
            detail['district'].trim(),
            detail['state'].trim(),
            pincode,
          ].where((part) => part.isNotEmpty).join(', ');
          if (geoParts.isNotEmpty) {
            final geo = await GeocodingService.instance.geocode(geoParts);
            if (geo is RepoSuccess<GeoPointResult>) {
              lat = geo.value.latitude;
              lng = geo.value.longitude;
              sourceNote = 'Approximate geocoded centroid from ${geo.value.source}';
            }
          }
        }
        if (!mounted) return;
      }

      if (lat == null || lng == null) {
        error = 'No GPS coordinates stored for this record. '
            'Enable online pincode lookup in Settings or add coordinates first.';
      } else {
        final name = detail['full_name'];
        _subjectPin = _MapPin(
          lat: lat,
          lng: lng,
          label: name.trim().isEmpty ? 'uid ${widget.uid}' : name,
          color: FbiColors.accentCyan,
          recordId: widget.uid,
        );
      }
    } else if (result is RepoFailure<RecordDetail>) {
      error = result.message;
    } else {
      error = 'DATA UNAVAILABLE — engine not initialised';
    }

    setState(() {
      _loadingSubject = false;
      _subjectError = error;
      _subjectSourceNote = sourceNote;
    });
  }

  Future<void> _lookupGeo() async {
    final query = _geoQueryController.text.trim();
    if (query.isEmpty) {
      setState(() => _geoError = 'Enter an address, city or pincode first.');
      return;
    }
    setState(() {
      _geocoding = true;
      _geoError = null;
      _geoNote = null;
    });
    final res = await GeocodingService.instance.geocode(query);
    if (!mounted) return;
    setState(() {
      _geocoding = false;
      if (res is RepoSuccess<GeoPointResult>) {
        final g = res.value;
        _geoPin = _MapPin(
          lat: g.latitude,
          lng: g.longitude,
          label: g.displayName,
          color: FbiColors.accentCyan,
          recordId: 0,
        );
        _geoNote = 'Resolved via ${g.source}';
      } else if (res is RepoFailure<GeoPointResult>) {
        _geoError = res.message;
      }
    });
  }

  Widget _tab(String text, IconData icon, String value) {
    return Expanded(
      child: TacticalChip(
        text: text,
        icon: icon,
        isSelected: _selectedView == value,
        onClick: () => setState(() => _selectedView = value),
      ),
    );
  }

  Widget _pinCard(_MapPin pin) {
    return TacticalCard(
      backgroundColor: FbiColors.surfaceElevated,
      borderColor: pin.isFlagged ? FbiColors.alertCrimson : FbiColors.surfaceHighlight,
      padding: const EdgeInsets.all(14),
      onClick: () => widget.onPinClick?.call(pin.recordId),
      child: Row(
        children: [
          Expanded(
            child: Row(
              children: [
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(color: pin.color, shape: BoxShape.circle),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(pin.label, style: FbiText.titleMedium),
                      Text(
                        '${pin.lat.toStringAsFixed(4)}° N, '
                        '${pin.lng.toStringAsFixed(4)}° E',
                        style: FbiText.bodySmall.copyWith(
                          fontFamily: 'monospace',
                          color: FbiColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (pin.isFlagged)
            const TacticalBadge(text: 'ALERT', color: FbiColors.alertCrimson),
        ],
      ),
    );
  }

  Widget _pinsView() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          widget.uid > 0
              ? 'SELECTED PROFILE — uid ${widget.uid}'
              : 'NO PROFILE SELECTED',
          style: FbiText.labelSmall.copyWith(color: FbiColors.accentCyan),
        ),
        const SizedBox(height: 8),
        if (widget.uid > 0) ...[
          if (_loadingSubject)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: TacticalLoadingIndicator(label: 'RESOLVING COORDINATES...'),
            )
          else if (_subjectError != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                _subjectError!,
                style: FbiText.bodyMedium.copyWith(color: FbiColors.accentAmber),
              ),
            )
          else if (_subjectPin != null) ...[
            _pinCard(_subjectPin!),
            if (_subjectSourceNote != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  _subjectSourceNote!,
                  style: FbiText.bodySmall.copyWith(color: FbiColors.accentAmber),
                ),
              ),
            const SizedBox(height: 14),
          ],
        ] else
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Text(
              'Open a profile from Search to map its stored coordinates, or '
              'use the explicit geocode lookup below while online mode is on.',
              style: FbiText.bodyMedium.copyWith(color: FbiColors.textSecondary),
            ),
          ),
        Text(
          'ONLINE GEOCODE LOOKUP (OSM NOMINATIM / GOOGLE)',
          style: FbiText.labelSmall.copyWith(color: FbiColors.accentCyan),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _geoQueryController,
                style: FbiText.bodyLarge,
                decoration: const InputDecoration(
                  hintText: 'Address, landmark or pincode (e.g. Connaught Place, Delhi)',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                onSubmitted: (_) => _lookupGeo(),
              ),
            ),
            const SizedBox(width: 8),
            TacticalButton(
              text: _geocoding ? '...' : 'GEOCODE',
              onClick: _lookupGeo,
            ),
          ],
        ),
        if (_geoError != null) ...[
          const SizedBox(height: 6),
          Text(_geoError!, style: FbiText.bodySmall.copyWith(color: FbiColors.accentAmber)),
        ],
        if (_geoPin != null) ...[
          const SizedBox(height: 8),
          _pinCard(_geoPin!),
          if (_geoNote != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                _geoNote!,
                style: FbiText.bodySmall.copyWith(color: FbiColors.successGreen),
              ),
            ),
        ],
        const SizedBox(height: 14),
        Text(
          'AGGREGATE TARGET PIN INDEX — UNAVAILABLE',
          style: FbiText.labelSmall.copyWith(color: FbiColors.textSecondary),
        ),
        const SizedBox(height: 8),
        Text(
          'No multi-record pin index is connected in this build. Only the '
          'selected profile pin and explicit geocode results are shown above.',
          style: FbiText.bodySmall.copyWith(color: FbiColors.textMuted),
        ),
      ],
    );
  }

  Widget _heatmapView() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const Icon(Icons.layers, size: 48, color: FbiColors.textSecondary),
            const SizedBox(height: 12),
            Text(
              'HEATMAP UNAVAILABLE',
              style: FbiText.titleLarge.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            Text(
              'No aggregate location index or cluster-density source is '
              'connected in this build.',
              textAlign: TextAlign.center,
              style: FbiText.bodyMedium.copyWith(color: FbiColors.textSecondary),
            ),
          ],
        ),
      ),
    );
  }

  Widget _geofenceView() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const TacticalCollisionAlert(
          title: 'GEOFENCING NOT IMPLEMENTED',
          message:
              'The native fbi_setup_geofence export reports unavailable. No '
              'geofences are created, persisted or monitored, and no '
              'background proximity radar is active in this build.',
          badgeText: 'UNAVAILABLE',
          isCrimson: false,
        ),
        const SizedBox(height: 12),
        Text(
          'No perimeter zone list is stored. Future geofence support would '
          'have to come from a real native location service.',
          style: FbiText.bodySmall.copyWith(color: FbiColors.textMuted),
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
              title: 'TACTICAL MAP',
              subtitle: _onlineEnabled
                  ? 'Offline shards · online geocode lookup enabled'
                  : 'Offline mode · online lookup disabled',
              onBack: widget.onBack,
              actions: [
                TacticalBadge(
                  text: _onlineEnabled ? 'ONLINE ON' : 'OFFLINE',
                  color: _onlineEnabled
                      ? FbiColors.accentCyan
                      : FbiColors.textSecondary,
                ),
              ],
            ),
            const SizedBox(height: 4),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  _tab('Intel Pins', Icons.place, 'Pins'),
                  const SizedBox(width: 8),
                  _tab('Density Heatmap', Icons.layers, 'Heatmap'),
                  const SizedBox(width: 8),
                  _tab('Geofencing', Icons.security, 'Geofence'),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: TacticalCard(
                  padding: EdgeInsets.zero,
                  child: _selectedView == 'Pins'
                      ? _pinsView()
                      : _selectedView == 'Heatmap'
                          ? _heatmapView()
                          : _geofenceView(),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Text(
                'Live GPS tracking, proximity alerts and manual pin drop are '
                'not implemented in this build.',
                textAlign: TextAlign.center,
                style: FbiText.bodySmall.copyWith(color: FbiColors.textMuted),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
