import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'constants.dart';
import 'alert_status_page.dart';
import 'services/alert_api.dart';
import 'services/auth_service.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key, this.onSignOut, this.api, this.auth});

  final VoidCallback? onSignOut;

  /// Injected by tests; defaults to the real backend client.
  final AlertApi? api;

  /// Supplies the bearer token the status page needs to read alert updates.
  /// Sending an alert is unauthenticated, but reading its status is not.
  final AuthService? auth;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with TickerProviderStateMixin {
  final _room = TextEditingController(text: 'Room 214');
  String? _selectedType;
  String _facility = facilities.first.id;
  bool _sending = false;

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
      backgroundColor: kBg,
      appBar: AppBar(
        backgroundColor: kPrimary,
        foregroundColor: Colors.white,
        elevation: 0,
        titleSpacing: 4,
        title: const Text(
          'LigtasAlert',
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildLocationPanel(),

              const SizedBox(height: 30),

              const Text(
                'Emergency Alert',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  color: kTextPrimary,
                ),
              ),

              const SizedBox(height: 5),

              const Text(
                'Select the type of emergency',
                style: TextStyle(
                  fontSize: 14,
                  color: kTextSecondary,
                ),
              ),

              const SizedBox(height: 16),

              _buildAlertGrid(),

              const SizedBox(height: 28),

              _buildSendButton(),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _sendAlert() async {
    if (_sending) return;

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
      );

      if (!mounted) return;

      await Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => AlertStatusPage(alert: alert, api: _api)),
      );

      // Back from the status screen: reset so a new alert can be sent.
      if (mounted) setState(() => _sending = false);
    } on AlertSubmissionUncertainException catch (error) {
      if (!mounted) return;
      setState(() => _sending = false);
      // An unknown outcome must not resolve into an immediate retry: the
      // alert may already be on its way, and a second tap could create a
      // duplicate. The dialog explains that and only offers a deliberate
      // choice, with "Send another" explicitly accepting the duplicate risk.
      _showUnknownOutcomeDialog(error.message);
    } on AlertApiException catch (error) {
      if (!mounted) return;
      setState(() => _sending = false);
      showErrorBar(context, error.message);
    }
  }

  void _showUnknownOutcomeDialog(String message) {
    showDialog<void>(
      context: context,
      builder: (dialog) => AlertDialog(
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
            child: const Text('Send another alert'),
          ),
        ],
      ),
    );
  }

  /// The location string submitted to the backend.
  ///
  /// ponytail: an empty room used to collapse into the facility label, which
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

  Widget _buildLocationPanel() {
    final facility = facilities.firstWhere(
      (item) => item.id == _facility,
      orElse: () => facilities.first,
    );

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: kSurface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: kBorder,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'YOUR LOCATION',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 1,
              color: kTextSecondary,
            ),
          ),

          const SizedBox(height: 12),

          Column(
            children: [
              Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: kPrimary.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(
                      LucideIcons.map_pin,
                      color: kPrimary,
                      size: 27,
                    ),
                  ),

                  const SizedBox(width: 12),

                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          facility.label,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: kTextPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _room.text.isEmpty
                              ? 'Exact room not provided'
                              : _room.text,
                          style: const TextStyle(
                            fontSize: 14,
                            color: kTextSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),

              // The status pill sits on its own line so it can never
              // overflow the summary row on a small screen.
              Align(
                alignment: Alignment.centerRight,
                child: _buildLocationStatus(),
              ),
            ],
          ),

          const SizedBox(height: 16),

          Row(
            children: [
              Expanded(
                child: _buildLocationDropdown(),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildRoomField(),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// The location pill changes colour so a rescuee can tell "I know where I
  /// am" from "I only know the building" without reading the text twice.
  Widget _buildLocationStatus() {
    final known = _room.text.trim().isNotEmpty;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 6,
      ),
      decoration: BoxDecoration(
        color: known ? kOkBg : const Color(0xFFFEF3C7),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: known ? kOkDot : const Color(0xFFF59E0B),
          width: 1,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            known ? Icons.check_circle_rounded : Icons.help_outline_rounded,
            size: 11,
            color: known ? kOkDot : const Color(0xFFB45309),
          ),
          const SizedBox(width: 5),
          Text(
            known ? 'Location set' : 'Exact room unknown',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: known ? kOkText : const Color(0xFF92400E),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLocationDropdown() {
    return DropdownButtonFormField<String>(
      initialValue: _facility,
      isExpanded: true,
      decoration: _inputDecoration(
        icon: Icons.business_rounded,
        hint: 'Facility',
      ),
      items: [
        for (final facility in facilities)
          DropdownMenuItem(
            value: facility.id,
            child: Text(
              facility.label,
              overflow: TextOverflow.ellipsis,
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
    return TextField(
      controller: _room,
      onChanged: (_) {
        _roomDebounceTimer?.cancel();
        _roomDebounceTimer = Timer(const Duration(milliseconds: 300), () {
          if (mounted) setState(() {});
        });
      },
      decoration: _inputDecoration(
        icon: Icons.room_rounded,
        hint: 'Room / Location',
      ),
    );
  }

  InputDecoration _inputDecoration({
    required IconData icon,
    required String hint,
  }) {
    return InputDecoration(
      hintText: hint,
      prefixIcon: Icon(
        icon,
        size: 19,
        color: kTextSecondary,
      ),
      filled: true,
      fillColor: kBg,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 12,
        vertical: 14,
      ),
      border: kFieldBorder(13),
      enabledBorder: kFieldBorder(13),
      focusedBorder: kFieldBorder(13, focused: true),
    );
  }

  Widget _buildAlertGrid() {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: alertTypes.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 14,
        mainAxisSpacing: 14,
        childAspectRatio: 0.95,
      ),
      itemBuilder: (context, index) {
        final alertType = alertTypes[index];

        return _EmergencyCard(
          label: alertType.type,
          icon: alertType.icon,
          isSelected: _selectedType == alertType.type,
          onPressed: () {
            setState(() {
              _selectedType = alertType.type;
            });
          },
        );
      },
    );
  }

  bool get _holdActive =>
      _hold.status == AnimationStatus.forward && _hold.value > 0;

  Widget _buildHoldButton() {
    final enabled = _selectedType != null && !_sending;

    final button = FilledButton.icon(
      onPressed: null,
      style: FilledButton.styleFrom(
        backgroundColor: kPrimary,
        disabledBackgroundColor: _holdActive
            ? kHoldActive
            : enabled
                ? kPrimary
                : kBorder,
        foregroundColor: Colors.white,
        disabledForegroundColor: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
      ),
      icon: _sending
          ? const SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
            )
          : _holdActive
              ? CircularProgressIndicator(value: _hold.value)
              : const Icon(Icons.warning_amber_rounded, size: 25),
      label: Text(
        _sending ? 'SENDING...' : 'SEND ALERT',
        style: const TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w900,
          letterSpacing: 0.5,
        ),
      ),
    );

    return Semantics(
      button: true,
      enabled: enabled,
      label: 'Send alert',
      hint: enabled
          ? 'Press and hold to confirm sending the alert, or double-tap to confirm.'
          : null,
      // Accessible alternative: onLongPress for screen readers that support it,
      // onTap shows confirmation dialog for keyboard/screen-reader users.
      onLongPress: enabled ? _hold.forward : null,
      onTap: enabled ? _showConfirmDialog : null,
      child: IgnorePointer(
        ignoring: !enabled,
        child: Listener(
          onPointerDown: enabled
              ? (_) {
                  _hold.forward();
                }
              : null,
          onPointerUp: enabled
              ? (_) {
                  if (_hold.status == AnimationStatus.forward) {
                    _hold.reverse();
                  }
                }
              : null,
          onPointerCancel: enabled
              ? (_) {
                  if (_hold.status == AnimationStatus.forward) {
                    _hold.reverse();
                  }
                }
              : null,
          behavior: HitTestBehavior.opaque,
          child: button,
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

    showDialog<void>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Send alert?'),
        content: Text('Send a $type alert from ${facility.label} at $location?'),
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

  Widget _buildSendButton() {
    return _buildHoldButton();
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

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onPressed,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          decoration: BoxDecoration(
            color: isSelected
                ? kPrimary.withValues(alpha: 0.08)
                : kSurface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isSelected ? kPrimary : kBorder,
              width: isSelected ? 2.5 : 1,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(
                  alpha: isSelected ? 0.08 : 0.035,
                ),
                blurRadius: isSelected ? 14 : 8,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                width: 76,
                height: 76,
                decoration: BoxDecoration(
                  color: isSelected
                      ? kPrimary
                      : kPrimary.withValues(alpha: 0.08),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  icon,
                  size: 38,
                  color: isSelected
                      ? Colors.white
                      : kPrimary,
                ),
              ),

              const SizedBox(height: 16),

              Text(
                label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w900,
                  color: isSelected
                      ? kPrimary
                      : kTextPrimary,
                ),
              ),

              if (isSelected) ...[
                const SizedBox(height: 6),
                const Text(
                  'SELECTED',
                  style: TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1,
                    color: kPrimary,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
