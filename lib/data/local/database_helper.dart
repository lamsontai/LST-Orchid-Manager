import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import '../models/orchid.dart';
import '../models/orchid_image.dart';
import '../models/care_log.dart';
import '../models/sync_task.dart';
import '../../core/utils/formatters.dart';

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._internal();
  DatabaseHelper._internal();

  static Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, 'lst_orchid_manager.db');
    return openDatabase(
      path,
      version: 2,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE orchids (
        record_id TEXT PRIMARY KEY,
        ma_cay TEXT NOT NULL,
        ten_cay TEXT NOT NULL,
        ma_chau TEXT NOT NULL,
        avatar_image_id TEXT,
        ngay_so_huu TEXT,
        nguon_goc TEXT,
        gia_mua REAL DEFAULT 0,
        mau_hoa TEXT,
        ngay_no_hoa TEXT,
        vi_tri TEXT,
        tinh_trang TEXT,
        ghi_chu TEXT,
        qr_code_value TEXT NOT NULL,
        parent_id TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        version INTEGER DEFAULT 1,
        is_deleted INTEGER DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE orchid_images (
        image_id TEXT PRIMARY KEY,
        orchid_id TEXT NOT NULL,
        ma_cay TEXT NOT NULL,
        loai_anh TEXT,
        is_avatar INTEGER DEFAULT 0,
        local_path TEXT,
        drive_file_id TEXT,
        drive_web_link TEXT,
        captured_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        is_deleted INTEGER DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE care_logs (
        log_id TEXT PRIMARY KEY,
        orchid_id TEXT NOT NULL,
        ma_cay TEXT NOT NULL,
        ngay_thuc_hien TEXT NOT NULL,
        loai_su_kien TEXT NOT NULL,
        noi_dung TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        version INTEGER DEFAULT 1,
        is_deleted INTEGER DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE sync_queue (
        queue_id INTEGER PRIMARY KEY AUTOINCREMENT,
        entity_type TEXT NOT NULL,
        entity_id TEXT NOT NULL,
        action TEXT NOT NULL,
        retry_count INTEGER DEFAULT 0,
        last_error TEXT,
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE app_metadata (
        meta_key TEXT PRIMARY KEY,
        meta_value TEXT NOT NULL
      )
    ''');

    await _createIndexes(db);
  }

  Future<void> _createIndexes(Database db) async {
    await db.execute('CREATE INDEX IF NOT EXISTS idx_orchids_macay ON orchids(ma_cay)');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_orchids_parent ON orchids(parent_id)');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_orchid_images_oid ON orchid_images(orchid_id)');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_care_logs_oid ON care_logs(orchid_id)');
  }

  /// Nâng cấp an toàn từ V1.0-V1.2 (ma_cay là PK) sang V1.3 (record_id là PK, hỗ trợ nhiều chậu/mã cây & quan hệ cha-con)
  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await db.execute('ALTER TABLE orchids RENAME TO orchids_v1');
      await db.execute('''
        CREATE TABLE orchids (
          record_id TEXT PRIMARY KEY,
          ma_cay TEXT NOT NULL,
          ten_cay TEXT NOT NULL,
          ma_chau TEXT NOT NULL,
          avatar_image_id TEXT,
          ngay_so_huu TEXT,
          nguon_goc TEXT,
          gia_mua REAL DEFAULT 0,
          mau_hoa TEXT,
          ngay_no_hoa TEXT,
          vi_tri TEXT,
          tinh_trang TEXT,
          ghi_chu TEXT,
          qr_code_value TEXT NOT NULL,
          parent_id TEXT,
          created_at TEXT NOT NULL,
          updated_at TEXT NOT NULL,
          version INTEGER DEFAULT 1,
          is_deleted INTEGER DEFAULT 0
        )
      ''');

      await db.execute('''
        INSERT INTO orchids (
          record_id, ma_cay, ten_cay, ma_chau, avatar_image_id, ngay_so_huu,
          nguon_goc, gia_mua, mau_hoa, ngay_no_hoa, vi_tri, tinh_trang,
          ghi_chu, qr_code_value, parent_id, created_at, updated_at, version, is_deleted
        )
        SELECT
          ma_cay, ma_cay, ten_cay, ma_chau, avatar_image_id, ngay_so_huu,
          nguon_goc, gia_mua, mau_hoa, ngay_no_hoa, vi_tri, tinh_trang,
          ghi_chu, qr_code_value, NULL, created_at, updated_at, version, is_deleted
        FROM orchids_v1
      ''');
      await db.execute('DROP TABLE orchids_v1');

      // Bổ sung cột orchid_id cho bảng ảnh và lịch sử chăm sóc
      await db.execute('ALTER TABLE orchid_images ADD COLUMN orchid_id TEXT');
      await db.execute('UPDATE orchid_images SET orchid_id = ma_cay WHERE orchid_id IS NULL');

      await db.execute('ALTER TABLE care_logs ADD COLUMN orchid_id TEXT');
      await db.execute('UPDATE care_logs SET orchid_id = ma_cay WHERE orchid_id IS NULL');

      await _createIndexes(db);
    }
  }

  // ================= ORCHIDS =================
  Future<List<Orchid>> getAllOrchids({bool includeDeleted = false}) async {
    final db = await database;
    final maps = await db.query(
      'orchids',
      where: includeDeleted ? null : 'is_deleted = 0',
      orderBy: 'updated_at DESC',
    );
    return maps.map((m) => Orchid.fromMap(m)).toList();
  }

  Future<Orchid?> getOrchidById(String recordId) async {
    final db = await database;
    final maps = await db.query(
      'orchids',
      where: 'record_id = ?',
      whereArgs: [recordId],
      limit: 1,
    );
    if (maps.isEmpty) return null;
    return Orchid.fromMap(maps.first);
  }

  Future<List<Orchid>> getOrchidsByCode(String maCay) async {
    final db = await database;
    final maps = await db.query(
      'orchids',
      where: 'UPPER(ma_cay) = ? AND is_deleted = 0',
      whereArgs: [maCay.trim().toUpperCase()],
      orderBy: 'ma_chau ASC',
    );
    return maps.map((m) => Orchid.fromMap(m)).toList();
  }

  /// Kiểm tra trùng cặp (Mã cây, Mã chậu) trong số các cây chưa bị xóa
  Future<bool> existsOrchidPotPair(
    String maCay,
    String maChau, {
    String? excludeRecordId,
  }) async {
    final db = await database;
    final args = <Object>[maCay.trim().toUpperCase(), maChau.trim().toUpperCase()];
    String where = 'UPPER(ma_cay) = ? AND UPPER(ma_chau) = ? AND is_deleted = 0';
    if (excludeRecordId != null && excludeRecordId.isNotEmpty) {
      where += ' AND record_id != ?';
      args.add(excludeRecordId);
    }
    final res = await db.rawQuery('SELECT COUNT(*) as cnt FROM orchids WHERE $where', args);
    return (Sqflite.firstIntValue(res) ?? 0) > 0;
  }

  /// Tìm theo QR/Barcode (hỗ trợ cả định dạng mới MA_CAY/MA_CHAU lẫn mã cũ MA_CAY)
  Future<List<Orchid>> findOrchidsByQrValue(String rawCode) async {
    final db = await database;
    final normalized = rawCode.trim().toUpperCase();

    // 1. Khớp chính xác qr_code_value hoặc record_id
    final exact = await db.query(
      'orchids',
      where: '(UPPER(qr_code_value) = ? OR UPPER(record_id) = ?) AND is_deleted = 0',
      whereArgs: [normalized, normalized],
    );
    if (exact.isNotEmpty) {
      return exact.map((m) => Orchid.fromMap(m)).toList();
    }

    // 2. Khớp theo ma_cay (tương thích QR cũ hoặc tem chỉ in mã cây)
    return getOrchidsByCode(normalized);
  }

  Future<void> upsertOrchid(Orchid orchid, {bool enqueueSync = true}) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.insert(
        'orchids',
        orchid.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      if (enqueueSync) {
        await _enqueueInTxn(txn, 'orchid', orchid.recordId, orchid.isDeleted ? 'DELETE' : 'UPSERT');
      }
    });
  }

  Future<void> softDeleteOrchid(String recordId) async {
    final orchid = await getOrchidById(recordId);
    if (orchid == null) return;
    final now = AppFormatters.nowUtcIso();
    final deleted = orchid.copyWith(
      isDeleted: true,
      updatedAt: now,
      version: orchid.version + 1,
    );
    await upsertOrchid(deleted, enqueueSync: true);
  }

  // ================= IMAGES =================
  Future<List<OrchidImage>> getImagesByOrchid(String orchidId, {bool includeDeleted = false}) async {
    final db = await database;
    final maps = await db.query(
      'orchid_images',
      where: includeDeleted ? 'orchid_id = ?' : 'orchid_id = ? AND is_deleted = 0',
      whereArgs: [orchidId],
      orderBy: 'is_avatar DESC, captured_at DESC',
    );
    return maps.map((m) => OrchidImage.fromMap(m)).toList();
  }

  Future<List<OrchidImage>> getAllImages({bool includeDeleted = false}) async {
    final db = await database;
    final maps = await db.query(
      'orchid_images',
      where: includeDeleted ? null : 'is_deleted = 0',
    );
    return maps.map((m) => OrchidImage.fromMap(m)).toList();
  }

  Future<void> upsertImage(OrchidImage image, {bool enqueueSync = true, bool needsUpload = false}) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.insert(
        'orchid_images',
        image.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      if (enqueueSync) {
        if (needsUpload && (image.driveFileId == null || image.driveFileId!.isEmpty)) {
          await _enqueueInTxn(txn, 'image', image.imageId, 'UPLOAD_IMAGE');
        } else {
          await _enqueueInTxn(txn, 'image', image.imageId, image.isDeleted ? 'DELETE' : 'UPSERT');
        }
      }
    });
  }

  Future<int> countActiveReferencesToDriveFile(String driveFileId) async {
    final db = await database;
    final res = await db.rawQuery(
      'SELECT COUNT(*) as cnt FROM orchid_images WHERE drive_file_id = ? AND is_deleted = 0',
      [driveFileId],
    );
    return Sqflite.firstIntValue(res) ?? 0;
  }

  // ================= CARE LOGS =================
  Future<List<CareLog>> getCareLogsByOrchid(String orchidId, {bool includeDeleted = false}) async {
    final db = await database;
    final maps = await db.query(
      'care_logs',
      where: includeDeleted ? 'orchid_id = ?' : 'orchid_id = ? AND is_deleted = 0',
      whereArgs: [orchidId],
      orderBy: 'ngay_thuc_hien DESC, created_at DESC',
    );
    return maps.map((m) => CareLog.fromMap(m)).toList();
  }

  Future<List<CareLog>> getAllCareLogs({bool includeDeleted = false}) async {
    final db = await database;
    final maps = await db.query(
      'care_logs',
      where: includeDeleted ? null : 'is_deleted = 0',
      orderBy: 'ngay_thuc_hien DESC',
    );
    return maps.map((m) => CareLog.fromMap(m)).toList();
  }

  Future<void> upsertCareLog(CareLog log, {bool enqueueSync = true}) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.insert(
        'care_logs',
        log.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      if (enqueueSync) {
        await _enqueueInTxn(txn, 'care_log', log.logId, log.isDeleted ? 'DELETE' : 'UPSERT');
      }
    });
  }

  // ================= SYNC QUEUE =================
  Future<void> _enqueueInTxn(Transaction txn, String entityType, String entityId, String action) async {
    await txn.delete(
      'sync_queue',
      where: 'entity_type = ? AND entity_id = ? AND action = ?',
      whereArgs: [entityType, entityId, action],
    );
    await txn.insert('sync_queue', {
      'entity_type': entityType,
      'entity_id': entityId,
      'action': action,
      'retry_count': 0,
      'created_at': AppFormatters.nowUtcIso(),
    });
  }

  Future<List<SyncTask>> getPendingSyncTasks() async {
    final db = await database;
    final maps = await db.query('sync_queue', orderBy: 'queue_id ASC');
    return maps.map((m) => SyncTask.fromMap(m)).toList();
  }

  Future<int> getPendingSyncCount() async {
    final db = await database;
    final res = await db.rawQuery('SELECT COUNT(*) as cnt FROM sync_queue');
    return Sqflite.firstIntValue(res) ?? 0;
  }

  Future<void> clearAllSyncTasks() async {
    final db = await database;
    await db.delete('sync_queue');
  }

  // ================= METADATA =================
  Future<String?> getMetadata(String key) async {
    final db = await database;
    final maps = await db.query(
      'app_metadata',
      where: 'meta_key = ?',
      whereArgs: [key],
      limit: 1,
    );
    if (maps.isEmpty) return null;
    return maps.first['meta_value']?.toString();
  }

  Future<void> setMetadata(String key, String value) async {
    final db = await database;
    await db.insert(
      'app_metadata',
      {'meta_key': key, 'meta_value': value},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }
}
