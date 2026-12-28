import 'dart:io';
import '../config/api_config.dart';
import '../models/lost_found.dart';
import '../models/lost_found_claim.dart';
import '../models/lost_found_match.dart';
import 'api_service.dart';

/// Payload detail item Lost & Found beserta klaim dan hasil pencocokan ML (jika ada).
class LostFoundDetailPayload {
  final LostFound item;
  final List<LostFoundClaim> claims;
  final LostFoundMatchResult? matching;

  const LostFoundDetailPayload({
    required this.item,
    this.claims = const [],
    this.matching,
  });
}

/// Service for Lost & Found CRUD, Klaim, dan Pencocokan ML operations.
class LostFoundService {
  /// Get all lost & found items
  static Future<List<LostFound>> getAll({
    String? jenis,
    String? status,
    String? search,
  }) async {
    final params = <String, String>{};
    if (jenis != null && jenis.isNotEmpty) params['jenis'] = jenis;
    if (status != null && status.isNotEmpty) params['status'] = status;
    if (search != null && search.isNotEmpty) params['search'] = search;

    final query = params.entries
        .map((e) => '${Uri.encodeQueryComponent(e.key)}=${Uri.encodeQueryComponent(e.value)}')
        .join('&');
    final endpoint =
        query.isEmpty ? ApiConfig.lostFound : '${ApiConfig.lostFound}?$query';

    final response = await ApiService.get(endpoint);

    dynamic rawData = response['data'];
    List<dynamic> dataList;
    if (rawData is Map) {
      dataList = rawData['data'] ?? [];
    } else if (rawData is List) {
      dataList = rawData;
    } else {
      dataList = [];
    }

    return dataList.map((json) => LostFound.fromJson(json)).toList();
  }

  /// Get only lost items (barang hilang)
  static Future<List<LostFound>> getLostItems() async {
    return getAll(jenis: 'hilang');
  }

  /// Get only found items (barang temuan)
  static Future<List<LostFound>> getFoundItems() async {
    return getAll(jenis: 'ditemukan');
  }

  /// Get single item by ID
  static Future<LostFound> getById(int id) async {
    final payload = await getDetailWithExtras(id);
    return payload.item;
  }

  /// Get detail item lengkap dengan riwayat klaim (sesuai hak akses) dan rekomendasi ML.
  static Future<LostFoundDetailPayload> getDetailWithExtras(int id) async {
    final response = await ApiService.get('${ApiConfig.lostFound}/$id');

    final data = response['data'] ?? response;
    final item = LostFound.fromJson(
      Map<String, dynamic>.from(data as Map),
    );
    final claims = item.claims ?? const <LostFoundClaim>[];

    LostFoundMatchResult? matching;
    final matchingRaw = response['matching'];
    if (matchingRaw is Map) {
      matching = LostFoundMatchResult.fromJson(
        Map<String, dynamic>.from(matchingRaw),
      );
    }

    return LostFoundDetailPayload(
      item: item,
      claims: claims,
      matching: matching,
    );
  }

  /// Create new lost/found item
  static Future<LostFound> create(LostFound item, {File? fotoFile}) async {
    final fields = <String, String>{
      'jenis': item.jenis,
      'nama_barang': item.namaBarang,
      'lokasi_ditemukan': item.lokasi,
      'deskripsi': item.deskripsi,
      if (item.linkedLostId != null)
        'linked_lost_id': item.linkedLostId.toString(),
    };

    final response = fotoFile != null
        ? await ApiService.postMultipart(
            ApiConfig.lostFound,
            fields,
            file: fotoFile,
            fileField: 'foto',
          )
        : await ApiService.post(ApiConfig.lostFound, fields);

    final data = response['data'] ?? response;
    return LostFound.fromJson(Map<String, dynamic>.from(data as Map));
  }

  /// Update existing item
  static Future<LostFound> update(
    int id,
    LostFound item, {
    File? fotoFile,
  }) async {
    final fields = <String, String>{
      'jenis': item.jenis,
      'nama_barang': item.namaBarang,
      'lokasi_ditemukan': item.lokasi,
      'deskripsi': item.deskripsi,
    };

    final response = fotoFile != null
        ? await ApiService.putMultipart(
            '${ApiConfig.lostFound}/$id',
            fields,
            file: fotoFile,
            fileField: 'foto',
          )
        : await ApiService.put('${ApiConfig.lostFound}/$id', fields);

    final data = response['data'] ?? response;
    return LostFound.fromJson(Map<String, dynamic>.from(data as Map));
  }

  /// Delete item
  static Future<void> delete(int id) async {
    await ApiService.delete('${ApiConfig.lostFound}/$id');
  }

  /// Konfirmasi pengembalian barang (status -> resolved).
  static Future<LostFound> confirmReturn(int id) async {
    final response = await ApiService.post(
      '${ApiConfig.lostFound}/$id/confirm-return',
      {},
    );
    final data = response['data'] ?? response;
    return LostFound.fromJson(Map<String, dynamic>.from(data as Map));
  }

  /// Ajukan klaim kepemilikan barang (dengan foto bukti opsional).
  static Future<LostFoundClaim> submitClaim(
    int itemId, {
    required String keteranganKlaim,
    required String kontakPengklaim,
    File? fotoBukti,
  }) async {
    final fields = <String, String>{
      'keterangan_klaim': keteranganKlaim,
      'kontak_pengklaim': kontakPengklaim,
    };

    final endpoint = '${ApiConfig.lostFound}/$itemId/claims';
    final response = fotoBukti != null
        ? await ApiService.postMultipart(
            endpoint,
            fields,
            file: fotoBukti,
            fileField: 'foto_bukti',
          )
        : await ApiService.post(endpoint, fields);

    final data = response['data'] ?? response;
    return LostFoundClaim.fromJson(Map<String, dynamic>.from(data as Map));
  }

  /// Verifikasi klaim oleh pelapor, admin, atau satpam (`approve` / `reject`).
  static Future<LostFoundClaim> verifyClaim(
    int claimId, {
    required String action,
    String? catatanVerifikasi,
  }) async {
    final response = await ApiService.patch(
      '${ApiConfig.lostFound}/claims/$claimId/verify',
      {
        'action': action,
        if (catatanVerifikasi != null && catatanVerifikasi.isNotEmpty)
          'catatan_verifikasi': catatanVerifikasi,
      },
    );

    final data = response['data'] ?? response;
    return LostFoundClaim.fromJson(Map<String, dynamic>.from(data as Map));
  }

  /// Ambil daftar rekomendasi kecocokan ML dari endpoint API Laravel.
  static Future<LostFoundMatchResult> getMatches(
    int itemId, {
    bool force = false,
    double? threshold,
  }) async {
    final params = <String>[];
    if (force) params.add('force=1');
    if (threshold != null) params.add('threshold=$threshold');
    final suffix = params.isEmpty ? '' : '?${params.join('&')}';

    final response = await ApiService.get(
      '${ApiConfig.lostFound}/$itemId/matches$suffix',
    );
    final data = response['data'] ?? response;
    return LostFoundMatchResult.fromJson(Map<String, dynamic>.from(data as Map));
  }

  /// Hitung ulang kecocokan ML TF-IDF + Cosine Similarity untuk satu item.
  static Future<LostFoundMatchResult> recalculateMatches(
    int itemId, {
    double? threshold,
  }) async {
    final response = await ApiService.post(
      '${ApiConfig.lostFound}/$itemId/matches/recalculate',
      {
        'threshold': ?threshold,
      },
    );
    final data = response['data'] ?? response;
    return LostFoundMatchResult.fromJson(Map<String, dynamic>.from(data as Map));
  }

  /// Tandai atau batalkan tanda kandidat kecocokan ML ('mark' / 'unmark').
  static Future<Map<String, dynamic>> markCandidate(
    int sourceItemId,
    int candidateItemId, {
    required String action,
  }) async {
    final response = await ApiService.post(
      '${ApiConfig.lostFound}/$sourceItemId/matches/$candidateItemId/mark',
      {'action': action},
    );
    final data = response['data'];
    return data is Map ? Map<String, dynamic>.from(data) : {};
  }
}
