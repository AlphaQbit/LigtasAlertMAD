import 'dart:async';
import 'dart:developer';

import 'package:flutter/material.dart';
import 'constants.dart';
import 'alert_status_page.dart';
import 'services/alert_api.dart';
import 'services/auth_service.dart';
import 'services/campus_geofence.dart';
import 'models/confirmed_location.dart';
import 'pages/location_picker_page.dart';
import 'design/tokens.dart';
import 'design/typography.dart';
import 'design/spacing.dart';
import 'design/radius.dart';
import 'design/widgets/primary_button.dart';
import 'design/widgets/secondary_button.dart';
import 'design/widgets/status_card.dart';
import 'design/widgets/form_field.dart';
import 'design/widgets/branded_background.dart';
import 'design/widgets/campus_header.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key, this.onSignOut, this.api, this.auth,
    this.locationLookup, this.locationMapBuilder});

  final VoidCallback? onSignOut;

  /// Injected by tests; defaults to the real backend client.
  final AlertApi? api;

  /// Supplies the bearer token the status page needs to read alert updates.
  /// Sending an alert is unauthenticated, but reading its status is not.
  final AuthService? auth;
  final CampusLocationLookup? locationLookup;
  final LocationMapBuilder? locationMapBuilder;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with TickerProviderStateMixin {
  final _room = TextEditingController();
  String? _selectedType;
  String _facility = facilities.first.id;
  bool _sending = false;
  bool _checkingCampusLocation = false;
  CampusGeofenceResult? _campusResult;
  late final _locationLookup = widget.locationLookup ?? CampusLocationLookup();
  ConfirmedLocation? _confirmedLocation;

  /// Shown when a send fails in a way the app cannot classify. The request may
  /// have reached the rescue service, so the wording never claims failure.
  static const _unconfirmedSendMessage =
      'The alert could not be confirmed as sent. Check with the rescue '
      'service before sending again.';

  // Built on first use and kept, because AlertApi owns an HttpClient that has
  // to be closed in dispose. Reading it in dispose must not create one.
  AlertApi? _ownedApi;

  // Debounce timer for room field to avoid rebuilding on every keystroke.
  Timer? _roomDebounceTimer;

  AlertApi get _api =>
      widget.api ?? (_ownedApi ??= AlertApi(token: widget.auth?.token));

  /// Fills while the rescuee holds SEND ALERT. Completing it submits once;
  /// releasing early or cancelling resets it and fires nothing. Kept here so
  /// it is disposed with the rest of this state.
  late final AnimationController _hold = AnimationController(
    vsync: this,
    duration: kHoldDuration,
  )..addStatusListener((status) {
      // Completed fires exactly once per hold; reset immediately so a second
      // hold starts from empty. Never fires on cancel/early-release.
      if (status == AnimationStatus.completed) {
        _hold.reset();
        _submitAlert();
      }
    });

  /// Single entry point for both the hold and the accessible confirm
  /// control. The `_sending` guard is the only thing standing between the
  /// rescuee and a duplicate, so both paths funnel through it rather than
  /// each carrying its own copy.
  void _submitAlert() {
    if (_sending) return;
    _sendAlert();
  }

  @override
  void dispose() {
    _roomDebounceTimer?.cancel();
    _hold.dispose();
    _room.dispose();
    _ownedApi?.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: BrandedBackground(
          child: SafeArea(
        // The action lives outside the scroll view, above the shell's bottom
        // navigation, so it is always reachable and never covers the form.
        // A body Column (not bottomNavigationBar) keeps it above the keyboard
        // too, because the Scaffold body is inset for viewInsets.
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(
                  LigtasSpacing.m,
                  LigtasSpacing.m,
                  LigtasSpacing.m,
                  LigtasSpacing.l,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildBrandHeader(),
                    const SizedBox(height: LigtasSpacing.m),
                    _buildLocationPanel(),
                    const SizedBox(height: LigtasSpacing.m),
                    _buildEmergencySection(),
                  ],
                ),
              ),
            ),
            _buildSendBar(),
          ],
        ),
      )),
    );
  }

  Widget _buildSendBar() {
    final theme = Theme.of(context);
    return DecoratedBox(
      key: const Key('send-alert-bar'),
      decoration: BoxDecoration(
        color: theme.scaffoldBackgroundColor,
        border: Border(
          top: BorderSide(color: theme.colorScheme.outlineVariant),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          LigtasSpacing.m,
          LigtasSpacing.s,
          LigtasSpacing.m,
          LigtasSpacing.s,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [_buildSendButton()],
        ),
      ),
    );
  }

  Widget _buildBrandHeader() => const CampusHeader(
        subtitle: 'Report an emergency',
        accentWordmark: true,
        minHeight: 80,
      );

  Widget _buildLocationPanel() {
    final facility = facilities.firstWhere(
      (item) => item.id == _facility,
      orElse: () => facilities.first,
    );

    final known = _room.text.trim().isNotEmpty;
    final scheme = Theme.of(context).colorScheme;

    return LigtasStatusCard(
      accent:
          known ? LigtasColors.statusResolved : LigtasColors.statusAcknowledged,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // The chip shares the eyebrow row so it costs no extra height; Wrap
          // drops it below the label when 2x text or a narrow card needs room.
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: LigtasSpacing.s,
            runSpacing: LigtasSpacing.xs,
            children: [
              Text(
                'YOUR LOCATION',
                style: LigtasTypography.microLabel
                    .copyWith(color: scheme.onSurfaceVariant),
              ),
              _buildLocationChip(known),
            ],
          ),
          const SizedBox(height: LigtasSpacing.s),
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: LigtasColors.primary.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(LigtasRadius.m),
                ),
                child: Icon(
                  Icons.location_on_rounded,
                  color: LigtasColors.primary,
                  size: 27,
                ),
              ),
              const SizedBox(width: LigtasSpacing.m),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      facility.label,
                      style: LigtasTypography.displaySmall.copyWith(
                        fontWeight: FontWeight.w800,
                        color: scheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _room.text.isEmpty
                          ? 'Exact room not provided'
                          : _room.text,
                      style: LigtasTypography.bodySecondary
                          .copyWith(color: scheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: LigtasSpacing.m),
          _buildFacilityDropdown(),
          const SizedBox(height: LigtasSpacing.m),
          _buildRoomField(),
          const SizedBox(height: LigtasSpacing.m),
          _buildLocationActions(),
          if (_confirmedLocation != null) ...[
            const SizedBox(height: LigtasSpacing.s),
            Semantics(
              button: true,
              enabled: !_sending,
              child: LigtasSecondaryButton(
                label: 'Clear selected location',
                onPressed: _sending ? null : _clearIncidentLocation,
                expand: true,
              ),
            ),
          ],
          const SizedBox(height: LigtasSpacing.s),
          _buildLocationCaption(),
        ],
      ),
    );
  }

  Widget _buildLocationChip(bool known) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final foreground = known
        ? (dark ? LigtasColors.darkOkText : LigtasColors.okText)
        : (dark
            ? LigtasColors.darkStatusAcknowledgedText
            : const Color(0xFF92400E));
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: LigtasSpacing.m,
        vertical: LigtasSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: known
            ? (dark ? LigtasColors.darkOkBg : LigtasColors.okBg)
            : const Color(0x1FF59E0B),
        borderRadius: BorderRadius.circular(LigtasRadius.pill),
        border: Border.all(
          color: known ? LigtasColors.statusResolved : const Color(0xFFF59E0B),
          width: 1,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            known ? Icons.check_circle_rounded : Icons.help_outline_rounded,
            size: 12,
            color: foreground,
          ),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              known ? 'Location set' : 'Exact room unknown',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: foreground,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLocationActions() {
    // Half-width labels stop fitting once the text is scaled, so reuse the
    // grid's threshold and stack instead of wrapping inside a short button.
    final stack = MediaQuery.textScalerOf(context).scale(17) > 24;
    final select = LigtasSecondaryButton(
      label: 'Select location',
      onPressed: _sending ? null : _selectIncidentLocation,
      expand: true,
    );
    final check = LigtasSecondaryButton(
      label: _checkingCampusLocation ? 'Checking...' : 'Check campus',
      onPressed:
          _checkingCampusLocation || _sending ? null : _checkCampusLocation,
      expand: true,
    );
    if (stack) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          select,
          const SizedBox(height: LigtasSpacing.s),
          check,
        ],
      );
    }
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: select),
          const SizedBox(width: LigtasSpacing.s),
          Expanded(child: check),
        ],
      ),
    );
  }

  /// One live region for everything the rescuee needs to know about the
  /// location: the confirmed point (or its absence) and the campus check.
  Widget _buildLocationCaption() {
    final confirmed = _confirmedLocation;
    final locationText = confirmed == null
        ? 'No map location confirmed.'
        : 'Confirmed ${confirmed.source == LocationSource.gps ? 'GPS estimate' : 'manual pin'}: '
            '${confirmed.latitude.toStringAsFixed(6)}, '
            '${confirmed.longitude.toStringAsFixed(6)}';
    final style = LigtasTypography.bodySecondary
        .copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant);
    return Semantics(
      liveRegion: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(locationText, style: style),
          const SizedBox(height: LigtasSpacing.xs),
          Text(_campusLocationMessage, style: style),
        ],
      ),
    );
  }

  Future<void> _checkCampusLocation() async {
    if (_checkingCampusLocation || _sending) return;
    setState(() {
      _checkingCampusLocation = true;
      _campusResult = null;
    });
    final result = await _locationLookup.read(refresh: true);
    if (!mounted) return;
    setState(() {
      _checkingCampusLocation = false;
      _campusResult = result;
    });
  }

  void _clearIncidentLocation() {
    if (_sending) return;
    setState(() => _confirmedLocation = null);
  }

  Future<void> _selectIncidentLocation() async {
    if (_sending) return;
    final selected = await Navigator.of(context).push<ConfirmedLocation>(
      MaterialPageRoute(builder: (_) => LocationPickerPage(
        lookup: _locationLookup,
        initialLocation: _confirmedLocation,
        mapBuilder: widget.locationMapBuilder,
      )),
    );
    if (!mounted || selected == null || _sending) return;
    setState(() => _confirmedLocation = selected);
  }

  String get _campusLocationMessage {
    final result = _campusResult;
    if (result == null) {
      return 'Optional GPS check for MCC Main Campus.';
    }
    final message = switch (result.status) {
      CampusGeofenceStatus.inside => 'Inside campus (GPS estimate).',
      CampusGeofenceStatus.outside => 'Outside campus (GPS estimate).',
      CampusGeofenceStatus.permissionDenied =>
        'Location unavailable. Location permission was denied.',
      CampusGeofenceStatus.permissionDeniedForever =>
        'Location unavailable. Enable location permission in device settings to check again.',
      CampusGeofenceStatus.servicesDisabled =>
        'Unknown location. Location services are disabled.',
      CampusGeofenceStatus.unknown =>
        'Unknown location. GPS could not be obtained.',
    };
    final distance = result.distanceMeters;
    final accuracy = result.accuracyMeters;
    final estimate = distance == null
        ? ''
        : ' About ${distance.toStringAsFixed(1)} m from MCC Main Campus center '
            '(${campusGeofenceRadius.toStringAsFixed(0)} m radius). '
            '${accuracy == null ? 'GPS accuracy unavailable.' : 'Reported accuracy: ${accuracy.toStringAsFixed(1)} m.'} '
            'Estimates can be inaccurate, especially near the boundary.';
    return '$message$estimate Informational only; alerts can still be sent.';
  }

  Widget _buildFacilityDropdown() {
    return DropdownButtonFormField<String>(
      initialValue: _facility,
      isExpanded: true,
      isDense: false,
      itemHeight: null,
      style: LigtasTypography.bodyStrong.copyWith(
        color: Theme.of(context).colorScheme.onSurface,
        fontFamily: Theme.of(context).textTheme.bodyLarge?.fontFamily,
      ),
      dropdownColor: Theme.of(context).inputDecorationTheme.fillColor,
      iconEnabledColor: Theme.of(context).colorScheme.onSurfaceVariant,
      decoration: InputDecoration(
        labelText: 'Facility',
        labelStyle: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
        prefixIcon: Icon(
          Icons.business_rounded,
          size: 20,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
        filled: true,
        fillColor: Theme.of(context).inputDecorationTheme.fillColor,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(LigtasRadius.control),
          borderSide: BorderSide(color: Theme.of(context).colorScheme.outlineVariant, width: 1.5),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(LigtasRadius.control),
          borderSide: BorderSide(color: Theme.of(context).colorScheme.outlineVariant, width: 1.5),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(LigtasRadius.control),
          borderSide: BorderSide(color: LigtasColors.statusActive, width: 2),
        ),
      ),
      items: [
        for (final facility in facilities)
          DropdownMenuItem(
            value: facility.id,
            child: Text(
              facility.label,
            ),
          ),
      ],
      onChanged: (value) {
        setState(() {
          _facility = value ?? _facility;
        });
      },
    );
  }

  Widget _buildRoomField() {
    return LigtasTextField(
      controller: _room,
      label: 'Room / Location',
      hint: 'Room / Location',
      prefixIcon: const Icon(Icons.room_rounded, size: 20),
      onChanged: (_) {
        _roomDebounceTimer?.cancel();
        _roomDebounceTimer = Timer(const Duration(milliseconds: 300), () {
          if (mounted) setState(() {});
        });
      },
    );
  }

  Widget _buildEmergencySection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Emergency Alert',
          style: LigtasTypography.displaySmall.copyWith(
            fontWeight: FontWeight.w800,
            color: Theme.of(context).colorScheme.onSurface,
          ),
        ),
        const SizedBox(height: LigtasSpacing.xs),
        Text(
          'Select the type of emergency',
          style: LigtasTypography.bodySecondary
              .copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
        const SizedBox(height: LigtasSpacing.l),
        LayoutBuilder(builder: (context, constraints) {
          final columns = constraints.maxWidth < 320 ||
                  MediaQuery.textScalerOf(context).scale(17) > 24
              ? 1
              : 2;
          final width =
              (constraints.maxWidth - LigtasSpacing.m * (columns - 1)) /
                  columns;
          return Wrap(
              spacing: LigtasSpacing.m,
              runSpacing: LigtasSpacing.m,
              children: [
                for (final alertType in alertTypes)
                  SizedBox(
                      width: width,
                      child: _EmergencyCard(
                        label: alertType.type,
                        icon: alertType.icon,
                        isSelected: _selectedType == alertType.type,
                        onPressed: () {
                          setState(() {
                            _selectedType = alertType.type;
                          });
                        },
                      )),
              ]);
        }),
      ],
    );
  }

  bool get _holdActive =>
      _hold.status == AnimationStatus.forward && _hold.value > 0;

  bool get _sendEnabled => _selectedType != null && !_sending;

  Widget _buildSendButton() {
    // The design height grows with the user's text scale. 96 clears a 2x
    // label and icon; content can still exceed it because minHeight is only a
    // floor, so the label never clips. 48 is the accessibility touch target.
    final scale = MediaQuery.textScalerOf(context).scale(1);
    final buttonHeight = (60 * scale).clamp(48.0, 96.0);
    return Semantics(
      button: true,
      enabled: _sendEnabled,
      label: 'Send alert',
      hint: _sendEnabled
          ? 'Press and hold to confirm sending the alert, or double-tap to confirm.'
          : null,
      onLongPress: _sendEnabled ? _hold.forward : null,
      onTap: _sendEnabled ? _showConfirmDialog : null,
      child: IgnorePointer(
        ignoring: !_sendEnabled,
        child: Listener(
          onPointerDown: _sendEnabled
              ? (_) {
                  _hold.forward();
                }
              : null,
          onPointerUp: _sendEnabled
              ? (_) {
                  if (_hold.status == AnimationStatus.forward) {
                    _hold.reverse();
                  }
                }
              : null,
          onPointerCancel: _sendEnabled
              ? (_) {
                  if (_hold.status == AnimationStatus.forward) {
                    _hold.reverse();
                  }
                }
              : null,
          behavior: HitTestBehavior.opaque,
          child: AnimatedBuilder(
            animation: _hold,
            builder: (context, child) {
              return LigtasPrimaryButton(
                label: _sending ? 'SENDING...' : 'SEND ALERT',
                onPressed: null, // Disabled; we handle via Listener
                loading: _sending,
                // Driven directly by the real selection. While sending the
                // selection is still set, so the fill stays red behind the
                // white spinner; `_sending` alone gates input.
                enabledAppearance: _selectedType != null,
                leading: _sending
                    ? null
                    : _holdActive
                        ? SizedBox(
                            width: 22 * scale,
                            height: 22 * scale,
                            child: CircularProgressIndicator(
                              value: _hold.value,
                              strokeWidth: 2.5,
                              color: Colors.white,
                            ),
                          )
                        : Icon(Icons.warning_amber_rounded, size: 25 * scale),
                expand: true,
                minHeight: buttonHeight,
              );
            },
          ),
        ),
      ),
    );
  }

  void _showConfirmDialog() {
    final facility = facilities.firstWhere(
      (item) => item.id == _facility,
      orElse: () => facilities.first,
    );
    final type = _selectedType!;
    final location = _locationValue(facility.label, _room.text);
    final confirmed = _confirmedLocation;
    final coordinateSummary = confirmed == null
        ? 'No coordinates attached.'
        : 'Latitude: ${confirmed.latitude}\n'
            'Longitude: ${confirmed.longitude}\n'
            'Source: ${confirmed.source == LocationSource.gps ? 'GPS (estimate)' : 'Manual pin (not verified GPS)'}'
            '${confirmed.accuracyMeters == null ? '' : '\nAccuracy: ${confirmed.accuracyMeters} m'}';

    showDialog<void>(
      context: context,
      builder: (dialog) => AlertDialog(
        scrollable: true,
        title: const Text('Send alert?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Send a $type alert from ${facility.label} at $location?'),
            const SizedBox(height: LigtasSpacing.m),
            Text(coordinateSummary),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(dialog);
              _submitAlert();
            },
            child: const Text('Send'),
          ),
        ],
      ),
    );
  }

  Future<void> _sendAlert() async {
    if (_sending) return;
    final confirmedLocation = _confirmedLocation;

    setState(() => _sending = true);

    final facility = facilities.firstWhere(
      (item) => item.id == _facility,
      orElse: () => facilities.first,
    );

    try {
      final alert = await _api.sendAlert(
        facility: facility.label,
        type: _selectedType!,
        location: _locationValue(facility.label, _room.text),
        confirmedLocation: confirmedLocation,
      );

      if (!mounted) return;

      await Navigator.of(context).push(
        MaterialPageRoute(
            builder: (_) => AlertStatusPage(
                alert: alert, api: _api, onSignIn: widget.onSignOut)),
      );
    } on AlertSubmissionUncertainException catch (error) {
      if (!mounted) return;
      // An unknown outcome must not resolve into an immediate retry: the
      // alert may already be on its way, and a second tap could create a
      // duplicate. The dialog explains that and only dismisses: it never
      // sends, so neither action may claim to.
      _showUnknownOutcomeDialog(error.message);
    } on AlertApiException catch (error) {
      if (!mounted) return;
      showErrorBar(context, error.message);
    } catch (error) {
      // An unclassified failure may have happened before or after the request
      // reached the server, so it is reported as unconfirmed, never as failed.
      log('Alert submission failed unexpectedly: $error');
      if (!mounted) return;
      showErrorBar(context, _unconfirmedSendMessage);
    } finally {
      // Whatever happened - including coming back from the status screen - the
      // rescuee must not be left on a dead button.
      if (mounted) setState(() => _sending = false);
    }
  }

  void _showUnknownOutcomeDialog(String message) {
    showDialog<void>(
      context: context,
      builder: (dialog) => AlertDialog(
        // Scrollable so a long explanation still fits a small phone at 2x
        // text scaling instead of overflowing.
        scrollable: true,
        title: const Text('Alert status unknown'),
        content: Text(
          '$message If you already see it on the rescue service dashboard, '
          'do not send it again.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('OK, I understand'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  /// The location string submitted to the backend.
  ///
  /// An empty room used to collapse into the facility label, which
  /// reads as if the rescuee knew exactly where they were. An unknown location
  /// is now marked explicitly so rescuers can triage honestly, while still
  /// fitting the API's required string field (max 255 chars).
  static String _locationValue(String facilityLabel, String roomText) {
    final room = roomText.trim();
    if (room.isEmpty) {
      return '$facilityLabel (exact room not provided)';
    }
    return room;
  }
}

class _EmergencyCard extends StatelessWidget {
  const _EmergencyCard({
    required this.label,
    required this.icon,
    required this.isSelected,
    required this.onPressed,
  });

  final String label;
  final IconData icon;
  final bool isSelected;
  final VoidCallback onPressed;

  Color get _accent => switch (label) {
        'Lockdown' => LigtasColors.categorySecurity,
        'Fire' => LigtasColors.categoryFire,
        'Medical' => LigtasColors.categoryMedical,
        'Evacuation' => LigtasColors.categoryDisaster,
        _ => LigtasColors.primary,
      };

  @override
  Widget build(BuildContext context) {
    return Semantics(
        selected: isSelected,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(LigtasRadius.xl),
            onTap: onPressed,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              decoration: BoxDecoration(
                color: isSelected
                    ? Color.alphaBlend(_accent.withValues(alpha: 0.12),
                        Theme.of(context).colorScheme.surface)
                    : Theme.of(context).colorScheme.surface,
                borderRadius: BorderRadius.circular(LigtasRadius.xl),
                border: Border.all(
                  color: isSelected ? _accent : Theme.of(context).colorScheme.outlineVariant,
                  // Constant width: a thicker selected border would inset the
                  // content and grow the card, moving the grid and the send bar.
                  width: 1,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(
                      alpha: Theme.of(context).brightness == Brightness.dark ? 0.35 : 0.05,
                    ),
                    blurRadius: isSelected ? 14 : 8,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: isSelected
                            ? _accent
                            : _accent.withValues(alpha: 0.14),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        icon,
                        size: 26,
                        color: isSelected ? Colors.white : _accent,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Flexible(
                          child: Text(
                            label,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w900,
                              color: Theme.of(context).colorScheme.onSurface,
                            ),
                          ),
                        ),
                        // Selection stays visible without adding a line, so
                        // the grid and the send action never shift.
                        if (isSelected) ...[
                          const SizedBox(width: LigtasSpacing.xs),
                          Icon(Icons.check_rounded, size: 18, color: _accent),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ));
  }
}
