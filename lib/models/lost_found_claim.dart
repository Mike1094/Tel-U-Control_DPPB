import '../config/api_config.dart';

/// Model pengajuan klaim kepemilikan barang Lost & Found.
class LostFoundClaim {
  final int id;
  final int lostFoundItemId;
  final int userId;
  final String claimantName;
  final String? claimantRole;
  final String keteranganKlaim;
  final String kontakPengklaim;
  final String? _rawFotoBukti;
  final String status; // 'pending', 'approved', 'rejected'
  final int? verifiedBy;
  final String? verifierName;
  final String? catatanVerifikasi;
  final DateTime? verifiedAt;
  final DateTime? createdAt;

  const LostFoundClaim({
    required this.id,
    required this.lostFoundItemId,
    required this.userId,
    required this.claimantName,
    this.claimantRole,
    required this.keteranganKlaim,
    required this.kontakPengklaim,
    String? fotoBukti,
    required this.status,
    this.verifiedBy,
    this.verifierName,
    this.catatanVerifikasi,
    this.verifiedAt,
    this.createdAt,
  }) : _rawFotoBukti = fotoBukti;

  String? get fotoBuktiUrl => ApiConfig.getImageUrl(_rawFotoBukti);
  String? get rawFotoBukti => _rawFotoBukti;
  bool get hasFotoBukti => fotoBuktiUrl != null && fotoBuktiUrl!.isNotEmpty;

  bool get isPending => status == 'pending';
  bool get isApproved => status == 'approved';
  bool get isRejected => status == 'rejected';

  static int? _parseInt(dynamic value) {
    if (value == null) return null;
    if (value is int) return value;
    if (value is String) return int.tryParse(value);
    return null;
  }

  factory LostFoundClaim.fromJson(Map<String, dynamic> json) {
    final userObj = json['user'] is Map
        ? Map<String, dynamic>.from(json['user'] as Map)
        : null;
    final verifierObj = json['verifier'] is Map
        ? Map<String, dynamic>.from(json['verifier'] as Map)
        : null;

    return LostFoundClaim(
      id: _parseInt(json['id']) ?? 0,
      lostFoundItemId: _parseInt(json['lost_found_item_id']) ?? 0,
      userId: _parseInt(json['user_id']) ?? _parseInt(userObj?['id']) ?? 0,
      claimantName: userObj?['name']?.toString() ?? 'Pengguna',
      claimantRole: userObj?['role']?.toString(),
      keteranganKlaim: json['keterangan_klaim']?.toString() ?? '',
      kontakPengklaim: json['kontak_pengklaim']?.toString() ?? '',
      fotoBukti: json['foto_bukti_url']?.toString() ?? json['foto_bukti']?.toString(),
      status: json['status']?.toString() ?? 'pending',
      verifiedBy: _parseInt(json['verified_by']),
      verifierName: verifierObj?['name']?.toString(),
      catatanVerifikasi: json['catatan_verifikasi']?.toString(),
      verifiedAt: json['verified_at'] != null
          ? DateTime.tryParse(json['verified_at'].toString())
          : null,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString())
          : null,
    );
  }
}
