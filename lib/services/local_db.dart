import 'dart:convert';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import '../models/gate.dart';
import '../models/laporan.dart';
import '../models/lost_found.dart';
import '../models/traffic_update.dart';
import '../models/user.dart';

/// Database lokal SQLite untuk Tel-U Control (offline-first cache & session).
/// Memiliki fallback in-memory otomatis saat berjalan di unit/widget test tanpa plugin SQLite.
class LocalDb {
  LocalDb._({bool forceMemory = false}) : _useMemory = forceMemory;

  static final LocalDb instance = LocalDb._();

  /// Membuat instance database di memori untuk pengujian unit/widget terisolasi.
  factory LocalDb.inMemory() => LocalDb._(forceMemory: true);

  Database? _db;
  bool _useMemory;

  // Penyimpanan fallback di memori (aktif di test atau bila plugin SQLite tidak tersedia).
  String? _memToken;
  User? _memUser;
  final Map<String, String> _memSettings = {};
  final Map<int, Laporan> _memReports = {};
  final Map<int, LostFound> _memLostFound = {};
  final Map<int, Gate> _memGates = {};
  final Map<int, TrafficUpdate> _memTraffic = {};

  Future<Database?> get _databaseOrNull async {
    if (_useMemory) return null;
    if (_db != null) return _db;
    try {
      _db = await _open();
      return _db;
    } catch (_) {
      _useMemory = true;
      return null;
    }
  }

  Future<Database> _open() async {
    final dbPath = join(await getDatabasesPath(), 'telu_control.db');
    return openDatabase(
      dbPath,
      version: 2,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE session (
            id INTEGER PRIMARY KEY,
            token TEXT NOT NULL,
            user_id INTEGER NOT NULL,
            name TEXT NOT NULL,
            email TEXT NOT NULL,
            foto TEXT,
            role TEXT,
            sub_role TEXT,
            phone TEXT,
            nim_nip TEXT,
            created_at TEXT,
            login_at TEXT NOT NULL
          )
        ''');

        await db.execute('''
          CREATE TABLE settings (
            key TEXT PRIMARY KEY,
            value TEXT NOT NULL
          )
        ''');

        await db.execute('''
          CREATE TABLE reports (
            id INTEGER PRIMARY KEY,
            judul TEXT NOT NULL,
            lokasi TEXT NOT NULL,
            deskripsi TEXT NOT NULL,
            foto TEXT,
            local_foto TEXT,
            status TEXT,
            feedback TEXT,
            pelapor TEXT,
            user_id INTEGER,
            created_at TEXT,
            updated_at TEXT,
            synced_at TEXT NOT NULL
          )
        ''');

        await db.execute('''
          CREATE TABLE lost_found (
            id INTEGER PRIMARY KEY,
            jenis TEXT NOT NULL,
            nama_barang TEXT NOT NULL,
            lokasi_ditemukan TEXT NOT NULL,
            deskripsi TEXT NOT NULL,
            foto TEXT,
            local_foto TEXT,
            status TEXT,
            user_id INTEGER,
            linked_lost_id INTEGER,
            created_at TEXT,
            updated_at TEXT,
            synced_at TEXT NOT NULL
          )
        ''');

        await db.execute('''
          CREATE TABLE gates (
            id INTEGER PRIMARY KEY,
            nama_gerbang TEXT NOT NULL,
            status TEXT NOT NULL,
            traffic_status TEXT,
            cctv_url TEXT,
            created_at TEXT,
            updated_at TEXT,
            synced_at TEXT NOT NULL
          )
        ''');

        await db.execute('''
          CREATE TABLE traffic_updates (
            id INTEGER PRIMARY KEY,
            location TEXT NOT NULL,
            status TEXT NOT NULL,
            description TEXT,
            image TEXT,
            local_image TEXT,
            user_id INTEGER,
            created_at TEXT,
            updated_at TEXT,
            synced_at TEXT NOT NULL
          )
        ''');
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await _safeAddColumn(db, 'reports', 'local_foto TEXT');
          await _safeAddColumn(db, 'lost_found', 'local_foto TEXT');
          await _safeAddColumn(db, 'traffic_updates', 'local_image TEXT');
        }
      },
    );
  }

  Future<void> _safeAddColumn(
    Database db,
    String table,
    String columnDef,
  ) async {
    try {
      await db.execute('ALTER TABLE $table ADD COLUMN $columnDef');
    } catch (_) {
      // Abaikan jika kolom sudah tersedia dari upgrade parsial sebelumnya.
    }
  }

  // --------------------------------------------------------------------------
  // 1. SESI LOGIN (tabel session)
  // --------------------------------------------------------------------------

  Future<void> saveSession(String token, User user) async {
    _memToken = token;
    _memUser = user;
    final db = await _databaseOrNull;
    if (db == null) return;

    await db.insert(
      'session',
      {
        'id': 1,
        'token': token,
        ...user.toMap(),
        'login_at': DateTime.now().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<String?> getToken() async {
    final db = await _databaseOrNull;
    if (db == null) return _memToken;

    final rows = await db.query('session', where: 'id = 1');
    if (rows.isEmpty) return _memToken;
    return rows.first['token'] as String?;
  }

  Future<User?> getSessionUser() async {
    final db = await _databaseOrNull;
    if (db == null) return _memUser;

    final rows = await db.query('session', where: 'id = 1');
    if (rows.isEmpty) return _memUser;
    return User.fromMap(rows.first);
  }

  Future<void> updateSessionUser(User user) async {
    _memUser = user;
    final db = await _databaseOrNull;
    if (db == null) return;

    final existingToken = await getToken();
    if (existingToken == null) return;

    await db.update('session', user.toMap(), where: 'id = 1');
  }

  Future<void> clearSession() async {
    _memToken = null;
    _memUser = null;
    final db = await _databaseOrNull;
    if (db == null) return;

    await db.delete('session');
  }

  // --------------------------------------------------------------------------
  // 2. PENGATURAN & METADATA SINKRONISASI (tabel settings)
  // --------------------------------------------------------------------------

  Future<String?> getSetting(String key) async {
    final db = await _databaseOrNull;
    if (db == null) return _memSettings[key];

    final rows = await db.query('settings', where: 'key = ?', whereArgs: [key]);
    return rows.isEmpty ? null : rows.first['value'] as String?;
  }

  Future<void> saveSetting(String key, String value) async {
    _memSettings[key] = value;
    final db = await _databaseOrNull;
    if (db == null) return;

    await db.insert(
      'settings',
      {'key': key, 'value': value},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteSetting(String key) async {
    _memSettings.remove(key);
    final db = await _databaseOrNull;
    if (db == null) return;

    await db.delete('settings', where: 'key = ?', whereArgs: [key]);
  }

  Future<DateTime?> getLastSync([String key = 'last_sync']) async {
    final value = await getSetting(key);
    return value == null ? null : DateTime.tryParse(value);
  }

  Future<void> saveLastSync(DateTime time, [String key = 'last_sync']) {
    return saveSetting(key, time.toIso8601String());
  }

  Future<Map<String, dynamic>> getJsonSetting(String key) async {
    final raw = await getSetting(key);
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) return decoded;
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
    } catch (_) {
      // Ignore corrupt summary json
    }
    return {};
  }

  Future<void> saveJsonSetting(String key, Map<String, dynamic> map) {
    return saveSetting(key, jsonEncode(map));
  }

  // --------------------------------------------------------------------------
  // 3. CACHE LAPORAN KERUSAKAN (tabel reports)
  // --------------------------------------------------------------------------

  Future<void> replaceReports(List<Laporan> reports) async {
    _memReports
      ..clear()
      ..addEntries(
        reports.where((r) => r.id != null).map((r) => MapEntry(r.id!, r)),
      );

    final db = await _databaseOrNull;
    if (db == null) return;

    await db.transaction((txn) async {
      await txn.delete('reports');
      final batch = txn.batch();
      for (final report in reports) {
        if (report.id != null) {
          batch.insert('reports', report.toMap());
        }
      }
      await batch.commit(noResult: true);
    });
  }

  Future<void> saveReport(Laporan report) async {
    if (report.id == null) return;
    _memReports[report.id!] = report;

    final db = await _databaseOrNull;
    if (db == null) return;

    await db.insert(
      'reports',
      report.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<Laporan>> getReports() async {
    final db = await _databaseOrNull;
    if (db == null) {
      final list = _memReports.values.toList()
        ..sort((a, b) => (b.createdAt ?? DateTime(0))
            .compareTo(a.createdAt ?? DateTime(0)));
      return list;
    }

    final rows = await db.query('reports', orderBy: 'created_at DESC');
    return rows.map(Laporan.fromMap).toList();
  }

  Future<Laporan?> getReport(int id) async {
    final db = await _databaseOrNull;
    if (db == null) return _memReports[id];

    final rows = await db.query('reports', where: 'id = ?', whereArgs: [id]);
    return rows.isEmpty ? null : Laporan.fromMap(rows.first);
  }

  Future<void> deleteReport(int id) async {
    _memReports.remove(id);
    final db = await _databaseOrNull;
    if (db == null) return;

    await db.delete('reports', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> clearReports() async {
    _memReports.clear();
    final db = await _databaseOrNull;
    if (db == null) return;
    await db.delete('reports');
  }

  // --------------------------------------------------------------------------
  // 4. CACHE LOST & FOUND (tabel lost_found)
  // --------------------------------------------------------------------------

  Future<void> replaceLostFound(List<LostFound> items) async {
    _memLostFound
      ..clear()
      ..addEntries(
        items.where((i) => i.id != null).map((i) => MapEntry(i.id!, i)),
      );

    final db = await _databaseOrNull;
    if (db == null) return;

    await db.transaction((txn) async {
      await txn.delete('lost_found');
      final batch = txn.batch();
      for (final item in items) {
        if (item.id != null) {
          batch.insert('lost_found', item.toMap());
        }
      }
      await batch.commit(noResult: true);
    });
  }

  Future<void> saveLostFound(LostFound item) async {
    if (item.id == null) return;
    _memLostFound[item.id!] = item;

    final db = await _databaseOrNull;
    if (db == null) return;

    await db.insert(
      'lost_found',
      item.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<LostFound>> getLostFoundItems() async {
    final db = await _databaseOrNull;
    if (db == null) {
      final list = _memLostFound.values.toList()
        ..sort((a, b) => (b.createdAt ?? DateTime(0))
            .compareTo(a.createdAt ?? DateTime(0)));
      return list;
    }

    final rows = await db.query('lost_found', orderBy: 'created_at DESC');
    return rows.map(LostFound.fromMap).toList();
  }

  Future<LostFound?> getLostFoundItem(int id) async {
    final db = await _databaseOrNull;
    if (db == null) return _memLostFound[id];

    final rows = await db.query('lost_found', where: 'id = ?', whereArgs: [id]);
    return rows.isEmpty ? null : LostFound.fromMap(rows.first);
  }

  Future<void> deleteLostFound(int id) async {
    _memLostFound.remove(id);
    final db = await _databaseOrNull;
    if (db == null) return;

    await db.delete('lost_found', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> clearLostFound() async {
    _memLostFound.clear();
    final db = await _databaseOrNull;
    if (db == null) return;
    await db.delete('lost_found');
  }

  // --------------------------------------------------------------------------
  // 5. CACHE GATES & TRAFFIC UPDATES (tabel gates & traffic_updates)
  // --------------------------------------------------------------------------

  Future<void> replaceGates(
    List<Gate> gates,
    Map<String, dynamic> summary,
  ) async {
    _memGates
      ..clear()
      ..addEntries(
        gates.asMap().entries.map(
              (entry) => MapEntry(entry.value.id ?? -(entry.key + 1), entry.value),
            ),
      );
    await saveJsonSetting('gate_summary', summary);

    final db = await _databaseOrNull;
    if (db == null) return;

    await db.transaction((txn) async {
      await txn.delete('gates');
      final batch = txn.batch();
      for (var i = 0; i < gates.length; i++) {
        final gate = gates[i];
        final map = gate.toMap();
        map['id'] ??= -(i + 1);
        batch.insert('gates', map);
      }
      await batch.commit(noResult: true);
    });
  }

  Future<List<Gate>> getGates() async {
    final db = await _databaseOrNull;
    if (db == null) return _memGates.values.toList();

    final rows = await db.query('gates', orderBy: 'id ASC');
    return rows.map(Gate.fromMap).toList();
  }

  Future<Map<String, dynamic>> getGateSummary() => getJsonSetting('gate_summary');

  Future<void> replaceTrafficUpdates(
    List<TrafficUpdate> updates,
    Map<String, dynamic> summary,
  ) async {
    _memTraffic
      ..clear()
      ..addEntries(
        updates.asMap().entries.map(
              (entry) => MapEntry(entry.value.id ?? -(entry.key + 1), entry.value),
            ),
      );
    await saveJsonSetting('traffic_summary', summary);

    final db = await _databaseOrNull;
    if (db == null) return;

    await db.transaction((txn) async {
      await txn.delete('traffic_updates');
      final batch = txn.batch();
      for (var i = 0; i < updates.length; i++) {
        final update = updates[i];
        final map = update.toMap();
        map['id'] ??= -(i + 1);
        batch.insert('traffic_updates', map);
      }
      await batch.commit(noResult: true);
    });
  }

  Future<void> saveTrafficUpdate(TrafficUpdate update) async {
    if (update.id == null) return;
    _memTraffic[update.id!] = update;

    final db = await _databaseOrNull;
    if (db == null) return;

    await db.insert(
      'traffic_updates',
      update.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<TrafficUpdate>> getTrafficUpdates() async {
    final db = await _databaseOrNull;
    if (db == null) {
      final list = _memTraffic.values.toList()
        ..sort((a, b) => (b.createdAt ?? DateTime(0))
            .compareTo(a.createdAt ?? DateTime(0)));
      return list;
    }

    final rows = await db.query('traffic_updates', orderBy: 'created_at DESC');
    return rows.map(TrafficUpdate.fromMap).toList();
  }

  Future<Map<String, dynamic>> getTrafficSummary() =>
      getJsonSetting('traffic_summary');
}
