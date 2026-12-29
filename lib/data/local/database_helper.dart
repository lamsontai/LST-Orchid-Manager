import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import '../../core/constants/app_constants.dart';
import '../../core/utils/formatters.dart';
import '../models/orchid.dart';
import '../models/orchid_image.dart';
import '../models/care_log.dart';
import '../models/sync_task.dart';
import '../models/cost_transaction.dart';
import '../models/propagation_batch.dart';
import '../models/pump_config.dart';
import '../models/electricity_daily_log.dart';
import '../models/supply_item.dart';
import '../models/supply_batch.dart';
import '../models/supply_usage.dart';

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
      version: 3,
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
        initial_pot_cost REAL DEFAULT 0,
        initial_hook_cost REAL DEFAULT 0,
        allocated_parent_cost REAL DEFAULT 0,
        propagation_date TEXT,
        propagation_batch_id TEXT,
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

    await _createV3CostTables(db);
    await _createIndexes(db);
  }

  Future<void> _createV3CostTables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS cost_transactions (
        tx_id TEXT PRIMARY KEY,
        tx_date TEXT NOT NULL,
        orchid_id TEXT NOT NULL,
        ma_cay TEXT NOT NULL,
        tx_type TEXT NOT NULL,
        amount REAL NOT NULL,
        description TEXT,
        ref_id TEXT,
        is_reversed INTEGER DEFAULT 0,
        reversed_by_tx_id TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        version INTEGER DEFAULT 1,
        is_deleted INTEGER DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS propagation_batches (
        batch_id TEXT PRIMARY KEY,
        parent_orchid_id TEXT NOT NULL,
        propagation_date TEXT NOT NULL,
        child_count INTEGER NOT NULL,
        parent_cost_before REAL NOT NULL,
        allocated_per_plant REAL NOT NULL,
        note TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        version INTEGER DEFAULT 1,
        is_deleted INTEGER DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS pump_configs (
        config_id TEXT PRIMARY KEY,
        pump_name TEXT NOT NULL,
        power_watts REAL NOT NULL,
        minutes_per_day REAL NOT NULL,
        unit_price_kwh REAL NOT NULL,
        effective_from TEXT NOT NULL,
        note TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        version INTEGER DEFAULT 1,
        is_deleted INTEGER DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS electricity_daily_logs (
        log_id TEXT PRIMARY KEY,
        log_date TEXT NOT NULL,
        pump_name TEXT NOT NULL,
        config_id TEXT NOT NULL,
        kwh_consumed REAL NOT NULL,
        total_cost REAL NOT NULL,
        active_plant_count INTEGER NOT NULL,
        cost_per_plant REAL NOT NULL,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        version INTEGER DEFAULT 1,
        is_deleted INTEGER DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS supply_items (
        item_id TEXT PRIMARY KEY,
        item_code TEXT NOT NULL,
        item_name TEXT NOT NULL,
        category TEXT NOT NULL,
        active_ingredient TEXT,
        specification TEXT,
        unit TEXT NOT NULL,
        note TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        version INTEGER DEFAULT 1,
        is_deleted INTEGER DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS supply_batches (
        batch_id TEXT PRIMARY KEY,
        item_id TEXT NOT NULL,
        import_date TEXT NOT NULL,
        quantity_in REAL NOT NULL,
        quantity_remaining REAL NOT NULL,
        total_purchase_price REAL NOT NULL,
        unit_cost REAL NOT NULL,
        expiry_date TEXT,
        supplier TEXT,
        note TEXT,
        is_voided INTEGER DEFAULT 0,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        version INTEGER DEFAULT 1,
        is_deleted INTEGER DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS supply_usages (
        usage_id TEXT PRIMARY KEY,
        usage_group_id TEXT NOT NULL,
        usage_date TEXT NOT NULL,
        item_id TEXT NOT NULL,
        batch_id TEXT NOT NULL,
        orchid_id TEXT NOT NULL,
        ma_cay TEXT NOT NULL,
        quantity_used REAL NOT NULL,
        unit_cost REAL NOT NULL,
        total_cost REAL NOT NULL,
        note TEXT,
        is_reversed INTEGER DEFAULT 0,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        version INTEGER DEFAULT 1,
        is_deleted INTEGER DEFAULT 0
      )
    ''');
  }

  Future<void> _createIndexes(Database db) async {
    await db.execute('CREATE INDEX IF NOT EXISTS idx_orchids_macay ON orchids(ma_cay)');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_orchids_parent ON orchids(parent_id)');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_orchid_images_oid ON orchid_images(orchid_id)');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_care_logs_oid ON care_logs(orchid_id)');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_cost_tx_oid ON cost_transactions(orchid_id)');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_cost_tx_date ON cost_transactions(tx_date)');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_supply_batches_item ON supply_batches(item_id)');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_supply_usages_batch ON supply_usages(batch_id)');
  }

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

      await db.execute('ALTER TABLE orchid_images ADD COLUMN orchid_id TEXT');
      await db.execute('UPDATE orchid_images SET orchid_id = ma_cay WHERE orchid_id IS NULL');

      await db.execute('ALTER TABLE care_logs ADD COLUMN orchid_id TEXT');
      await db.execute('UPDATE care_logs SET orchid_id = ma_cay WHERE orchid_id IS NULL');
    }

    if (oldVersion < 3) {
      // Bổ sung 5 cột chi phí ban đầu & nhân giống vào bảng orchids hiện có
      await db.execute('ALTER TABLE orchids ADD COLUMN initial_pot_cost REAL DEFAULT 0');
      await db.execute('ALTER TABLE orchids ADD COLUMN initial_hook_cost REAL DEFAULT 0');
      await db.execute('ALTER TABLE orchids ADD COLUMN allocated_parent_cost REAL DEFAULT 0');
      await db.execute('ALTER TABLE orchids ADD COLUMN propagation_date TEXT');
      await db.execute('ALTER TABLE orchids ADD COLUMN propagation_batch_id TEXT');

      await _createV3CostTables(db);
      await _createIndexes(db);

      // Di trú an toàn: tự động tạo giao dịch INITIAL_PURCHASE cho các cây đã có gia_mua > 0 từ bản V1.4
      final existing = await db.query('orchids', where: 'is_deleted = 0 AND gia_mua > 0');
      final now = AppFormatters.nowUtcIso();
      for (final row in existing) {
        final recId = (row['record_id'] ?? '').toString();
        final maCay = (row['ma_cay'] ?? '').toString();
        final giaMua = (row['gia_mua'] is num) ? (row['gia_mua'] as num).toDouble() : 0.0;
        final ngay = (row['ngay_so_huu'] ?? '').toString().trim();
        final txDate = ngay.isNotEmpty ? ngay : AppFormatters.formatDateIso(DateTime.now());
        if (recId.isNotEmpty && giaMua > 0) {
          await db.insert(
            'cost_transactions',
            {
              'tx_id': 'INIT_$recId',
              'tx_date': txDate,
              'orchid_id': recId,
              'ma_cay': maCay,
              'tx_type': AppConstants.txInitialPurchase,
              'amount': giaMua,
              'description': 'Tiền mua cây ban đầu (Di trú từ V1.4)',
              'ref_id': recId,
              'is_reversed': 0,
              'reversed_by_tx_id': null,
              'created_at': (row['created_at'] ?? now).toString(),
              'updated_at': now,
              'version': 1,
              'is_deleted': 0,
            },
            conflictAlgorithm: ConflictAlgorithm.ignore,
          );
        }
      }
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
    final maps = await db.query('orchids', where: 'record_id = ?', whereArgs: [recordId], limit: 1);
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

  Future<bool> existsOrchidPotPair(String maCay, String maChau, {String? excludeRecordId}) async {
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

  Future<List<Orchid>> findOrchidsByQrValue(String rawCode) async {
    final db = await database;
    final normalized = rawCode.trim().toUpperCase();
    final exact = await db.query(
      'orchids',
      where: '(UPPER(qr_code_value) = ? OR UPPER(record_id) = ?) AND is_deleted = 0',
      whereArgs: [normalized, normalized],
    );
    if (exact.isNotEmpty) return exact.map((m) => Orchid.fromMap(m)).toList();
    return getOrchidsByCode(normalized);
  }

  Future<void> upsertOrchid(Orchid orchid, {bool enqueueSync = true}) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.insert('orchids', orchid.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
      if (enqueueSync) {
        await _enqueueInTxn(txn, 'orchid', orchid.recordId, orchid.isDeleted ? 'DELETE' : 'UPSERT');
      }
    });
  }


  /// Đồng bộ lại cột ma_cay trên toàn bộ bảng con khi người dùng chỉnh sửa Mã cây của 1 hồ sơ
  /// đồng thời đưa các bản ghi bị ảnh hưởng vào hàng đợi sync_queue để đồng bộ lên Google Drive
  Future<void> updateMaCayAcrossRelatedTables(String orchidId, String newMaCay) async {
    final db = await database;
    final now = AppFormatters.nowUtcIso();
    await db.transaction((txn) async {
      final imgRows = await txn.query('orchid_images', columns: ['image_id'], where: 'orchid_id = ?', whereArgs: [orchidId]);
      await txn.rawUpdate(
        'UPDATE orchid_images SET ma_cay = ?, updated_at = ? WHERE orchid_id = ?',
        [newMaCay, now, orchidId],
      );
      for (final r in imgRows) {
        await _enqueueInTxn(txn, 'image', r['image_id'].toString(), 'UPSERT');
      }

      final logRows = await txn.query('care_logs', columns: ['log_id'], where: 'orchid_id = ?', whereArgs: [orchidId]);
      await txn.rawUpdate(
        'UPDATE care_logs SET ma_cay = ?, updated_at = ?, version = version + 1 WHERE orchid_id = ?',
        [newMaCay, now, orchidId],
      );
      for (final r in logRows) {
        await _enqueueInTxn(txn, 'care_log', r['log_id'].toString(), 'UPSERT');
      }

      final txRows = await txn.query('cost_transactions', columns: ['tx_id'], where: 'orchid_id = ?', whereArgs: [orchidId]);
      await txn.rawUpdate(
        'UPDATE cost_transactions SET ma_cay = ?, updated_at = ?, version = version + 1 WHERE orchid_id = ?',
        [newMaCay, now, orchidId],
      );
      for (final r in txRows) {
        await _enqueueInTxn(txn, 'cost_tx', r['tx_id'].toString(), 'UPSERT');
      }

      final usageRows = await txn.query('supply_usages', columns: ['usage_id'], where: 'orchid_id = ?', whereArgs: [orchidId]);
      await txn.rawUpdate(
        'UPDATE supply_usages SET ma_cay = ?, updated_at = ?, version = version + 1 WHERE orchid_id = ?',
        [newMaCay, now, orchidId],
      );
      for (final r in usageRows) {
        await _enqueueInTxn(txn, 'supply_usage', r['usage_id'].toString(), 'UPSERT');
      }
    });
  }

  Future<void> softDeleteOrchid(String recordId) async {
    final orchid = await getOrchidById(recordId);
    if (orchid == null) return;
    final now = AppFormatters.nowUtcIso();
    await upsertOrchid(
      orchid.copyWith(isDeleted: true, updatedAt: now, version: orchid.version + 1),
      enqueueSync: true,
    );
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
    final maps = await db.query('orchid_images', where: includeDeleted ? null : 'is_deleted = 0');
    return maps.map((m) => OrchidImage.fromMap(m)).toList();
  }

  Future<void> upsertImage(OrchidImage image, {bool enqueueSync = true, bool needsUpload = false}) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.insert('orchid_images', image.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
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
      await txn.insert('care_logs', log.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
      if (enqueueSync) {
        await _enqueueInTxn(txn, 'care_log', log.logId, log.isDeleted ? 'DELETE' : 'UPSERT');
      }
    });
  }

  // ================= V2.0 COST TRANSACTIONS =================
  Future<List<CostTransaction>> getAllCostTransactions({bool includeDeleted = false}) async {
    final db = await database;
    final maps = await db.query(
      'cost_transactions',
      where: includeDeleted ? null : 'is_deleted = 0',
      orderBy: 'tx_date DESC, created_at DESC',
    );
    return maps.map((m) => CostTransaction.fromMap(m)).toList();
  }

  Future<void> upsertCostTransaction(CostTransaction tx, {bool enqueueSync = true}) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.insert('cost_transactions', tx.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
      if (enqueueSync) {
        await _enqueueInTxn(txn, 'cost_tx', tx.txId, 'UPSERT');
      }
    });
  }

  // ================= V2.0 PROPAGATION BATCHES =================
  Future<List<PropagationBatch>> getAllPropagationBatches({bool includeDeleted = false}) async {
    final db = await database;
    final maps = await db.query(
      'propagation_batches',
      where: includeDeleted ? null : 'is_deleted = 0',
      orderBy: 'propagation_date DESC, created_at DESC',
    );
    return maps.map((m) => PropagationBatch.fromMap(m)).toList();
  }

  Future<void> upsertPropagationBatch(PropagationBatch batch, {bool enqueueSync = true}) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.insert('propagation_batches', batch.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
      if (enqueueSync) {
        await _enqueueInTxn(txn, 'propagation_batch', batch.batchId, 'UPSERT');
      }
    });
  }

  // ================= V2.0 PUMP CONFIGS =================
  Future<List<PumpConfig>> getAllPumpConfigs({bool includeDeleted = false}) async {
    final db = await database;
    final maps = await db.query(
      'pump_configs',
      where: includeDeleted ? null : 'is_deleted = 0',
      orderBy: 'effective_from DESC, created_at DESC',
    );
    return maps.map((m) => PumpConfig.fromMap(m)).toList();
  }

  Future<void> upsertPumpConfig(PumpConfig cfg, {bool enqueueSync = true}) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.insert('pump_configs', cfg.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
      if (enqueueSync) {
        await _enqueueInTxn(txn, 'pump_config', cfg.configId, 'UPSERT');
      }
    });
  }

  // ================= V2.0 ELECTRICITY DAILY LOGS =================
  Future<List<ElectricityDailyLog>> getAllElectricityLogs({bool includeDeleted = false}) async {
    final db = await database;
    final maps = await db.query(
      'electricity_daily_logs',
      where: includeDeleted ? null : 'is_deleted = 0',
      orderBy: 'log_date DESC, created_at DESC',
    );
    return maps.map((m) => ElectricityDailyLog.fromMap(m)).toList();
  }

  Future<void> upsertElectricityLog(ElectricityDailyLog log, {bool enqueueSync = true}) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.insert('electricity_daily_logs', log.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
      if (enqueueSync) {
        await _enqueueInTxn(txn, 'electricity_log', log.logId, 'UPSERT');
      }
    });
  }

  // ================= V2.0 SUPPLY ITEMS =================
  Future<List<SupplyItem>> getAllSupplyItems({bool includeDeleted = false}) async {
    final db = await database;
    final maps = await db.query(
      'supply_items',
      where: includeDeleted ? null : 'is_deleted = 0',
      orderBy: 'item_name ASC',
    );
    return maps.map((m) => SupplyItem.fromMap(m)).toList();
  }

  Future<void> upsertSupplyItem(SupplyItem item, {bool enqueueSync = true}) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.insert('supply_items', item.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
      if (enqueueSync) {
        await _enqueueInTxn(txn, 'supply_item', item.itemId, 'UPSERT');
      }
    });
  }

  // ================= V2.0 SUPPLY BATCHES =================
  Future<List<SupplyBatch>> getAllSupplyBatches({bool includeDeleted = false}) async {
    final db = await database;
    final maps = await db.query(
      'supply_batches',
      where: includeDeleted ? null : 'is_deleted = 0',
      orderBy: 'import_date ASC, created_at ASC',
    );
    return maps.map((m) => SupplyBatch.fromMap(m)).toList();
  }

  Future<void> upsertSupplyBatch(SupplyBatch batch, {bool enqueueSync = true}) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.insert('supply_batches', batch.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
      if (enqueueSync) {
        await _enqueueInTxn(txn, 'supply_batch', batch.batchId, 'UPSERT');
      }
    });
  }

  // ================= V2.0 SUPPLY USAGES =================
  Future<List<SupplyUsage>> getAllSupplyUsages({bool includeDeleted = false}) async {
    final db = await database;
    final maps = await db.query(
      'supply_usages',
      where: includeDeleted ? null : 'is_deleted = 0',
      orderBy: 'usage_date DESC, created_at DESC',
    );
    return maps.map((m) => SupplyUsage.fromMap(m)).toList();
  }

  Future<void> upsertSupplyUsage(SupplyUsage usage, {bool enqueueSync = true}) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.insert('supply_usages', usage.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
      if (enqueueSync) {
        await _enqueueInTxn(txn, 'supply_usage', usage.usageId, 'UPSERT');
      }
    });
  }

  // ================= SYNC QUEUE & METADATA =================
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

  Future<String?> getMetadata(String key) async {
    final db = await database;
    final maps = await db.query('app_metadata', where: 'meta_key = ?', whereArgs: [key], limit: 1);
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
