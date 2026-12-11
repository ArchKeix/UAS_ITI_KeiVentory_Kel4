import 'dart:convert';

/// Akun tunggal pemilik/pengrajin Keikaicraft (lihat PRD §4 dan §7.1).
class AppUser {
  const AppUser({
    required this.id,
    required this.username,
    required this.displayName,
    required this.role,
    required this.passwordHash,
  });

  final String id;
  final String username;
  final String displayName;
  final String role;

  /// Hash password tersimpan (simulasi lokal, bukan backend).
  final String passwordHash;

  AppUser copyWith({String? passwordHash}) {
    return AppUser(
      id: id,
      username: username,
      displayName: displayName,
      role: role,
      passwordHash: passwordHash ?? this.passwordHash,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'username': username,
    'displayName': displayName,
    'role': role,
    'passwordHash': passwordHash,
  };

  factory AppUser.fromJson(Map<String, dynamic> json) {
    return AppUser(
      id: json['id'] as String,
      username: json['username'] as String,
      displayName: json['displayName'] as String,
      role: json['role'] as String,
      passwordHash: json['passwordHash'] as String,
    );
  }

  String encode() => jsonEncode(toJson());

  static AppUser decode(String source) =>
      AppUser.fromJson(jsonDecode(source) as Map<String, dynamic>);
}
