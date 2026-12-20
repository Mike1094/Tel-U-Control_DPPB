import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// Mengelola penyimpanan file gambar lokal di direktori cache aplikasi agar foto
/// laporan tetap dapat dilihat (termasuk zoom) saat aplikasi dibuka offline.
class OfflineImageCacheService {
  OfflineImageCacheService({
    Directory? overrideDir,
    Future<Uint8List?> Function(String url)? downloader,
    Duration timeout = const Duration(seconds: 15),
  })  : _overrideDir = overrideDir,
        _downloader = downloader,
        _timeout = timeout;

  static final OfflineImageCacheService instance = OfflineImageCacheService();

  static const Set<String> _allowedExtensions = {
    '.jpg',
    '.jpeg',
    '.png',
    '.webp',
    '.gif',
  };

  final Directory? _overrideDir;
  final Future<Uint8List?> Function(String url)? _downloader;
  final Duration _timeout;

  Directory? _cachedDir;
  bool _unavailable = false;

  Future<Directory?> _resolveCacheDir() async {
    if (_overrideDir != null) {
      try {
        if (!await _overrideDir.exists()) {
          await _overrideDir.create(recursive: true);
        }
        return _overrideDir;
      } catch (_) {
        return null;
      }
    }

    if (_unavailable) return null;

    if (_cachedDir != null) {
      try {
        if (!await _cachedDir!.exists()) {
          await _cachedDir!.create(recursive: true);
        }
        return _cachedDir;
      } catch (_) {
        return null;
      }
    }

    try {
      final dbDir = await getDatabasesPath();
      final dir = Directory(p.join(dbDir, 'offline_images'));
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
      _cachedDir = dir;
      return dir;
    } catch (_) {
      // Plugin sqflite belum tersedia di environment headless test tanpa overrideDir.
      _unavailable = true;
      return null;
    }
  }

  /// Menghasilkan nama file deterministik untuk sebuah URL gambar.
  String filenameForUrl(String url) {
    final hash = _fnv1a64Hex(url);
    final rawPath = Uri.tryParse(url)?.path ?? '';
    final ext = p.extension(rawPath).toLowerCase();
    final safeExt = _allowedExtensions.contains(ext) ? ext : '.img';
    return 'img_$hash$safeExt';
  }

  String _fnv1a64Hex(String input) {
    var h1 = 0x811c9dc5;
    var h2 = 0x811c9dc5 ^ (input.length & 0xff);
    final units = input.codeUnits;

    for (var i = 0; i < units.length; i++) {
      h1 ^= units[i];
      h1 = (h1 * 0x01000193) & 0xffffffff;

      final rev = units[units.length - 1 - i];
      h2 ^= (rev ^ 0x5a);
      h2 = (h2 * 0x01000193) & 0xffffffff;
    }

    return '${h1.toRadixString(16).padLeft(8, '0')}${h2.toRadixString(16).padLeft(8, '0')}';
  }

  /// Mengembalikan path lokal yang sudah ter-cache untuk [url] jika tersedia di disk.
  Future<String?> resolveExistingCachedPath(
    String? url, {
    String? existingLocalPath,
  }) async {
    if (url == null || url.trim().isEmpty) return null;

    final dir = await _resolveCacheDir();
    if (dir == null) {
      if (existingLocalPath != null && existingLocalPath.isNotEmpty) {
        try {
          if (await File(existingLocalPath).exists()) {
            return existingLocalPath;
          }
        } catch (_) {
          // Ignore file check failure
        }
      }
      return null;
    }

    final expectedPath = p.join(dir.path, filenameForUrl(url));
    try {
      if (existingLocalPath != null && existingLocalPath == expectedPath) {
        final existingFile = File(existingLocalPath);
        if (await existingFile.exists() && await existingFile.length() > 0) {
          return existingLocalPath;
        }
      }

      final expectedFile = File(expectedPath);
      if (await expectedFile.exists() && await expectedFile.length() > 0) {
        return expectedPath;
      }
    } catch (_) {
      return null;
    }

    return null;
  }

  /// Mengunduh dan menyimpan gambar dari [url] ke folder cache lokal, atau mengembalikan
  /// path lokal jika gambar sudah ter-cache sebelumnya.
  Future<String?> cacheImageFromUrl(
    String? url, {
    String? existingLocalPath,
  }) async {
    if (url == null || url.trim().isEmpty) return null;

    try {
      final cachedPath = await resolveExistingCachedPath(
        url,
        existingLocalPath: existingLocalPath,
      );
      if (cachedPath != null) return cachedPath;

      final dir = await _resolveCacheDir();
      if (dir == null) return null;

      final bytes = _downloader != null
          ? await _downloader(url)
          : await _defaultDownload(url);
      if (bytes == null || bytes.isEmpty) return null;

      final file = File(p.join(dir.path, filenameForUrl(url)));
      await file.writeAsBytes(bytes, flush: true);
      return file.path;
    } catch (_) {
      return null;
    }
  }

  Future<Uint8List?> _defaultDownload(String url) async {
    try {
      final response = await http
          .get(
            Uri.parse(url),
            headers: const {'Accept': 'image/*, */*'},
          )
          .timeout(_timeout);

      if (response.statusCode != 200 || response.bodyBytes.isEmpty) {
        return null;
      }

      final contentType =
          (response.headers['content-type'] ?? '').trim().toLowerCase();
      if (contentType.startsWith('text/html') ||
          contentType.startsWith('application/json')) {
        return null;
      }

      return response.bodyBytes;
    } catch (_) {
      return null;
    }
  }

  /// Menyalin foto lokal yang baru diunggah ke folder cache offline agar langsung
  /// tersedia tanpa menunggu unduhan ulang dari server.
  Future<String?> cacheLocalFile(File sourceFile, {String? targetUrl}) async {
    try {
      final dir = await _resolveCacheDir();
      if (dir == null || !await sourceFile.exists()) return null;

      final String filename;
      if (targetUrl != null && targetUrl.trim().isNotEmpty) {
        filename = filenameForUrl(targetUrl);
      } else {
        final ext = p.extension(sourceFile.path).toLowerCase();
        final safeExt = _allowedExtensions.contains(ext) ? ext : '.jpg';
        filename = 'img_local_${DateTime.now().microsecondsSinceEpoch}$safeExt';
      }

      final destPath = p.join(dir.path, filename);
      final srcNorm = p.normalize(sourceFile.absolute.path);
      final dstNorm = p.normalize(File(destPath).absolute.path);
      if (srcNorm == dstNorm) return destPath;

      await sourceFile.copy(destPath);
      return destPath;
    } catch (_) {
      return null;
    }
  }

  /// Menghapus satu file gambar dari folder cache lokal (tidak pernah menghapus file di luar folder cache).
  Future<void> deleteCachedImage(String? localPath) async {
    if (localPath == null || localPath.trim().isEmpty) return;
    try {
      final dir = await _resolveCacheDir();
      if (dir == null) return;

      final dirNorm = p.normalize(dir.absolute.path);
      final targetFile = File(localPath);
      final targetNorm = p.normalize(targetFile.absolute.path);
      if (!p.isWithin(dirNorm, targetNorm)) return;

      if (await targetFile.exists()) {
        await targetFile.delete();
      }
    } catch (_) {
      // Ignore cleanup errors
    }
  }

  /// Menghapus beberapa file gambar sekaligus dari folder cache lokal.
  Future<void> deleteCachedImages(Iterable<String?> paths) async {
    for (final path in paths) {
      await deleteCachedImage(path);
    }
  }

  /// Menghapus seluruh isi folder cache gambar lokal.
  Future<void> clearAll() async {
    try {
      final dir = await _resolveCacheDir();
      if (dir == null || !await dir.exists()) return;
      final entities = await dir.list().toList();
      for (final entity in entities) {
        if (entity is File) {
          await entity.delete();
        }
      }
    } catch (_) {
      // Ignore cleanup errors
    }
  }

  /// Menjalankan tugas asinkron untuk sekumpulan item dengan batas konkurensi tertentu.
  Future<void> runBounded<T>(
    Iterable<T> items,
    Future<void> Function(T item) task, {
    int concurrency = 4,
  }) async {
    final iterator = items.iterator;
    final workerCount = concurrency < 1 ? 1 : concurrency;

    Future<void> worker() async {
      while (iterator.moveNext()) {
        final item = iterator.current;
        try {
          await task(item);
        } catch (_) {
          // Lanjutkan item berikutnya jika satu item gagal diproses.
        }
      }
    }

    await Future.wait(List.generate(workerCount, (_) => worker()));
  }
}
