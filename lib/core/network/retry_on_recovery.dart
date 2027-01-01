import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:mangabaka_app/core/network/backend_health_service.dart';

/// Runs [retry] once each time the service comes back. Out of view it waits until the screen is
/// shown again, so a return never makes every open page load at once.
class RetryOnRecovery extends StatefulWidget {
  final ValueListenable<BackendHealthStatus> status;

  /// Loads only what failed, and answers whether that brought anything back. True when nothing
  /// had failed.
  final Future<bool> Function() retry;
  final Widget child;

  const RetryOnRecovery({
    super.key,
    required this.status,
    required this.retry,
    required this.child,
  });

  @override
  State<RetryOnRecovery> createState() => _RetryOnRecoveryState();
}

class _RetryOnRecoveryState extends State<RetryOnRecovery> {
  /// Endpoints that stay broken make each retry count as a new outage, which then ends by itself.
  /// Skipping one return breaks that circle.
  static const int _maxInVain = 3;
  int _inVain = 0;

  late bool _wasDown;
  bool _due = false;
  bool _visible = false;

  @override
  void initState() {
    super.initState();
    _wasDown = widget.status.value == BackendHealthStatus.down;
    widget.status.addListener(_onStatus);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _visible = Visibility.of(context) && TickerMode.valuesOf(context).enabled;
    if (_visible && _due) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _retryIfDue());
    }
  }

  @override
  void didUpdateWidget(RetryOnRecovery oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.status == widget.status) return;
    oldWidget.status.removeListener(_onStatus);
    widget.status.addListener(_onStatus);
  }

  @override
  void dispose() {
    widget.status.removeListener(_onStatus);
    super.dispose();
  }

  void _onStatus() {
    final down = widget.status.value == BackendHealthStatus.down;
    _due = !down && (_due || _wasDown);
    _wasDown = down;
    _retryIfDue();
  }

  Future<void> _retryIfDue() async {
    if (!mounted || !_visible || !_due) return;
    _due = false;
    if (_inVain == _maxInVain) {
      _inVain = 0;
      return;
    }
    _inVain = await widget.retry() ? 0 : _inVain + 1;
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
