import '../config/api_config.dart';

/// Laporan Kerusakan Fasilitas model
class Laporan {
  final int? id;
  final String judul;
  final String lokasi;
  final String deskripsi;
  final String? _rawFoto; // Raw path from API
  final String? localFoto; // Cached local file path for offline mode
  final String? status;
  final String? feedback;
  final String? pelapor;
  final int? userId;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  Laporan({
    this.id,
    required this.judul,
    required this.lokasi,
    required this.deskripsi,
    String? foto,
    this.localFoto,
    this.status,
    this.feedback,
    this.pelapor,
    this.userId,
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

  /// True jika laporan memiliki URL foto atau file cache lokal.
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

  factory Laporan.fromJson(Map<String, dynamic> json) {
    // Get raw image path - prioritize image_url if available (for local server with accessor)
    // Otherwise use image field
    String? rawImagePath;
    
    if (ApiConfig.isProductionServer()) {
      // Production: use 'image' field (raw path) and construct URL ourselves
      rawImagePath = json['image']?.toString();
    } else {
      // Local: try image_url first (full URL from accessor), fallback to image
      rawImagePath = json['image_url']?.toString() ?? json['image']?.toString();
    }
    
    final dynamic userObj = json['user'];
    final String? reporterName = userObj is Map
        ? (userObj['name'] ?? userObj['nama'])?.toString()
        : (json['pelapor'] ?? json['reporter_name'])?.toString();

    return Laporan(
      id: _parseInt(json['id']),
      // Laravel uses English field names: title, description, location, image
      judul: json['title']?.toString() ?? json['judul']?.toString() ?? '',
      lokasi: json['location']?.toString() ?? json['lokasi']?.toString() ?? '',
      deskripsi: json['description']?.toString() ?? json['deskripsi']?.toString() ?? '',
      foto: rawImagePath,
      status: json['status']?.toString(),
      feedback: json['feedback']?.toString(),
      pelapor: reporterName,
      userId: _parseInt(json['user_id']),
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
      // Send with Indonesian field names as Laravel API expects
      'judul': judul,
      'lokasi': lokasi,
      'deskripsi': deskripsi,
      if (_rawFoto != null) 'foto': _rawFoto,
      if (status != null) 'status': status,
    };
  }

  Laporan copyWith({
    int? id,
    String? judul,
    String? lokasi,
    String? deskripsi,
    String? foto,
    String? localFoto,
    bool clearLocalFoto = false,
    String? status,
    String? feedback,
    String? pelapor,
    int? userId,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Laporan(
      id: id ?? this.id,
      judul: judul ?? this.judul,
      lokasi: lokasi ?? this.lokasi,
      deskripsi: deskripsi ?? this.deskripsi,
      foto: foto ?? _rawFoto,
      localFoto: clearLocalFoto ? null : (localFoto ?? this.localFoto),
      status: status ?? this.status,
      feedback: feedback ?? this.feedback,
      pelapor: pelapor ?? this.pelapor,
      userId: userId ?? this.userId,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  /// Mengubah objek Laporan menjadi Map untuk tabel reports SQLite
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'judul': judul,
      'lokasi': lokasi,
      'deskripsi': deskripsi,
      'foto': _rawFoto,
      'local_foto': localFoto,
      'status': status,
      'feedback': feedback,
      'pelapor': pelapor,
      'user_id': userId,
      'created_at': createdAt?.toIso8601String(),
      'updated_at': updatedAt?.toIso8601String(),
      'synced_at': DateTime.now().toIso8601String(),
    };
  }

  /// Mengubah baris tabel reports SQLite menjadi objek Laporan
  factory Laporan.fromMap(Map<String, dynamic> map) {
    return Laporan(
      id: _parseInt(map['id']),
      judul: map['judul']?.toString() ?? '',
      lokasi: map['lokasi']?.toString() ?? '',
      deskripsi: map['deskripsi']?.toString() ?? '',
      foto: map['foto']?.toString(),
      localFoto: map['local_foto']?.toString(),
      status: map['status']?.toString(),
      feedback: map['feedback']?.toString(),
      pelapor: map['pelapor']?.toString(),
      userId: _parseInt(map['user_id']),
      createdAt: map['created_at'] != null
          ? DateTime.tryParse(map['created_at'].toString())
          : null,
      updatedAt: map['updated_at'] != null
          ? DateTime.tryParse(map['updated_at'].toString())
          : null,
    );
  }
}
