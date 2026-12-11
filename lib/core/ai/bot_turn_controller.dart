import 'dart:async';

/// Serializes asynchronous AI turn execution and prevents duplicate triggers,
/// overlapping delays, or stale actions after timers/phase transitions.
class BotTurnController {
  Timer? _pendingTimer;
  String? _scheduledTurnKey;
  bool _isExecuting = false;
  bool _disposed = false;

  bool get isBusy => _pendingTimer != null || _isExecuting;

  String? get activeTurnKey => _scheduledTurnKey;

  /// Schedules [action] after [delay] iff [turnKey] is not already scheduled or running.
  void scheduleTurn({
    required String turnKey,
    required Duration delay,
    required Future<void> Function() action,
  }) {
    if (_disposed) return;
    if (_scheduledTurnKey == turnKey || _isExecuting) {
      return;
    }

    cancelPending();
    _scheduledTurnKey = turnKey;

    _pendingTimer = Timer(delay, () async {
      _pendingTimer = null;
      if (_disposed || _scheduledTurnKey != turnKey || _isExecuting) {
        return;
      }
      _isExecuting = true;
      try {
        await action();
      } finally {
        _isExecuting = false;
        if (_scheduledTurnKey == turnKey) {
          _scheduledTurnKey = null;
        }
      }
    });
  }

  /// Cancels any queued turn without disturbing an already-settled turn.
  void cancelPending() {
    _pendingTimer?.cancel();
    _pendingTimer = null;
    if (!_isExecuting) {
      _scheduledTurnKey = null;
    }
  }

  void dispose() {
    _disposed = true;
    _pendingTimer?.cancel();
    _pendingTimer = null;
    _scheduledTurnKey = null;
  }
}
