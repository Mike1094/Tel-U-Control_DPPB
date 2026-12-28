import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../config/api_config.dart';
import 'local_db.dart';

/// Error API terstruktur dengan kode status HTTP (0 = tidak bisa terhubung ke server).
class ApiException implements Exception {
  final String message;
  final int statusCode;

  const ApiException(this.message, this.statusCode);

  @override
  String toString() => message;
}

/// API Service for HTTP requests with authentication
class ApiService {
  static String? _token;

  /// Get stored token (SQLite first, fallback SharedPreferences)
  static Future<String?> getToken() async {
    if (_token != null) return _token;
    final sqliteToken = await LocalDb.instance.getToken();
    if (sqliteToken != null && sqliteToken.isNotEmpty) {
      _token = sqliteToken;
      return _token;
    }
    final prefs = await SharedPreferences.getInstance();
    _token = prefs.getString('auth_token');
    return _token;
  }

  /// Set token
  static Future<void> setToken(String token) async {
    _token = token;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('auth_token', token);
  }

  /// Clear token on logout / 401
  static Future<void> clearToken() async {
    _token = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('auth_token');
    await LocalDb.instance.clearSession();
  }

  /// Get headers with authentication
  static Future<Map<String, String>> _getHeaders({bool withAuth = true}) async {
    final headers = {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };

    if (withAuth) {
      final token = await getToken();
      if (token != null) {
        headers['Authorization'] = 'Bearer $token';
      }
    }

    return headers;
  }

  /// GET request
  static Future<dynamic> get(String endpoint, {bool withAuth = true}) async {
    try {
      final uri = Uri.parse('${ApiConfig.baseUrl}$endpoint');
      final headers = await _getHeaders(withAuth: withAuth);

      final response = await http
          .get(uri, headers: headers)
          .timeout(ApiConfig.timeout);

      return _handleResponse(response);
    } on ApiException {
      rethrow;
    } on SocketException catch (e) {
      throw ApiException('Tidak dapat terhubung ke server: ${e.message}', 0);
    } on TimeoutException {
      throw const ApiException('Koneksi timeout, coba lagi', 0);
    } on HandshakeException catch (e) {
      throw ApiException('SSL Error: ${e.message}', 0);
    } catch (e) {
      throw ApiException('Gagal terhubung: $e', 0);
    }
  }

  /// POST request
  static Future<dynamic> post(
    String endpoint,
    Map<String, dynamic> data, {
    bool withAuth = true,
  }) async {
    try {
      final uri = Uri.parse('${ApiConfig.baseUrl}$endpoint');
      final headers = await _getHeaders(withAuth: withAuth);

      final response = await http
          .post(uri, headers: headers, body: jsonEncode(data))
          .timeout(ApiConfig.timeout);

      return _handleResponse(response);
    } on ApiException {
      rethrow;
    } on SocketException catch (e) {
      throw ApiException('Tidak dapat terhubung ke server: ${e.message}', 0);
    } on TimeoutException {
      throw const ApiException('Koneksi timeout, coba lagi', 0);
    } on HandshakeException catch (e) {
      throw ApiException('SSL Error: ${e.message}', 0);
    } catch (e) {
      throw ApiException('Gagal terhubung: $e', 0);
    }
  }

  /// PUT request
  static Future<dynamic> put(
    String endpoint,
    Map<String, dynamic> data, {
    bool withAuth = true,
  }) async {
    try {
      final uri = Uri.parse('${ApiConfig.baseUrl}$endpoint');
      final headers = await _getHeaders(withAuth: withAuth);

      final response = await http
          .put(uri, headers: headers, body: jsonEncode(data))
          .timeout(ApiConfig.timeout);

      return _handleResponse(response);
    } on ApiException {
      rethrow;
    } on SocketException catch (e) {
      throw ApiException('Tidak dapat terhubung ke server: ${e.message}', 0);
    } on TimeoutException {
      throw const ApiException('Koneksi timeout, coba lagi', 0);
    } on HandshakeException catch (e) {
      throw ApiException('SSL Error: ${e.message}', 0);
    } catch (e) {
      throw ApiException('Gagal terhubung: $e', 0);
    }
  }

  /// PATCH request
  static Future<dynamic> patch(
    String endpoint,
    Map<String, dynamic> data, {
    bool withAuth = true,
  }) async {
    try {
      final uri = Uri.parse('${ApiConfig.baseUrl}$endpoint');
      final headers = await _getHeaders(withAuth: withAuth);

      final response = await http
          .patch(uri, headers: headers, body: jsonEncode(data))
          .timeout(ApiConfig.timeout);

      return _handleResponse(response);
    } on ApiException {
      rethrow;
    } on SocketException catch (e) {
      throw ApiException('Tidak dapat terhubung ke server: ${e.message}', 0);
    } on TimeoutException {
      throw const ApiException('Koneksi timeout, coba lagi', 0);
    } on HandshakeException catch (e) {
      throw ApiException('SSL Error: ${e.message}', 0);
    } catch (e) {
      throw ApiException('Gagal terhubung: $e', 0);
    }
  }

  /// DELETE request
  static Future<dynamic> delete(
    String endpoint, {
    bool withAuth = true,
  }) async {
    try {
      final uri = Uri.parse('${ApiConfig.baseUrl}$endpoint');
      final headers = await _getHeaders(withAuth: withAuth);

      final response = await http
          .delete(uri, headers: headers)
          .timeout(ApiConfig.timeout);

      return _handleResponse(response);
    } on ApiException {
      rethrow;
    } on SocketException catch (e) {
      throw ApiException('Tidak dapat terhubung ke server: ${e.message}', 0);
    } on TimeoutException {
      throw const ApiException('Koneksi timeout, coba lagi', 0);
    } on HandshakeException catch (e) {
      throw ApiException('SSL Error: ${e.message}', 0);
    } catch (e) {
      throw ApiException('Gagal terhubung: $e', 0);
    }
  }

  /// POST with multipart (for file upload)
  static Future<dynamic> postMultipart(
    String endpoint,
    Map<String, String> data, {
    File? file,
    String fileField = 'foto',
  }) async {
    try {
      final uri = Uri.parse('${ApiConfig.baseUrl}$endpoint');
      final token = await getToken();

      final request = http.MultipartRequest('POST', uri);
      request.headers['Accept'] = 'application/json';
      if (token != null) {
        request.headers['Authorization'] = 'Bearer $token';
      }

      request.fields.addAll(data);

      if (file != null) {
        request.files.add(
          await http.MultipartFile.fromPath(fileField, file.path),
        );
      }

      final streamedResponse = await request.send().timeout(ApiConfig.timeout);
      final response = await http.Response.fromStream(streamedResponse);

      return _handleResponse(response);
    } on ApiException {
      rethrow;
    } on SocketException catch (e) {
      throw ApiException('Tidak dapat terhubung ke server: ${e.message}', 0);
    } on TimeoutException {
      throw const ApiException('Koneksi timeout, coba lagi', 0);
    } on HandshakeException catch (e) {
      throw ApiException('SSL Error: ${e.message}', 0);
    } catch (e) {
      throw ApiException('Gagal terhubung: $e', 0);
    }
  }

  /// PUT with multipart using Laravel method spoofing (_method=PUT)
  static Future<dynamic> putMultipart(
    String endpoint,
    Map<String, String> data, {
    File? file,
    String fileField = 'foto',
  }) async {
    return postMultipart(
      endpoint,
      {'_method': 'PUT', ...data},
      file: file,
      fileField: fileField,
    );
  }

  /// Handle HTTP response
  static dynamic _handleResponse(http.Response response) {
    dynamic body;
    try {
      body = response.body.isEmpty ? {} : jsonDecode(response.body);
    } catch (_) {
      final snippet = response.body.length > 100
          ? response.body.substring(0, 100)
          : response.body;
      throw ApiException(
        'Server error: ${response.statusCode} - $snippet',
        response.statusCode,
      );
    }

    if (response.statusCode >= 200 && response.statusCode < 300) {
      return body;
    } else if (response.statusCode == 401) {
      clearToken();
      final msg = body is Map && body['message'] != null
          ? body['message'].toString()
          : 'Sesi telah berakhir, silakan login ulang';
      throw ApiException(
        msg == 'Unauthenticated.'
            ? 'Sesi telah berakhir, silakan login ulang'
            : msg,
        401,
      );
    } else if (response.statusCode == 404) {
      throw const ApiException('API endpoint tidak ditemukan (404)', 404);
    } else if (response.statusCode == 422) {
      final errors = body is Map ? body['errors'] : null;
      if (errors != null && errors is Map && errors.isNotEmpty) {
        final firstError = errors.values.first;
        if (firstError is List && firstError.isNotEmpty) {
          throw ApiException(firstError.first.toString(), 422);
        }
      }
      throw ApiException(
        (body is Map ? body['message'] : null)?.toString() ?? 'Validasi gagal',
        422,
      );
    } else if (response.statusCode == 500) {
      throw ApiException(
        'Server error (500): ${(body is Map ? body['message'] : null) ?? 'Internal server error'}',
        500,
      );
    } else {
      throw ApiException(
        (body is Map ? body['message'] : null)?.toString() ??
            'Error ${response.statusCode}',
        response.statusCode,
      );
    }
  }
}
