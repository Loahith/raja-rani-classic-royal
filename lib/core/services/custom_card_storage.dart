import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/custom_card_models.dart';

/// Persistence contract for [CustomCardDeckState] metadata.
abstract class CustomCardStorage {
  Future<CustomCardDeckState> load();
  Future<void> save(CustomCardDeckState state);
  Future<void> clear();
}

/// Persists custom card deck configuration in [SharedPreferences] independently
/// from user profile or audio settings.
class SharedPreferencesCustomCardStorage implements CustomCardStorage {
  const SharedPreferencesCustomCardStorage();

  static const String _storageKey = 'rr_custom_cards_v1';

  @override
  Future<CustomCardDeckState> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey);
    if (raw == null || raw.isEmpty) {
      return const CustomCardDeckState();
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return CustomCardDeckState.fromJson(decoded);
      }
      if (decoded is Map) {
        return CustomCardDeckState.fromJson(Map<String, dynamic>.from(decoded));
      }
    } catch (_) {
      // Fall back cleanly if corrupted JSON is encountered.
    }
    return const CustomCardDeckState();
  }

  @override
  Future<void> save(CustomCardDeckState state) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_storageKey, jsonEncode(state.toJson()));
  }

  @override
  Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_storageKey);
  }
}

/// In-memory metadata store used in unit and widget tests.
class InMemoryCustomCardStorage implements CustomCardStorage {
  InMemoryCustomCardStorage([
    CustomCardDeckState initial = const CustomCardDeckState(),
  ]) : _state = initial;

  CustomCardDeckState _state;

  @override
  Future<CustomCardDeckState> load() async => _state;

  @override
  Future<void> save(CustomCardDeckState state) async {
    _state = state;
  }

  @override
  Future<void> clear() async {
    _state = const CustomCardDeckState();
  }
}
