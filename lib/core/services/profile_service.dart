import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/supabase_config.dart';
import '../models/user_profile.dart';

/// Abstract service handling player profile persistence.
abstract class ProfileService {
  /// Fetches player profile by auth user UUID.
  Future<UserProfile?> fetchProfile(String userId);

  /// Checks if a username is available.
  Future<bool> isUsernameAvailable(String username, {String? excludeUserId});

  /// Creates a new profile record.
  Future<UserProfile> createProfile(UserProfile profile);

  /// Updates profile details (display name, username, avatar).
  Future<UserProfile> updateProfile({
    required String userId,
    String? displayName,
    String? username,
    String? avatarId,
  });
}

/// Supabase PostgreSQL implementation of [ProfileService].
class SupabaseProfileService implements ProfileService {
  SupabaseProfileService({SupabaseClient? client})
      : _client = client ?? SupabaseConfig.client;

  final SupabaseClient? _client;

  SupabaseClient get client {
    final c = _client ?? SupabaseConfig.client;
    if (c == null) {
      throw StateError(
        'Supabase client is not initialized. Please configure SUPABASE_URL and SUPABASE_ANON_KEY.',
      );
    }
    return c;
  }

  @override
  Future<UserProfile?> fetchProfile(String userId) async {
    try {
      final response = await client
          .from('profiles')
          .select()
          .eq('id', userId)
          .maybeSingle();

      if (response == null) return null;
      final email = client.auth.currentUser?.email;
      return UserProfile.fromMap(response, email: email);
    } catch (e, stack) {
      debugPrint('[SupabaseProfileService] fetchProfile error: $e\n$stack');
      rethrow;
    }
  }

  @override
  Future<bool> isUsernameAvailable(
    String username, {
    String? excludeUserId,
  }) async {
    try {
      var query = client.from('profiles').select('id').ilike('username', username.trim());
      if (excludeUserId != null) {
        query = query.neq('id', excludeUserId);
      }
      final response = await query;
      return (response as List).isEmpty;
    } catch (e, stack) {
      debugPrint('[SupabaseProfileService] isUsernameAvailable error: $e\n$stack');
      rethrow;
    }
  }

  @override
  Future<UserProfile> createProfile(UserProfile profile) async {
    try {
      final map = profile.toMap();
      final response = await client
          .from('profiles')
          .upsert(map)
          .select()
          .single();

      final email = client.auth.currentUser?.email;
      return UserProfile.fromMap(response, email: email);
    } catch (e, stack) {
      debugPrint('[SupabaseProfileService] createProfile error: $e\n$stack');
      rethrow;
    }
  }

  @override
  Future<UserProfile> updateProfile({
    required String userId,
    String? displayName,
    String? username,
    String? avatarId,
  }) async {
    try {
      final updates = <String, dynamic>{
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      };
      if (displayName != null) updates['display_name'] = displayName.trim();
      if (username != null) updates['username'] = username.trim();
      if (avatarId != null) updates['avatar_id'] = avatarId.trim();

      final response = await client
          .from('profiles')
          .update(updates)
          .eq('id', userId)
          .select()
          .single();

      final email = client.auth.currentUser?.email;
      return UserProfile.fromMap(response, email: email);
    } catch (e, stack) {
      debugPrint('[SupabaseProfileService] updateProfile error: $e\n$stack');
      rethrow;
    }
  }
}

/// In-memory implementation of [ProfileService] for automated testing and offline simulation.
class InMemoryProfileService implements ProfileService {
  InMemoryProfileService([Map<String, UserProfile>? initialProfiles])
      : _profiles = initialProfiles != null
            ? Map<String, UserProfile>.from(initialProfiles)
            : <String, UserProfile>{};

  final Map<String, UserProfile> _profiles;

  @override
  Future<UserProfile?> fetchProfile(String userId) async {
    return _profiles[userId];
  }

  @override
  Future<bool> isUsernameAvailable(
    String username, {
    String? excludeUserId,
  }) async {
    final lower = username.trim().toLowerCase();
    for (final entry in _profiles.entries) {
      if (excludeUserId != null && entry.key == excludeUserId) continue;
      if (entry.value.username.toLowerCase() == lower) {
        return false;
      }
    }
    return true;
  }

  @override
  Future<UserProfile> createProfile(UserProfile profile) async {
    final available = await isUsernameAvailable(profile.username);
    if (!available) {
      throw Exception('Username "${profile.username}" is already taken.');
    }
    _profiles[profile.id] = profile;
    return profile;
  }

  @override
  Future<UserProfile> updateProfile({
    required String userId,
    String? displayName,
    String? username,
    String? avatarId,
  }) async {
    final current = _profiles[userId];
    if (current == null) {
      throw Exception('Profile not found for userId: $userId');
    }

    if (username != null && username != current.username) {
      final available = await isUsernameAvailable(username, excludeUserId: userId);
      if (!available) {
        throw Exception('Username "$username" is already taken.');
      }
    }

    final updated = current.copyWith(
      displayName: displayName ?? current.displayName,
      username: username ?? current.username,
      avatarId: avatarId ?? current.avatarId,
      updatedAt: DateTime.now(),
    );
    _profiles[userId] = updated;
    return updated;
  }
}
