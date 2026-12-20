import '../config/api_config.dart';

/// Traffic Update (Laporan Kemacetan) model
class TrafficUpdate {
  final int? id;
  final String location;
  final String status; // 'lancar', 'padat', 'macet'
  final String? description;
  final String? _rawImage; // Raw path from API
  final String? localImage; // Cached local file path for offline mode
  final int? userId;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  TrafficUpdate({
    this.id,
    required this.location,
    required this.status,
    this.description,
    String? image,
    this.localImage,
    this.userId,
    this.createdAt,
    this.updatedAt,
  }) : _rawImage = image;

  /// Get the full image URL based on current server configuration
  String? get image {
    if (_rawImage == null || _rawImage.isEmpty) return null;
    
    // If it's already a full URL, return as-is
    if (_rawImage.startsWith('http://') || _rawImage.startsWith('https://')) {
      return _rawImage;
    }
    
    // Use ApiConfig helper to construct the correct URL
    return ApiConfig.getImageUrl(_rawImage);
  }
  
  /// Get raw image path (for internal use)
  String? get rawImage => _rawImage;

  /// True jika info lalu lintas memiliki URL gambar atau file cache lokal.
  bool get hasImage =>
      (image != null && image!.isNotEmpty) ||
      (localImage != null && localImage!.isNotEmpty);

  TrafficUpdate copyWith({
    int? id,
    String? location,
    String? status,
    String? description,
    String? image,
    String? localImage,
    bool clearLocalImage = false,
    int? userId,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return TrafficUpdate(
      id: id ?? this.id,
      location: location ?? this.location,
      status: status ?? this.status,
      description: description ?? this.description,
      image: image ?? _rawImage,
      localImage: clearLocalImage ? null : (localImage ?? this.localImage),
      userId: userId ?? this.userId,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  /// Safe int parsing
  static int? _parseInt(dynamic value) {
    if (value == null) return null;
    if (value is int) return value;
    if (value is String) return int.tryParse(value);
    return null;
  }

  factory TrafficUpdate.fromJson(Map<String, dynamic> json) {
    // Get raw image path based on server type
    String? rawImagePath;
    
    if (ApiConfig.isProductionServer()) {
      // Production: use 'image' field (raw path) and construct URL ourselves
      rawImagePath = json['image']?.toString();
    } else {
      // Local: try image_url first (full URL from accessor), fallback to image
      rawImagePath = json['image_url']?.toString() ?? json['image']?.toString();
    }
    
    return TrafficUpdate(
      id: _parseInt(json['id']),
      location: json['location']?.toString() ?? '',
      status: json['status']?.toString() ?? 'lancar',
      description: json['description']?.toString(),
      image: rawImagePath,
      userId: _parseInt(json['user_id']),
      createdAt: json['created_at'] != null 
          ? DateTime.tryParse(json['created_at'].toString()) 
          : null,
      updatedAt: json['updated_at'] != null 
          ? DateTime.tryParse(json['updated_at'].toString()) 
          : null,
    );
  }

  /// Get display status in Indonesian
  String get displayStatus {
    switch (status) {
      case 'lancar':
        return 'Lancar';
      case 'padat':
        return 'Padat';
      case 'macet':
        return 'Macet';
      default:
        return status;
    }
  }

  /// Get relative time string
  String get timeAgo {
    if (createdAt == null) return '';
    final diff = DateTime.now().difference(createdAt!);
    if (diff.inMinutes < 1) return 'Baru saja';
    if (diff.inMinutes < 60) return '${diff.inMinutes} menit lalu';
    if (diff.inHours < 24) return '${diff.inHours} jam lalu';
    return '${diff.inDays} hari lalu';
  }

  /// Mengubah objek TrafficUpdate menjadi Map untuk tabel traffic_updates SQLite
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'location': location,
      'status': status,
      'description': description,
      'image': _rawImage,
      'local_image': localImage,
      'user_id': userId,
      'created_at': createdAt?.toIso8601String(),
      'updated_at': updatedAt?.toIso8601String(),
      'synced_at': DateTime.now().toIso8601String(),
    };
  }

  /// Mengubah baris tabel traffic_updates SQLite menjadi objek TrafficUpdate
  factory TrafficUpdate.fromMap(Map<String, dynamic> map) {
    return TrafficUpdate(
      id: _parseInt(map['id']),
      location: map['location']?.toString() ?? '',
      status: map['status']?.toString() ?? 'lancar',
      description: map['description']?.toString(),
      image: map['image']?.toString(),
      localImage: map['local_image']?.toString(),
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
