import '../config/api_config.dart';
import 'lost_found_claim.dart';

/// Lost & Found item model
class LostFound {
  final int? id;
  final String jenis; // 'hilang' or 'ditemukan'
  final String namaBarang;
  final String lokasi;
  final String deskripsi;
  final String? _rawFoto; // Raw path from API
  final String? localFoto; // Cached local file path for offline mode
  final String? status;
  final int? userId;
  final String? reporterName;
  final String? reporterPhone;
  final String? reporterEmail;
  final String? reporterRole;
  final int? linkedLostId;
  final LostFound? linkedLostItem;
  final List<LostFoundClaim>? claims;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  LostFound({
    this.id,
    required this.jenis,
    required this.namaBarang,
    required this.lokasi,
    required this.deskripsi,
    String? foto,
    this.localFoto,
    this.status,
    this.userId,
    this.reporterName,
    this.reporterPhone,
    this.reporterEmail,
    this.reporterRole,
    this.linkedLostId,
    this.linkedLostItem,
    this.claims,
    this.createdAt,
    this.updatedAt,
  }) : _rawFoto = foto;

  /// Get the full image URL based on current server configuration
  String? get foto {
    if (_rawFoto == null || _rawFoto.isEmpty) return null;
    
    // If it's already a full URL, return as-is
    if (_rawFoto.startsWith('http://') || _rawFoto.startsWith('https://')) {
      return _rawFoto;
    }
    
    // Use ApiConfig helper to construct the correct URL
    return ApiConfig.getImageUrl(_rawFoto);
  }
  
  /// Get raw foto path (for internal use)
  String? get rawFoto => _rawFoto;

  /// True jika item memiliki URL foto atau file cache lokal.
  bool get hasFoto =>
      (foto != null && foto!.isNotEmpty) ||
      (localFoto != null && localFoto!.isNotEmpty);

  /// Safe int parsing - handles both int and String from JSON
  static int? _parseInt(dynamic value) {
    if (value == null) return null;
    if (value is int) return value;
    if (value is String) return int.tryParse(value);
    return null;
  }

  factory LostFound.fromJson(Map<String, dynamic> json) {
    // Get raw image path based on server type
    String? rawImagePath;
    
    if (ApiConfig.isProductionServer()) {
      // Production: use 'foto' field (raw path) and construct URL ourselves
      rawImagePath = json['foto']?.toString() ?? json['foto_url']?.toString();
    } else {
      // Local: try foto_url first (full URL from accessor), fallback to foto
      rawImagePath = json['foto_url']?.toString() ?? json['foto']?.toString();
    }

    final userObj = json['user'] is Map
        ? Map<String, dynamic>.from(json['user'] as Map)
        : null;
    final linkedObj = json['linked_lost_item'] is Map
        ? LostFound.fromJson(
            Map<String, dynamic>.from(json['linked_lost_item'] as Map),
          )
        : null;
    final claimsList = json['claims'] is List
        ? (json['claims'] as List)
            .whereType<Map>()
            .map((m) => LostFoundClaim.fromJson(Map<String, dynamic>.from(m)))
            .toList()
        : null;

    return LostFound(
      id: _parseInt(json['id']),
      jenis: json['jenis']?.toString() ?? 'hilang',
      // Laravel uses 'nama_barang'
      namaBarang: json['nama_barang']?.toString() ?? json['nama']?.toString() ?? '',
      // Laravel uses 'lokasi_ditemukan'
      lokasi: json['lokasi_ditemukan']?.toString() ?? json['lokasi']?.toString() ?? '',
      deskripsi: json['deskripsi']?.toString() ?? '',
      foto: rawImagePath,
      status: json['status']?.toString(),
      userId: _parseInt(json['user_id']) ?? _parseInt(userObj?['id']),
      reporterName: userObj?['name']?.toString(),
      reporterPhone: userObj?['phone']?.toString(),
      reporterEmail: userObj?['email']?.toString(),
      reporterRole: userObj?['role']?.toString(),
      linkedLostId: _parseInt(json['linked_lost_id']),
      linkedLostItem: linkedObj,
      claims: claimsList,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString())
          : null,
      updatedAt: json['updated_at'] != null
          ? DateTime.tryParse(json['updated_at'].toString())
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      if (id != null) 'id': id,
      'jenis': jenis,
      'nama_barang': namaBarang,
      // Send as 'lokasi_ditemukan' as Laravel expects
      'lokasi_ditemukan': lokasi,
      'deskripsi': deskripsi,
      if (_rawFoto != null) 'foto': _rawFoto,
      if (status != null) 'status': status,
      if (linkedLostId != null) 'linked_lost_id': linkedLostId,
    };
  }

  LostFound copyWith({
    int? id,
    String? jenis,
    String? namaBarang,
    String? lokasi,
    String? deskripsi,
    String? foto,
    String? localFoto,
    bool clearLocalFoto = false,
    String? status,
    int? userId,
    String? reporterName,
    String? reporterPhone,
    String? reporterEmail,
    String? reporterRole,
    int? linkedLostId,
    LostFound? linkedLostItem,
    List<LostFoundClaim>? claims,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return LostFound(
      id: id ?? this.id,
      jenis: jenis ?? this.jenis,
      namaBarang: namaBarang ?? this.namaBarang,
      lokasi: lokasi ?? this.lokasi,
      deskripsi: deskripsi ?? this.deskripsi,
      foto: foto ?? _rawFoto,
      localFoto: clearLocalFoto ? null : (localFoto ?? this.localFoto),
      status: status ?? this.status,
      userId: userId ?? this.userId,
      reporterName: reporterName ?? this.reporterName,
      reporterPhone: reporterPhone ?? this.reporterPhone,
      reporterEmail: reporterEmail ?? this.reporterEmail,
      reporterRole: reporterRole ?? this.reporterRole,
      linkedLostId: linkedLostId ?? this.linkedLostId,
      linkedLostItem: linkedLostItem ?? this.linkedLostItem,
      claims: claims ?? this.claims,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  bool get isLost => jenis == 'hilang';
  bool get isFound => jenis == 'ditemukan';

  /// Mengubah objek LostFound menjadi Map untuk tabel lost_found SQLite
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'jenis': jenis,
      'nama_barang': namaBarang,
      'lokasi_ditemukan': lokasi,
      'deskripsi': deskripsi,
      'foto': _rawFoto,
      'local_foto': localFoto,
      'status': status,
      'user_id': userId,
      'linked_lost_id': linkedLostId,
      'created_at': createdAt?.toIso8601String(),
      'updated_at': updatedAt?.toIso8601String(),
      'synced_at': DateTime.now().toIso8601String(),
    };
  }

  /// Mengubah baris tabel lost_found SQLite menjadi objek LostFound
  factory LostFound.fromMap(Map<String, dynamic> map) {
    return LostFound(
      id: _parseInt(map['id']),
      jenis: map['jenis']?.toString() ?? 'hilang',
      namaBarang: map['nama_barang']?.toString() ?? '',
      lokasi: map['lokasi_ditemukan']?.toString() ?? '',
      deskripsi: map['deskripsi']?.toString() ?? '',
      foto: map['foto']?.toString(),
      localFoto: map['local_foto']?.toString(),
      status: map['status']?.toString(),
      userId: _parseInt(map['user_id']),
      linkedLostId: _parseInt(map['linked_lost_id']),
      createdAt: map['created_at'] != null
          ? DateTime.tryParse(map['created_at'].toString())
          : null,
      updatedAt: map['updated_at'] != null
          ? DateTime.tryParse(map['updated_at'].toString())
          : null,
    );
  }
}
