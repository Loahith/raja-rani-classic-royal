/// Represents an authenticated player's profile in RAJA RANI : CLASSIC ROYAL.
class UserProfile {
  const UserProfile({
    required this.id,
    required this.username,
    required this.displayName,
    this.email,
    this.avatarId = 'raja',
    required this.createdAt,
    required this.updatedAt,
  });

  /// Supabase auth user UUID.
  final String id;

  /// Unique username handle (e.g. `royal_master`, `thief_hunter`).
  final String username;

  /// Visible player display name (e.g. `Raja Vikram`).
  final String displayName;

  /// Account email address (derived from auth session).
  final String? email;

  /// Character or cartoon avatar identifier (matches [AvatarCatalog]).
  final String avatarId;

  /// Date account/profile was created.
  final DateTime createdAt;

  /// Date profile was last updated.
  final DateTime updatedAt;

  UserProfile copyWith({
    String? id,
    String? username,
    String? displayName,
    String? email,
    String? avatarId,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return UserProfile(
      id: id ?? this.id,
      username: username ?? this.username,
      displayName: displayName ?? this.displayName,
      email: email ?? this.email,
      avatarId: avatarId ?? this.avatarId,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'username': username,
      'display_name': displayName,
      'avatar_id': avatarId,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  factory UserProfile.fromMap(Map<String, dynamic> map, {String? email}) {
    return UserProfile(
      id: map['id'] as String? ?? '',
      username: map['username'] as String? ?? 'player',
      displayName: map['display_name'] as String? ?? 'Royal Player',
      email: email ?? map['email'] as String?,
      avatarId: map['avatar_id'] as String? ?? 'raja',
      createdAt: map['created_at'] != null
          ? DateTime.tryParse(map['created_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
      updatedAt: map['updated_at'] != null
          ? DateTime.tryParse(map['updated_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is UserProfile &&
        other.id == id &&
        other.username == username &&
        other.displayName == displayName &&
        other.email == email &&
        other.avatarId == avatarId &&
        other.createdAt == createdAt &&
        other.updatedAt == updatedAt;
  }

  @override
  int get hashCode => Object.hash(
        id,
        username,
        displayName,
        email,
        avatarId,
        createdAt,
        updatedAt,
      );

  @override
  String toString() {
    return 'UserProfile(id: $id, username: $username, displayName: $displayName, avatarId: $avatarId)';
  }
}
