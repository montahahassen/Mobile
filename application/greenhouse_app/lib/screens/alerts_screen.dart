import 'package:flutter/material.dart';

import '../models/alert.dart';
import '../services/api_exception.dart';
import '../services/greenhouse_api_service.dart';

/// Displays threshold alerts from `GET /api/alerts` and marks them as read.
class AlertsScreen extends StatefulWidget {
  const AlertsScreen({
    super.key,
    required this.apiService,
    this.initialAlerts,
  });

  final GreenhouseApiService apiService;
  final List<GreenhouseAlert>? initialAlerts;

  @override
  State<AlertsScreen> createState() => _AlertsScreenState();
}

class _AlertsScreenState extends State<AlertsScreen> {
  static const Color _primaryGreen = Color(0xFF2E7D32);
  static const Color _scaffoldBg = Color(0xFFF5F7F2);

  List<GreenhouseAlert> _alerts = const [];
  bool _isLoading = false;
  String? _errorMessage;
  final Set<int> _markingIds = <int>{};

  @override
  void initState() {
    super.initState();
    if (widget.initialAlerts != null) {
      _alerts = List<GreenhouseAlert>.from(widget.initialAlerts!);
    } else {
      _loadAlerts();
    }
  }

  Future<void> _loadAlerts() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final alerts = await widget.apiService.fetchAlerts();
      if (!mounted) return;
      setState(() {
        _alerts = alerts;
        _isLoading = false;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = error.message;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = 'Failed to load alerts: $error';
      });
    }
  }

  Future<void> _markAsRead(GreenhouseAlert alert) async {
    if (alert.isRead || _markingIds.contains(alert.id)) return;
    setState(() {
      _markingIds.add(alert.id);
      _errorMessage = null;
    });

    try {
      await widget.apiService.markAlertAsRead(alert.id);
      if (!mounted) return;
      setState(() {
        _alerts = _alerts
            .map((a) => a.id == alert.id ? a.copyWith(isRead: true) : a)
            .toList();
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _errorMessage = error.message;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Failed to update alert: $error';
      });
    } finally {
      if (mounted) {
        setState(() {
          _markingIds.remove(alert.id);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: _scaffoldBg,
        title: const Text(
          'Alerts',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh',
            onPressed: _isLoading ? null : _loadAlerts,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: _primaryGreen),
            )
          : RefreshIndicator(
              onRefresh: _loadAlerts,
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  if (_errorMessage != null) ...[
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.red.shade50,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.red.shade200),
                      ),
                      child: Text(
                        _errorMessage!,
                        style: TextStyle(
                          color: Colors.red.shade800,
                          fontSize: 13,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                  if (_alerts.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: Colors.grey.shade200),
                      ),
                      child: Column(
                        children: [
                          Icon(
                            Icons.notifications_none,
                            size: 42,
                            color: Colors.grey.shade400,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'No alerts recorded.',
                            style: TextStyle(
                              color: Colors.grey.shade600,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    ..._alerts.map(_buildAlertTile),
                ],
              ),
            ),
    );
  }

  Widget _buildAlertTile(GreenhouseAlert alert) {
    final isHigh = alert.type == 'THRESHOLD_HIGH';
    final isBusy = _markingIds.contains(alert.id);
    final accentColor = alert.isRead
        ? Colors.grey
        : (isHigh ? Colors.red.shade700 : Colors.orange.shade700);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: alert.isRead ? Colors.grey.shade200 : accentColor.withValues(alpha: 0.4),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            isHigh ? Icons.warning_amber_rounded : Icons.thermostat_auto,
            color: accentColor,
            size: 26,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  alert.message,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: alert.isRead ? FontWeight.normal : FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '${alert.sensor ?? 'sensor'} · ${_formatTimestamp(alert.createdAt)}',
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (!alert.isRead)
            TextButton(
              onPressed: isBusy ? null : () => _markAsRead(alert),
              child: isBusy
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Mark read'),
            )
          else
            Icon(Icons.check_circle_outline, color: Colors.green.shade600, size: 20),
        ],
      ),
    );
  }

  String _formatTimestamp(DateTime dateTime) {
    final local = dateTime.toLocal();
    final day = local.day.toString().padLeft(2, '0');
    final month = local.month.toString().padLeft(2, '0');
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    return '$day/$month $hour:$minute';
  }
}
