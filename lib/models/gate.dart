/// Gate (Pintu Gerbang) model
class Gate {
  final int? id;
  final String namaGerbang;
  final String status; // 'open' or 'closed'
  final String? trafficStatus; // 'lancar', 'padat', 'macet'
  final String? cctvUrl;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  Gate({
    this.id,
    required this.namaGerbang,
    required this.status,
    this.trafficStatus,
    this.cctvUrl,
    this.createdAt,
    this.updatedAt,
  });

  /// Safe int parsing
  static int? _parseInt(dynamic value) {
    if (value == null) return null;
    if (value is int) return value;
    if (value is String) return int.tryParse(value);
    return null;
  }

  factory Gate.fromJson(Map<String, dynamic> json) {
    return Gate(
      id: _parseInt(json['id']),
      namaGerbang: json['nama_gerbang']?.toString() ?? '',
      status: json['status']?.toString() ?? 'open',
      trafficStatus: json['traffic_status']?.toString(),
      cctvUrl: json['cctv_url']?.toString(),
      createdAt: json['created_at'] != null 
          ? DateTime.tryParse(json['created_at'].toString()) 
          : null,
      updatedAt: json['updated_at'] != null 
          ? DateTime.tryParse(json['updated_at'].toString()) 
          : null,
    );
  }

  /// Get display status (combines open/closed + traffic status)
  String get displayStatus {
    if (status == 'closed') return 'Tutup';
    switch (trafficStatus) {
      case 'lancar':
        return 'Lancar';
      case 'padat':
        return 'Padat';
      case 'macet':
        return 'Macet';
      default:
        return 'Lancar';
    }
  }

  bool get isOpen => status == 'open';
  bool get isClosed => status == 'closed';

  /// Mengubah objek Gate menjadi Map untuk tabel gates SQLite
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'nama_gerbang': namaGerbang,
      'status': status,
      'traffic_status': trafficStatus,
      'cctv_url': cctvUrl,
      'created_at': createdAt?.toIso8601String(),
      'updated_at': updatedAt?.toIso8601String(),
      'synced_at': DateTime.now().toIso8601String(),
    };
  }

  /// Mengubah baris tabel gates SQLite menjadi objek Gate
  factory Gate.fromMap(Map<String, dynamic> map) {
    return Gate(
      id: _parseInt(map['id']),
      namaGerbang: map['nama_gerbang']?.toString() ?? '',
      status: map['status']?.toString() ?? 'open',
      trafficStatus: map['traffic_status']?.toString(),
      cctvUrl: map['cctv_url']?.toString(),
      createdAt: map['created_at'] != null
          ? DateTime.tryParse(map['created_at'].toString())
          : null,
      updatedAt: map['updated_at'] != null
          ? DateTime.tryParse(map['updated_at'].toString())
          : null,
    );
  }
}
