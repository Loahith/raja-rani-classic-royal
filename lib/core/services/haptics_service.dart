import 'package:flutter/services.dart';

import '../models/app_settings.dart';

/// Centralizes subtle haptic feedback while respecting user vibration settings.
class HapticsService {
  const HapticsService();

  Future<void> uiTap(AppSettings settings) async {
    if (!settings.hapticsEnabled) return;
    try {
      await HapticFeedback.selectionClick();
    } catch (_) {}
  }

  Future<void> chitSelected(AppSettings settings) async {
    if (!settings.hapticsEnabled) return;
    try {
      await HapticFeedback.lightImpact();
    } catch (_) {}
  }

  Future<void> cardFlipped(AppSettings settings) async {
    if (!settings.hapticsEnabled) return;
    try {
      await HapticFeedback.mediumImpact();
    } catch (_) {}
  }

  Future<void> accusation(AppSettings settings) async {
    if (!settings.hapticsEnabled) return;
    try {
      await HapticFeedback.mediumImpact();
    } catch (_) {}
  }

  Future<void> majorReveal(AppSettings settings) async {
    if (!settings.hapticsEnabled) return;
    try {
      await HapticFeedback.heavyImpact();
    } catch (_) {}
  }

  Future<void> victory(AppSettings settings) async {
    if (!settings.hapticsEnabled) return;
    try {
      await HapticFeedback.vibrate();
    } catch (_) {}
  }
}
