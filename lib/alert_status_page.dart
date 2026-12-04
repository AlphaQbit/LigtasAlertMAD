import 'dart:async';
import 'dart:developer';

import 'package:flutter/material.dart';

import 'constants.dart';
import 'services/alert_api.dart';
import 'design/tokens.dart';
import 'design/typography.dart';
import 'design/spacing.dart';
import 'design/radius.dart';
import 'design/widgets/secondary_button.dart';
import 'design/widgets/branded_background.dart';
import 'design/widgets/campus_header.dart';
import 'design/widgets/alert_card.dart';
import 'design/widgets/status_card.dart';

/// Shown after a rescuee sends an alert. Polls the backend so the rescuer's
/// acknowledgements and status changes show up here without a refresh.
///
/// ponytail: 5s polling, matching the dashboard. There is no WebSocket
/// server on the Laravel side; if you add Reverb/Echo, replace the timer in
/// _poll with a subscription and this becomes push instead of pull.
class AlertStatusPage extends StatefulWidget {
  const AlertStatusPage({super.key, required this.alert, this.api, this.onSignIn});

  final Alert alert;
  final AlertApi? api;
  final VoidCallback? onSignIn;

  @override
  State<AlertStatusPage> createState() => _AlertStatusPageState();
}

class _AlertStatusPageState extends State<AlertStatusPage> {
  late Alert _alert;
  late final AlertApi _api;
  Timer? _timer;
  bool _showConnectionWarning = false;
  int _consecutiveFailures = 0;
  int? _accessStatus;
  bool _returningToSignIn = false;

  @override
  void initState() {
    super.initState();
    _alert = widget.alert;
    _api =
        widget.api ?? AlertApi(); // token provided by HomePage via widget.api
    // A resolved alert has nothing left to poll for, so starting a timer would
    // only spend the rescuee's battery and data on an answer that cannot change.
    if (_alert.status != kStatusResolved) _schedulePoll();
  }

  void _schedulePoll() {
    final delay = _calculatePollDelay();
    _timer = Timer(delay, _poll);
  }

  Duration _calculatePollDelay() {
    if (_consecutiveFailures == 0) return kPollInterval;

    // Backoff: 5s, 10s, 20s, 40s, then 60s. The first failure retries on the
    // base interval, hence the -1. The step is capped so a long outage cannot
    // shift past 64 bits and wrap back to a short delay.
    final step = _consecutiveFailures > 5 ? 5 : _consecutiveFailures;
    final baseSeconds = kPollInterval.inSeconds;
    final delaySeconds =
        (baseSeconds * (1 << (step - 1))).clamp(baseSeconds, kMaxPollDelay.inSeconds);
    return Duration(seconds: delaySeconds);
  }

  @override
  void dispose() {
    _timer?.cancel();
    // Only close a client this page made; HomePage owns the shared one.
    if (widget.api == null) _api.close();
    super.dispose();
  }

  Future<void> _poll() async {
    try {
      final updated = await _api.fetchAlert(_alert.id);
      if (!mounted) return;

      final changed = updated.status != _alert.status;
      setState(() {
        _alert = updated;
        _showConnectionWarning = false;
        _consecutiveFailures = 0;
      });

      if (changed && updated.status == kStatusResolved) {
        _timer?.cancel();
        _timer = null;
        return;
      }
    } on AlertApiException catch (error) {
      if (!mounted) return;
      if (error.statusCode == 401 || error.statusCode == 403) {
        _timer?.cancel();
        _timer = null;
        setState(() {
          _accessStatus = error.statusCode;
          _showConnectionWarning = false;
        });
        return;
      }
      setState(() {
        _showConnectionWarning = true;
        _consecutiveFailures++;
      });
    } catch (error) {
      // An unexpected failure (say, a payload the parser rejects) must not
      // escape the timer callback: that would leave the chain dead while the
      // card still says it updates automatically. Treat it as a failed poll so
      // the backoff continues and the warning is honest.
      log('Alert status poll failed unexpectedly: $error');
      if (!mounted) return;
      setState(() {
        _showConnectionWarning = true;
        _consecutiveFailures++;
      });
    }

    // Schedule next poll if not resolved and still mounted
    if (mounted && _alert.status != kStatusResolved) {
      _schedulePoll();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: Theme.of(context).appBarTheme.backgroundColor,
        foregroundColor: Colors.white,
        elevation: 0,
        title: Text(
          'Alert Sent',
          style: LigtasTypography.displaySmall.copyWith(
            color: Colors.white,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      body: BrandedBackground(
          child: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            LigtasSpacing.m,
            LigtasSpacing.l,
            LigtasSpacing.m,
            LigtasSpacing.xl,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const CampusHeader(
                  subtitle: 'Track your alert', accentWordmark: true),
              const SizedBox(height: LigtasSpacing.l),
              if (_accessStatus != null) ...[
                _buildAccessWarning(),
                const SizedBox(height: LigtasSpacing.l),
              ],
              _buildStatusCard(),
              const SizedBox(height: LigtasSpacing.l),
              if (_showConnectionWarning) ...[
                _buildConnectionWarning(),
                const SizedBox(height: LigtasSpacing.l),
              ],
              _buildDetailsCard(),
              const SizedBox(height: LigtasSpacing.l),
              _buildSteps(),
              const SizedBox(height: LigtasSpacing.xl),
              _buildFooter(),
            ],
          ),
        ),
      )),
    );
  }

  Widget _buildStatusCard() {
    final resolved = _alert.status == kStatusResolved;

    return Semantics(
        liveRegion: true,
        child: LigtasAlertCard(
          title: _statusTitle(),
          status: _alert.status,
          statusIcon: Icon(resolved
              ? Icons.check_circle_rounded
              : Icons.notifications_active_rounded),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                kStatusMessages[_alert.status] ??
                    'Your alert is being handled.',
                style: LigtasTypography.bodySecondary.copyWith(
                    height: 1.4, color: Theme.of(context).colorScheme.onSurfaceVariant),
              ),
              if (!resolved && _accessStatus == null) ...[
                const SizedBox(height: LigtasSpacing.l),
                Row(
                  children: [
                    const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: LigtasColors.primary),
                    ),
                    const SizedBox(width: LigtasSpacing.m),
                    Flexible(
                      child: Text(
                        'Updating automatically...',
                        textAlign: TextAlign.center,
                        style: LigtasTypography.microLabel
                            .copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ));
  }

  String _statusTitle() => switch (_alert.status) {
        kStatusActive => 'Alert Sent',
        kStatusResponding => 'Responders Dispatched',
        kStatusAcknowledged => 'Help Is On The Way',
        kStatusResolved => 'Resolved',
        _ => 'Alert Sent',
      };

  Widget _buildAccessWarning() {
    final expired = _accessStatus == 401;
    return Semantics(
      liveRegion: true,
      child: LigtasStatusCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              expired
                  ? 'Your session has expired. Sign in again to view updates. '
                      'This does not cancel your alert. The status below is the last known status.'
                  : 'You no longer have permission to view this alert. Tracking has stopped. '
                      'This does not cancel your alert. The status below is the last known status.',
              style: LigtasTypography.body.copyWith(
                  color: Theme.of(context).colorScheme.onSurface),
            ),
            if (expired && widget.onSignIn != null) ...[
              const SizedBox(height: LigtasSpacing.m),
              LigtasSecondaryButton(
                label: 'Return to sign-in',
                onPressed: _returningToSignIn ? null : _returnToSignIn,
                expand: true,
              ),
            ],
          ],
        ),
      ),
    );
  }

  void _returnToSignIn() {
    if (_returningToSignIn) return;
    setState(() => _returningToSignIn = true);
    final onSignIn = widget.onSignIn!;
    Navigator.of(context).popUntil((route) => route.isFirst);
    onSignIn();
  }

  Widget _buildConnectionWarning() {
    return Semantics(
        liveRegion: true,
        child: LigtasStatusCard(
          accent: LigtasColors.statusAcknowledged,
          child: Row(
            children: [
              Icon(Icons.wifi_off_rounded,
                  color: Theme.of(context).brightness == Brightness.dark
                      ? LigtasColors.darkStatusAcknowledgedText : const Color(0xFF92400E),
                  size: 20),
              const SizedBox(width: LigtasSpacing.m),
              Expanded(
                child: Text(
                  'Lost connection to the rescue service. Still trying...',
                  style: TextStyle(
                    fontSize: 13,
                    color: Theme.of(context).brightness == Brightness.dark
                        ? LigtasColors.darkStatusAcknowledgedText : const Color(0xFF92400E),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ));
  }

  Widget _buildDetailsCard() {
    return LigtasStatusCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'YOUR ALERT',
            style: LigtasTypography.microLabel
                .copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: LigtasSpacing.m),
          Text('Type',
              style: LigtasTypography.bodySecondary
                  .copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
          const SizedBox(height: LigtasSpacing.xs),
          Chip(
            label:
                Text(_alert.type.trim().isEmpty ? 'Not provided' : _alert.type),
            labelStyle: LigtasTypography.bodyStrong
                .copyWith(color: Theme.of(context).colorScheme.onSurface),
            backgroundColor: Theme.of(context).inputDecorationTheme.fillColor,
            side: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
          ),
          const SizedBox(height: LigtasSpacing.m),
          _detailRow('Facility', _alert.facility),
          _detailRow('Location', _alert.location),
          _detailRow('Reference', '#${_alert.id}'),
          if (_alert.responseSeconds != null)
            _detailRow('Response time', '${_alert.responseSeconds}s'),
          if (_alert.createdAt != null)
            _detailRow('Created at', _formatTimestamp(_alert.createdAt!)),
          if (_alert.acknowledgedAt != null)
            _detailRow(
                'Acknowledged at', _formatTimestamp(_alert.acknowledgedAt!)),
          if (_alert.resolvedAt != null)
            _detailRow('Resolved at', _formatTimestamp(_alert.resolvedAt!)),
          if (_alert.details.trim().isNotEmpty)
            _detailRow('Details', _alert.details),
        ],
      ),
    );
  }

  Widget _detailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: LigtasSpacing.m),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: LigtasTypography.bodySecondary.copyWith(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: LigtasSpacing.xs),
          Text(
            value.trim().isEmpty ? 'Not provided' : value,
            style: LigtasTypography.bodyStrong
                .copyWith(fontSize: 14, color: Theme.of(context).colorScheme.onSurface),
          ),
        ],
      ),
    );
  }

  String _formatTimestamp(DateTime value) {
    final local = value.toLocal();
    final formats = MaterialLocalizations.of(context);
    return '${formats.formatFullDate(local)} · ${formats.formatTimeOfDay(TimeOfDay.fromDateTime(local), alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context))}';
  }

  Widget _buildSteps() {
    const order = [
      kStatusActive,
      kStatusResponding,
      kStatusAcknowledged,
      kStatusResolved
    ];
    const labels = {
      kStatusActive: 'Alert sent',
      kStatusResponding: 'Responders dispatched',
      kStatusAcknowledged: 'Acknowledged',
      kStatusResolved: 'Resolved',
    };

    final currentIndex = order.indexOf(_alert.status);

    return LigtasStatusCard(
      accent: LigtasColors.statusResolved,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'PROGRESS',
            style: LigtasTypography.microLabel
                .copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: LigtasSpacing.m),
          for (var i = 0; i < order.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: LigtasSpacing.m),
              child: Row(
                children: [
                  Icon(
                    i <= currentIndex
                        ? Icons.check_circle_rounded
                        : Icons.radio_button_unchecked,
                    size: 20,
                    color: i <= currentIndex
                        ? LigtasColors.statusResolved
                        : Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: LigtasSpacing.m),
                  Flexible(
                    child: Text(
                      labels[order[i]]!,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: i == currentIndex
                            ? FontWeight.w800
                            : FontWeight.w500,
                        color: i <= currentIndex
                            ? Theme.of(context).colorScheme.onSurface
                            : Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildFooter() {
    return LigtasSecondaryButton(
      radius: LigtasRadius.control,
      label: 'Back',
      onPressed: () => Navigator.of(context).pop(),
      expand: true,
      minHeight: 56,
    );
  }
}
