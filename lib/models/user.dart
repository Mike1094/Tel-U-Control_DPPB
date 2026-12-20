/// User model for authentication
class User {
  final int id;
  final String name;
  final String email;
  final String? foto;
  final String? role;
  final String? subRole;
  final String? phone;
  final String? nimNip;
  final DateTime? createdAt;

  User({
    required this.id,
    required this.name,
    required this.email,
    this.foto,
    this.role,
    this.subRole,
    this.phone,
    this.nimNip,
    this.createdAt,
  });

  /// Safe int parsing - handles both int and String from JSON
  static int _parseInt(dynamic value, {int defaultValue = 0}) {
    if (value == null) return defaultValue;
    if (value is int) return value;
    if (value is String) return int.tryParse(value) ?? defaultValue;
    return defaultValue;
  }

  factory User.fromJson(Map<String, dynamic> json) {
    return User(
      id: _parseInt(json['id']),
      name: json['name']?.toString() ?? json['nama']?.toString() ?? '',
      email: json['email']?.toString() ?? '',
      foto: json['foto']?.toString() ?? json['profile_photo']?.toString(),
      role: json['role']?.toString(),
      subRole: json['sub_role']?.toString(),
      phone: json['phone']?.toString(),
      nimNip: json['nim_nip']?.toString(),
      createdAt: json['created_at'] != null 
          ? DateTime.tryParse(json['created_at'].toString()) 
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'email': email,
      if (foto != null) 'foto': foto,
      if (role != null) 'role': role,
      if (subRole != null) 'sub_role': subRole,
      if (phone != null) 'phone': phone,
      if (nimNip != null) 'nim_nip': nimNip,
    };
  }

  /// Mengubah objek User menjadi Map untuk tabel session SQLite
  Map<String, dynamic> toMap() {
    return {
      'user_id': id,
      'name': name,
      'email': email,
      'foto': foto,
      'role': role,
      'sub_role': subRole,
      'phone': phone,
      'nim_nip': nimNip,
      'created_at': createdAt?.toIso8601String(),
    };
  }

  /// Mengubah baris tabel session SQLite menjadi objek User
  factory User.fromMap(Map<String, dynamic> map) {
    return User(
      id: _parseInt(map['user_id']),
      name: map['name']?.toString() ?? '',
      email: map['email']?.toString() ?? '',
      foto: map['foto']?.toString(),
      role: map['role']?.toString(),
      subRole: map['sub_role']?.toString(),
      phone: map['phone']?.toString(),
      nimNip: map['nim_nip']?.toString(),
      createdAt: map['created_at'] != null
          ? DateTime.tryParse(map['created_at'].toString())
          : null,
    );
  }

  bool get isAdmin => role?.toLowerCase() == 'admin';
  bool get isSatpam => role?.toLowerCase() == 'satpam';
  bool get isCivitas => role?.toLowerCase() == 'civitas';
  bool get isWarga => role?.toLowerCase() == 'warga';
}
