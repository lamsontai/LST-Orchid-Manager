import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:uuid/uuid.dart';
import '../core/constants/app_constants.dart';
import '../core/utils/code_generator.dart';
import '../core/utils/formatters.dart';
import '../data/local/database_helper.dart';
import '../data/models/orchid.dart';
import '../data/models/orchid_image.dart';
import '../data/models/care_log.dart';
import '../data/models/cost_transaction.dart';
import '../data/models/propagation_batch.dart';
import '../data/models/pump_config.dart';
import '../data/models/electricity_daily_log.dart';
import '../data/models/supply_item.dart';
import '../data/models/supply_batch.dart';
import '../data/models/supply_usage.dart';
import '../data/remote/google_auth_service.dart';
import '../data/remote/google_drive_service.dart';
import '../data/remote/google_sheets_service.dart';
import '../services/backup_service.dart';
import '../services/cost_engine.dart';
import '../services/image_service.dart';
import '../services/qr_barcode_service.dart';
import '../services/sync_service.dart';

class AppProvider extends ChangeNotifier {
  final DatabaseHelper db = DatabaseHelper.instance;
  final GoogleAuthService authService = GoogleAuthService();
  late final GoogleDriveService driveService;
  late final GoogleSheetsService sheetsService;
  final ImageService imageService = ImageService();
  final QrBarcodeService qrBarcodeService = QrBarcodeService();
  late final SyncService syncService;
  late final BackupService backupService;

  final Uuid _uuid = const Uuid();

  List<Orchid> _orchids = [];
  Map<String, List<OrchidImage>> _imagesByOrchidId = {};
  List<CostTransaction> _costTransactions = [];
  List<PropagationBatch> _propagationBatches = [];
  List<PumpConfig> _pumpConfigs = [];
  List<ElectricityDailyLog> _electricityLogs = [];
  List<SupplyItem> _supplyItems = [];
  List<SupplyBatch> _supplyBatches = [];
  List<SupplyUsage> _supplyUsages = [];
  List<Map<String, dynamic>> _syncHistory = [];

  bool _isLoading = false;
  bool _isSyncing = false;
  String? _lastSyncAt;
  int _pendingSyncCount = 0;
  String? _lastSyncMessage;

  AppProvider() {
    driveService = GoogleDriveService(authService);
    sheetsService = GoogleSheetsService(authService);
    syncService = SyncService(db, driveService, sheetsService, imageService);
    backupService = BackupService(db, driveService);
  }

  List<Orchid> get orchids => _orchids;
  List<CostTransaction> get costTransactions => _costTransactions;
  List<PropagationBatch> get propagationBatches => _propagationBatches;
  List<PumpConfig> get pumpConfigs => _pumpConfigs;
  List<ElectricityDailyLog> get electricityLogs => _electricityLogs;
  List<SupplyItem> get supplyItems => _supplyItems;
  List<SupplyBatch> get supplyBatches => _supplyBatches;
  List<SupplyUsage> get supplyUsages => _supplyUsages;
  List<Map<String, dynamic>> get syncHistory => _syncHistory;

  bool get isLoading => _isLoading;
  bool get isSyncing => _isSyncing;
  String? get lastSyncAt => _lastSyncAt;
  int get pendingSyncCount => _pendingSyncCount;
  String? get lastSyncMessage => _lastSyncMessage;
  GoogleSignInAccount? get currentUser => authService.currentUser;
  bool get isSignedIn => authService.isSignedIn;

  // Thống kê Dashboard
  int get totalOrchids => _orchids.length;
  int get totalVarieties =>
      _orchids.map((o) => o.tenCay.trim().toLowerCase()).where((s) => s.isNotEmpty).toSet().length;
  int get totalPots => _orchids
      .map((o) => '${o.maCay.trim().toUpperCase()}|${o.maChau.trim().toUpperCase()}')
      .toSet()
      .length;
  int get floweringCount => _orchids.where((o) => o.tinhTrang == 'Đang có hoa').length;
  int get growingCount => _orchids.where((o) => o.tinhTrang == 'Đang phát triển').length;
  int get withoutImageCount =>
      _orchids.where((o) => (_imagesByOrchidId[o.recordId] ?? []).isEmpty).length;

  // ================= GỢI Ý TỰ ĐỘNG (AUTOCOMPLETE) =================
  List<String> get prefixSuggestions {
    final used = CodeGenerator.extractAllPrefixes(_orchids.map((o) => o.maCay));
    final merged = <String>{...used, ...AppConstants.defaultPrefixHints.keys};
    return merged.toList()..sort();
  }

  List<String> get existingOrchidCodes {
    final set = _orchids.map((o) => o.maCay.trim().toUpperCase()).where((e) => e.isNotEmpty).toSet();
    final list = set.toList()..sort();
    return list;
  }

  List<String> get existingVarieties {
    final map = <String, String>{};
    for (final o in _orchids) {
      final t = o.tenCay.trim();
      if (t.isNotEmpty) map.putIfAbsent(t.toLowerCase(), () => t);
    }
    return map.values.toList()..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
  }

  List<String> get existingFlowerColors {
    final map = <String, String>{};
    for (final o in _orchids) {
      final c = o.mauHoa.trim();
      if (c.isNotEmpty) map.putIfAbsent(c.toLowerCase(), () => c);
    }
    return map.values.toList()..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
  }

  Orchid? findOrchidById(String? recordId) {
    if (recordId == null || recordId.isEmpty) return null;
    for (final o in _orchids) {
      if (o.recordId == recordId) return o;
    }
    return null;
  }

  Orchid? findFirstByCode(String maCay) {
    final norm = maCay.trim().toUpperCase();
    for (final o in _orchids) {
      if (o.maCay.trim().toUpperCase() == norm) return o;
    }
    return null;
  }

  List<Orchid> childrenOf(String parentRecordId) =>
      _orchids.where((o) => o.parentId == parentRecordId).toList();

  List<Orchid> potsWithSameCode(String maCay, {String? excludeRecordId}) {
    final norm = maCay.trim().toUpperCase();
    return _orchids
        .where((o) => o.maCay.trim().toUpperCase() == norm && o.recordId != excludeRecordId)
        .toList();
  }

  List<OrchidImage> imagesFor(String recordId) => _imagesByOrchidId[recordId] ?? [];

  OrchidImage? avatarFor(Orchid orchid) {
    final imgs = _imagesByOrchidId[orchid.recordId] ?? [];
    if (imgs.isEmpty) return null;
    if (orchid.avatarImageId != null) {
      for (final img in imgs) {
        if (img.imageId == orchid.avatarImageId) return img;
      }
    }
    for (final img in imgs) {
      if (img.isAvatar) return img;
    }
    return imgs.first;
  }

  // ================= TRUY VẤN GIÁ VỐN & KHO =================
  List<CostTransaction> transactionsForOrchid(String recordId) =>
      _costTransactions.where((t) => t.orchidId == recordId && !t.isDeleted).toList();

  OrchidCostSummary costSummaryForOrchid(String recordId, {String? fromDate, String? toDate}) =>
      CostEngine.summarizeTransactions(
        transactionsForOrchid(recordId),
        fromDate: fromDate,
        toDate: toDate,
      );

  double remainingBaseCostForOrchid(String recordId) {
    final txs = transactionsForOrchid(recordId);
    final hasBaseTx = txs.any((t) =>
        !t.isDeleted &&
        (t.txType == AppConstants.txInitialPurchase || t.txType == AppConstants.txParentAllocIn));
    if (!hasBaseTx) {
      final orchid = findOrchidById(recordId);
      if (orchid != null && orchid.giaMua > 0) {
        return orchid.giaMua;
      }
    }
    return CostEngine.calculateRemainingBaseCost(txs);
  }

  /// Đảm bảo cây mẹ có giao dịch giá mua gốc trong sổ cái trước khi trừ phân bổ sang cây con
  Future<void> _ensureParentBaseTxExists(Orchid parent, String now) async {
    final txs = transactionsForOrchid(parent.recordId);
    final hasBaseTx = txs.any((t) =>
        !t.isDeleted &&
        (t.txType == AppConstants.txInitialPurchase || t.txType == AppConstants.txParentAllocIn));
    if (!hasBaseTx && parent.giaMua > 0) {
      final dateStr = (parent.ngaySoHuu != null && parent.ngaySoHuu!.isNotEmpty)
          ? parent.ngaySoHuu!
          : AppFormatters.formatDateIso(DateTime.now());
      await db.upsertCostTransaction(
        CostTransaction(
          txId: 'INIT_${parent.recordId}',
          txDate: dateStr,
          orchidId: parent.recordId,
          maCay: parent.maCay,
          txType: AppConstants.txInitialPurchase,
          amount: parent.giaMua,
          description: 'Tiền mua cây ban đầu',
          refId: parent.recordId,
          createdAt: parent.createdAt.isNotEmpty ? parent.createdAt : now,
          updatedAt: now,
        ),
        enqueueSync: true,
      );
    }
  }

  /// Đồng bộ 1 khoản chi phí ban đầu (Mua cây / Chậu ban đầu / Móc ban đầu) vào sổ cái khi thêm hoặc chỉnh sửa
  Future<void> _syncInitialCostTx({
    required String txId,
    required String txDate,
    required String orchidId,
    required String maCay,
    required String txType,
    required double amount,
    required String description,
    required String now,
  }) async {
    final existingList = _costTransactions.where((t) => t.txId == txId).toList();
    final existing = existingList.isNotEmpty ? existingList.first : null;

    if (amount > 0) {
      await db.upsertCostTransaction(
        CostTransaction(
          txId: txId,
          txDate: txDate,
          orchidId: orchidId,
          maCay: maCay,
          txType: txType,
          amount: amount,
          description: description,
          refId: orchidId,
          isReversed: false,
          reversedByTxId: null,
          createdAt: existing?.createdAt ?? now,
          updatedAt: now,
          version: (existing?.version ?? 0) + 1,
          isDeleted: false,
        ),
        enqueueSync: true,
      );
    } else if (existing != null && !existing.isDeleted) {
      await db.upsertCostTransaction(
        existing.copyWith(
          amount: 0,
          isDeleted: true,
          updatedAt: now,
          version: existing.version + 1,
        ),
        enqueueSync: true,
      );
    }
  }

  List<PropagationBatch> propagationHistoryForParent(String parentId) =>
      _propagationBatches.where((b) => b.parentOrchidId == parentId && !b.isDeleted).toList();

  List<SupplyItem> supplyItemsByCategory(String category) =>
      _supplyItems.where((i) => i.category == category && !i.isDeleted).toList();

  List<SupplyBatch> batchesForSupply(String itemId) =>
      _supplyBatches.where((b) => b.itemId == itemId && !b.isDeleted).toList();

  double stockQuantityForSupply(String itemId) => batchesForSupply(itemId)
      .where((b) => !b.isVoided)
      .fold<double>(0, (sum, b) => sum + b.quantityRemaining);

  double stockValueForCategory(String category) {
    final itemIds = supplyItemsByCategory(category).map((e) => e.itemId).toSet();
    return _supplyBatches
        .where((b) => !b.isDeleted && !b.isVoided && itemIds.contains(b.itemId))
        .fold<double>(0, (sum, b) => sum + b.remainingValue);
  }

  List<SupplyBatch> get expiringOrExpiredBatches => _supplyBatches
      .where((b) => !b.isDeleted && !b.isVoided && b.quantityRemaining > 0 && (b.isExpired || b.isExpiringSoon))
      .toList();

  // ================= KHỞI TẠO & NẠP DỮ LIỆU =================
  Future<void> initialize() async {
    _isLoading = true;
    notifyListeners();
    try {
      await authService.signInSilently();
      await loadLocalData();
      await runDailyElectricityCatchUp();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> loadLocalData() async {
    _orchids = await db.getAllOrchids();
    final allImages = await db.getAllImages();
    final map = <String, List<OrchidImage>>{};
    for (final img in allImages) {
      map.putIfAbsent(img.orchidId, () => []).add(img);
    }
    _imagesByOrchidId = map;
    _costTransactions = await db.getAllCostTransactions();
    _propagationBatches = await db.getAllPropagationBatches();
    _pumpConfigs = await db.getAllPumpConfigs();
    _electricityLogs = await db.getAllElectricityLogs();
    _supplyItems = await db.getAllSupplyItems();
    _supplyBatches = await db.getAllSupplyBatches();
    _supplyUsages = await db.getAllSupplyUsages();

    _lastSyncAt = await db.getMetadata('last_sync_at');
    _pendingSyncCount = await db.getPendingSyncCount();

    final rawHistory = await db.getMetadata('sync_history_json');
    final parsed = <Map<String, dynamic>>[];
    if (rawHistory != null && rawHistory.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawHistory);
        if (decoded is List) {
          for (final item in decoded) {
            if (item is Map<String, dynamic>) parsed.add(item);
          }
        }
      } catch (_) {}
    }
    _syncHistory = parsed;
    notifyListeners();
  }

  // ================= SINH MÃ CÂY / MÃ CHẬU =================
  Future<int> generateNextOrchidNumber({String prefix = AppConstants.defaultOrchidPrefix}) async {
    final all = await db.getAllOrchids(includeDeleted: true);
    return CodeGenerator.generateNextOrchidNumber(all.map((o) => o.maCay), prefix: prefix);
  }

  Future<String> generateNextOrchidCode({String prefix = AppConstants.defaultOrchidPrefix}) async {
    final nextNum = await generateNextOrchidNumber(prefix: prefix);
    return CodeGenerator.formatOrchidCode(prefix, nextNum.toString());
  }

  Future<int> generateNextPotNumber({String? forMaCay}) async {
    final all = await db.getAllOrchids(includeDeleted: true);
    final codes = (forMaCay != null && forMaCay.trim().isNotEmpty)
        ? all.where((o) => o.maCay.toUpperCase() == forMaCay.trim().toUpperCase()).map((o) => o.maChau)
        : all.map((o) => o.maChau);
    return CodeGenerator.generateNextPotNumber(codes);
  }

  Future<String> generateNextPotCode({String? forMaCay}) async {
    final nextNum = await generateNextPotNumber(forMaCay: forMaCay);
    return CodeGenerator.formatPotCode(nextNum.toString());
  }

  Future<bool> isDuplicateCodeAndPot(String maCay, String maChau, {String? excludeRecordId}) {
    return db.existsOrchidPotPair(maCay, maChau, excludeRecordId: excludeRecordId);
  }

  // ================= LƯU CÂY LAN & PHÂN BỔ GIÁ VỐN BAN ĐẦU / NHÂN GIỐNG =================
  Future<void> saveOrchid({
    required Orchid orchid,
    List<OrchidImage> newImages = const [],
    bool isEdit = false,
    bool allocateFromParent = false,
    int propagationChildCount = 1,
  }) async {
    final now = AppFormatters.nowUtcIso();
    final txDate = (orchid.ngaySoHuu != null && orchid.ngaySoHuu!.isNotEmpty)
        ? orchid.ngaySoHuu!
        : AppFormatters.formatDateIso(DateTime.now());

    final previousOrchid = isEdit ? findOrchidById(orchid.recordId) : null;

    String? avatarId = orchid.avatarImageId;
    if (avatarId == null && newImages.isNotEmpty) {
      final avatarImg = newImages.firstWhere((e) => e.isAvatar, orElse: () => newImages.first);
      avatarId = avatarImg.imageId;
    }

    Orchid toSave = orchid.copyWith(
      avatarImageId: avatarId,
      updatedAt: now,
      version: isEdit ? orchid.version + 1 : 1,
    );

    final alreadyAllocated = isEdit &&
        previousOrchid != null &&
        previousOrchid.propagationBatchId != null &&
        previousOrchid.propagationBatchId!.isNotEmpty;

    final shouldAllocateFromParent =
        allocateFromParent && !alreadyAllocated && orchid.parentId != null && orchid.parentId!.isNotEmpty;

    if (shouldAllocateFromParent) {
      final parent = findOrchidById(orchid.parentId);
      if (parent != null) {
        await _ensureParentBaseTxExists(parent, now);
        await _ensureParentBaseTxExists(parent, now);
    final parentRemBefore = remainingBaseCostForOrchid(parent.recordId);
        final count = propagationChildCount < 1 ? 1 : propagationChildCount;
        final alloc = CostEngine.calculatePropagationAllocation(
          parentRemainingBefore: parentRemBefore,
          childCount: count,
        );
        final batchId = _uuid.v4();
        final propDate = orchid.propagationDate ?? txDate;

        await db.upsertPropagationBatch(
          PropagationBatch(
            batchId: batchId,
            parentOrchidId: parent.recordId,
            propagationDate: propDate,
            childCount: count,
            parentCostBefore: alloc.parentRemainingBefore,
            allocatedPerPlant: alloc.allocatedPerChild,
            note: 'Tách $count cây con từ ${parent.maCay} (${parent.maChau})',
            createdAt: now,
            updatedAt: now,
          ),
          enqueueSync: true,
        );

        if (alloc.allocatedPerChild > 0) {
          await db.upsertCostTransaction(
            CostTransaction(
              txId: _uuid.v4(),
              txDate: propDate,
              orchidId: parent.recordId,
              maCay: parent.maCay,
              txType: AppConstants.txParentAllocOut,
              amount: -alloc.allocatedPerChild,
              description: 'Phân bổ 1/${count + 1} giá vốn sang cây con ${toSave.maCay} (${toSave.maChau})',
              refId: batchId,
              createdAt: now,
              updatedAt: now,
            ),
            enqueueSync: true,
          );

          await db.upsertCostTransaction(
            CostTransaction(
              txId: _uuid.v4(),
              txDate: propDate,
              orchidId: toSave.recordId,
              maCay: toSave.maCay,
              txType: AppConstants.txParentAllocIn,
              amount: alloc.allocatedPerChild,
              description: 'Nhận giá vốn phân bổ từ cây mẹ ${parent.maCay} (${parent.maChau})',
              refId: batchId,
              createdAt: now,
              updatedAt: now,
            ),
            enqueueSync: true,
          );
        }

        // Nếu trước đó cây này có tiền mua riêng thì xóa giao dịch mua ban đầu để tránh tính trùng
        await _syncInitialCostTx(
          txId: 'INIT_${toSave.recordId}',
          txDate: txDate,
          orchidId: toSave.recordId,
          maCay: toSave.maCay,
          txType: AppConstants.txInitialPurchase,
          amount: 0,
          description: 'Tiền mua cây ban đầu',
          now: now,
        );

        toSave = toSave.copyWith(
          giaMua: 0,
          allocatedParentCost: alloc.allocatedPerChild,
          propagationDate: propDate,
          propagationBatchId: batchId,
        );
      }
    } else if (!alreadyAllocated) {
      // Đồng bộ tiền mua cây ban đầu (áp dụng cho cả thêm mới và chỉnh sửa)
      await _syncInitialCostTx(
        txId: 'INIT_${toSave.recordId}',
        txDate: txDate,
        orchidId: toSave.recordId,
        maCay: toSave.maCay,
        txType: AppConstants.txInitialPurchase,
        amount: toSave.giaMua,
        description: 'Tiền mua cây ban đầu',
        now: now,
      );
    }

    // Đồng bộ tiền chậu ban đầu & tiền móc treo ban đầu (áp dụng cho cả thêm mới và chỉnh sửa)
    await _syncInitialCostTx(
      txId: 'INITPOT_${toSave.recordId}',
      txDate: txDate,
      orchidId: toSave.recordId,
      maCay: toSave.maCay,
      txType: AppConstants.txInitialPot,
      amount: toSave.initialPotCost,
      description: 'Tiền chậu ban đầu',
      now: now,
    );
    await _syncInitialCostTx(
      txId: 'INITHOOK_${toSave.recordId}',
      txDate: txDate,
      orchidId: toSave.recordId,
      maCay: toSave.maCay,
      txType: AppConstants.txInitialHook,
      amount: toSave.initialHookCost,
      description: 'Tiền móc treo ban đầu',
      now: now,
    );

    await db.upsertOrchid(toSave, enqueueSync: true);

    // Nếu người dùng chỉnh sửa Mã cây -> đồng bộ ma_cay trên toàn bộ ảnh, lịch sử chăm sóc, giao dịch & xuất kho
    if (isEdit && previousOrchid != null && previousOrchid.maCay != toSave.maCay) {
      await db.updateMaCayAcrossRelatedTables(toSave.recordId, toSave.maCay);
    }

    for (final img in newImages) {
      await db.upsertImage(img, enqueueSync: true, needsUpload: true);
    }

    await loadLocalData();
  }

  /// Tách nhanh nhiều cây con cùng 1 đợt từ cây mẹ (bảo toàn 100% tổng giá vốn)
  Future<void> propagateMultipleChildren({
    required Orchid parent,
    required String propagationDate,
    required int childCount,
    required double potCostPerChild,
    required double hookCostPerChild,
    String note = '',
  }) async {
    if (childCount < 1) throw Exception('Số lượng cây con phải từ 1 trở lên.');
    final now = AppFormatters.nowUtcIso();
    await _ensureParentBaseTxExists(parent, now);
    final parentRemBefore = remainingBaseCostForOrchid(parent.recordId);
    final alloc = CostEngine.calculatePropagationAllocation(
      parentRemainingBefore: parentRemBefore,
      childCount: childCount,
    );
    final batchId = _uuid.v4();

    await db.upsertPropagationBatch(
      PropagationBatch(
        batchId: batchId,
        parentOrchidId: parent.recordId,
        propagationDate: propagationDate,
        childCount: childCount,
        parentCostBefore: alloc.parentRemainingBefore,
        allocatedPerPlant: alloc.allocatedPerChild,
        note: note.isEmpty ? 'Tách $childCount cây con từ ${parent.maCay}' : note,
        createdAt: now,
        updatedAt: now,
      ),
      enqueueSync: true,
    );

    if (alloc.totalTransferredOut > 0) {
      await db.upsertCostTransaction(
        CostTransaction(
          txId: _uuid.v4(),
          txDate: propagationDate,
          orchidId: parent.recordId,
          maCay: parent.maCay,
          txType: AppConstants.txParentAllocOut,
          amount: -alloc.totalTransferredOut,
          description: 'Phân bổ giá vốn sang $childCount cây con (đợt ${AppFormatters.formatDateDisplay(propagationDate)})',
          refId: batchId,
          createdAt: now,
          updatedAt: now,
        ),
        enqueueSync: true,
      );
    }

    for (int i = 0; i < childCount; i++) {
      final nextPot = await generateNextPotCode(forMaCay: parent.maCay);
      final recId = _uuid.v4();
      final child = Orchid(
        recordId: recId,
        maCay: parent.maCay,
        tenCay: parent.tenCay,
        maChau: nextPot,
        ngaySoHuu: propagationDate,
        nguonGoc: 'Tách từ cây mẹ ${parent.maCay} (${parent.maChau})',
        giaMua: 0,
        mauHoa: parent.mauHoa,
        viTri: parent.viTri,
        tinhTrang: 'Đang phát triển',
        ghiChu: note,
        qrCodeValue: CodeGenerator.buildUniqueQrValue(parent.maCay, nextPot),
        parentId: parent.recordId,
        initialPotCost: potCostPerChild,
        initialHookCost: hookCostPerChild,
        allocatedParentCost: alloc.allocatedPerChild,
        propagationDate: propagationDate,
        propagationBatchId: batchId,
        createdAt: now,
        updatedAt: now,
      );
      await db.upsertOrchid(child, enqueueSync: true);

      if (alloc.allocatedPerChild > 0) {
        await db.upsertCostTransaction(
          CostTransaction(
            txId: _uuid.v4(),
            txDate: propagationDate,
            orchidId: recId,
            maCay: child.maCay,
            txType: AppConstants.txParentAllocIn,
            amount: alloc.allocatedPerChild,
            description: 'Nhận giá vốn phân bổ từ cây mẹ ${parent.maCay} (${parent.maChau})',
            refId: batchId,
            createdAt: now,
            updatedAt: now,
          ),
          enqueueSync: true,
        );
      }
      if (potCostPerChild > 0) {
        await db.upsertCostTransaction(
          CostTransaction(
            txId: 'INITPOT_$recId',
            txDate: propagationDate,
            orchidId: recId,
            maCay: child.maCay,
            txType: AppConstants.txInitialPot,
            amount: potCostPerChild,
            description: 'Tiền chậu ban đầu (tách cây con)',
            refId: batchId,
            createdAt: now,
            updatedAt: now,
          ),
          enqueueSync: true,
        );
      }
      if (hookCostPerChild > 0) {
        await db.upsertCostTransaction(
          CostTransaction(
            txId: 'INITHOOK_$recId',
            txDate: propagationDate,
            orchidId: recId,
            maCay: child.maCay,
            txType: AppConstants.txInitialHook,
            amount: hookCostPerChild,
            description: 'Tiền móc treo ban đầu (tách cây con)',
            refId: batchId,
            createdAt: now,
            updatedAt: now,
          ),
          enqueueSync: true,
        );
      }
    }

    await loadLocalData();
  }

  // ================= CHI PHÍ PHÁT SINH (THAY CHẬU / THAY MÓC) =================
  Future<void> addIncurredCost({
    required Orchid orchid,
    required String txDate,
    required String txType, // REPLACE_POT | REPLACE_HOOK
    required double amount,
    required String description,
  }) async {
    if (amount <= 0) throw Exception('Số tiền phải lớn hơn 0.');
    final now = AppFormatters.nowUtcIso();
    await db.upsertCostTransaction(
      CostTransaction(
        txId: _uuid.v4(),
        txDate: txDate,
        orchidId: orchid.recordId,
        maCay: orchid.maCay,
        txType: txType,
        amount: amount,
        description: description,
        createdAt: now,
        updatedAt: now,
      ),
      enqueueSync: true,
    );
    await loadLocalData();
  }

  /// Hủy giao dịch bằng cơ chế Giao dịch đảo (không xóa vật lý, tự hoàn kho FIFO nếu là vật tư)
  Future<void> reverseTransaction(CostTransaction tx) async {
    if (tx.isReversed || tx.txType == AppConstants.txReversal) {
      throw Exception('Giao dịch này đã được hủy hoặc là giao dịch đảo.');
    }
    final now = AppFormatters.nowUtcIso();
    final reversalId = _uuid.v4();

    // 1. Đánh dấu giao dịch gốc là đã hủy
    await db.upsertCostTransaction(
      tx.copyWith(
        isReversed: true,
        reversedByTxId: reversalId,
        updatedAt: now,
        version: tx.version + 1,
      ),
      enqueueSync: true,
    );

    // 2. Tạo giao dịch đảo mang giá trị âm tương ứng
    await db.upsertCostTransaction(
      CostTransaction(
        txId: reversalId,
        txDate: AppFormatters.formatDateIso(DateTime.now()),
        orchidId: tx.orchidId,
        maCay: tx.maCay,
        txType: AppConstants.txReversal,
        amount: -tx.amount,
        description: 'Hủy GD [${tx.txType}]: ${tx.description}',
        refId: tx.txId,
        createdAt: now,
        updatedAt: now,
      ),
      enqueueSync: true,
    );

    // 3. Nếu là giao dịch xuất vật tư (Phân bón / Thuốc BVTV) -> hoàn trả tồn kho về đúng lô FIFO
    if ((tx.txType == AppConstants.txFertilizer || tx.txType == AppConstants.txPesticide) &&
        tx.refId != null &&
        tx.refId!.isNotEmpty) {
      final matchingUsages = _supplyUsages.where((u) => u.usageId == tx.refId && !u.isReversed).toList();
      for (final usage in matchingUsages) {
        await db.upsertSupplyUsage(
          usage.copyWith(isReversed: true, updatedAt: now, version: usage.version + 1),
          enqueueSync: true,
        );
        final batchList = _supplyBatches.where((b) => b.batchId == usage.batchId).toList();
        if (batchList.isNotEmpty) {
          final batch = batchList.first;
          await db.upsertSupplyBatch(
            batch.copyWith(
              quantityRemaining: batch.quantityRemaining + usage.quantityUsed,
              updatedAt: now,
              version: batch.version + 1,
            ),
            enqueueSync: true,
          );
        }
      }
    }

    await loadLocalData();
  }

  // ================= QUẢN LÝ ĐIỆN MÁY BƠM & PHÂN BỔ HẰNG NGÀY =================
  Future<void> addPumpConfig({
    required String pumpName,
    required double powerWatts,
    required double minutesPerDay,
    required double unitPriceKwh,
    required String effectiveFrom,
    String note = '',
  }) async {
    final now = AppFormatters.nowUtcIso();
    await db.upsertPumpConfig(
      PumpConfig(
        configId: _uuid.v4(),
        pumpName: pumpName.trim().isEmpty ? 'Máy bơm chính' : pumpName.trim(),
        powerWatts: powerWatts,
        minutesPerDay: minutesPerDay,
        unitPriceKwh: unitPriceKwh,
        effectiveFrom: effectiveFrom,
        note: note,
        createdAt: now,
        updatedAt: now,
      ),
      enqueueSync: true,
    );
    await loadLocalData();
    await runDailyElectricityCatchUp();
  }

  /// Tự động tạo & phân bổ chi phí điện cho các ngày còn thiếu đến hôm nay (chống trùng theo ngày + máy bơm)
  Future<int> runDailyElectricityCatchUp() async {
    if (_pumpConfigs.isEmpty) return 0;
    final activePlants = _orchids.where((o) => o.isActiveForElectricity).toList();
    if (activePlants.isEmpty) return 0;

    final existingLogIds = _electricityLogs.map((l) => l.logId).toSet();
    final pumpNames = _pumpConfigs.map((c) => c.pumpName).toSet();
    final today = DateTime.now();
    final todayOnly = DateTime(today.year, today.month, today.day);
    final now = AppFormatters.nowUtcIso();
    int createdCount = 0;

    for (final pump in pumpNames) {
      final configs = _pumpConfigs.where((c) => c.pumpName == pump && !c.isDeleted).toList()
        ..sort((a, b) => a.effectiveFrom.compareTo(b.effectiveFrom));
      if (configs.isEmpty) continue;

      final firstDate = DateTime.tryParse(configs.first.effectiveFrom);
      if (firstDate == null || firstDate.isAfter(todayOnly)) continue;

      // Giới hạn catch-up tối đa 365 ngày gần nhất để bảo vệ hiệu năng
      final minStart = todayOnly.subtract(const Duration(days: 365));
      var cursor = firstDate.isBefore(minStart) ? minStart : firstDate;

      final safePump = CodeGenerator.safeFileName(pump);

      while (!cursor.isAfter(todayOnly)) {
        final dateStr = AppFormatters.formatDateIso(cursor);
        final logId = 'ELEC_${safePump}_$dateStr';

        if (!existingLogIds.contains(logId)) {
          // Tìm cấu hình có hiệu lực gần nhất <= dateStr (không sửa dữ liệu lịch sử)
          PumpConfig? activeCfg;
          for (final c in configs) {
            if (c.effectiveFrom.compareTo(dateStr) <= 0) {
              activeCfg = c;
            }
          }

          if (activeCfg != null) {
            // Đếm các cây đang hoạt động đã có mặt vào ngày dateStr
            final eligiblePlants = activePlants.where((o) {
              final owned = o.ngaySoHuu;
              if (owned == null || owned.isEmpty) return true;
              return owned.compareTo(dateStr) <= 0;
            }).toList();

            if (eligiblePlants.isNotEmpty) {
              final kwh = CostEngine.calculateDailyKwh(
                powerWatts: activeCfg.powerWatts,
                minutesPerDay: activeCfg.minutesPerDay,
              );
              final totalCost = CostEngine.calculateDailyElectricityCost(
                powerWatts: activeCfg.powerWatts,
                minutesPerDay: activeCfg.minutesPerDay,
                unitPriceKwh: activeCfg.unitPriceKwh,
              );
              final perPlant = CostEngine.calculateElectricityPerPlant(
                dailyTotalCost: totalCost,
                activePlantCount: eligiblePlants.length,
              );

              await db.upsertElectricityLog(
                ElectricityDailyLog(
                  logId: logId,
                  logDate: dateStr,
                  pumpName: pump,
                  configId: activeCfg.configId,
                  kwhConsumed: kwh,
                  totalCost: totalCost,
                  activePlantCount: eligiblePlants.length,
                  costPerPlant: perPlant,
                  createdAt: now,
                  updatedAt: now,
                ),
                enqueueSync: true,
              );

              for (final plant in eligiblePlants) {
                await db.upsertCostTransaction(
                  CostTransaction(
                    txId: '${logId}_${plant.recordId}',
                    txDate: dateStr,
                    orchidId: plant.recordId,
                    maCay: plant.maCay,
                    txType: AppConstants.txElectricity,
                    amount: perPlant,
                    description: 'Điện $pump (${eligiblePlants.length} cây)',
                    refId: logId,
                    createdAt: now,
                    updatedAt: now,
                  ),
                  enqueueSync: true,
                );
              }
              existingLogIds.add(logId);
              createdCount++;
            }
          }
        }
        cursor = cursor.add(const Duration(days: 1));
      }
    }

    if (createdCount > 0) {
      await loadLocalData();
    }
    return createdCount;
  }

  // ================= KHO PHÂN BÓN & THUỐC BVTV (FIFO) =================
  Future<void> addSupplyItem({
    required String itemCode,
    required String itemName,
    required String category,
    String activeIngredient = '',
    String specification = '',
    required String unit,
    String note = '',
  }) async {
    final now = AppFormatters.nowUtcIso();
    await db.upsertSupplyItem(
      SupplyItem(
        itemId: _uuid.v4(),
        itemCode: itemCode.trim().toUpperCase(),
        itemName: itemName.trim(),
        category: category,
        activeIngredient: activeIngredient.trim(),
        specification: specification.trim(),
        unit: unit,
        note: note.trim(),
        createdAt: now,
        updatedAt: now,
      ),
      enqueueSync: true,
    );
    await loadLocalData();
  }

  Future<void> importSupplyBatch({
    required String itemId,
    required String importDate,
    required double quantityIn,
    required double totalPurchasePrice,
    String? expiryDate,
    String supplier = '',
    String note = '',
  }) async {
    if (quantityIn <= 0) throw Exception('Khối lượng nhập phải lớn hơn 0.');
    if (totalPurchasePrice < 0) throw Exception('Giá mua không hợp lệ.');
    final now = AppFormatters.nowUtcIso();
    final unitCost = totalPurchasePrice / quantityIn;
    await db.upsertSupplyBatch(
      SupplyBatch(
        batchId: _uuid.v4(),
        itemId: itemId,
        importDate: importDate,
        quantityIn: quantityIn,
        quantityRemaining: quantityIn,
        totalPurchasePrice: totalPurchasePrice,
        unitCost: unitCost,
        expiryDate: expiryDate,
        supplier: supplier.trim(),
        note: note.trim(),
        createdAt: now,
        updatedAt: now,
      ),
      enqueueSync: true,
    );
    await loadLocalData();
  }

  /// Kiểm tra & hủy lô nhập kho (chặn hủy nếu đã phát sinh giao dịch xuất kho chưa đảo)
  Future<void> voidSupplyBatch(SupplyBatch batch) async {
    final activeUsages = _supplyUsages
        .where((u) => u.batchId == batch.batchId && !u.isReversed && !u.isDeleted)
        .toList();
    if (activeUsages.isNotEmpty) {
      throw Exception(
        'Không thể hủy lô nhập này vì đã có ${activeUsages.length} lượt xuất kho sử dụng. Hãy hủy các giao dịch xuất kho trước.',
      );
    }
    final now = AppFormatters.nowUtcIso();
    await db.upsertSupplyBatch(
      batch.copyWith(
        isVoided: true,
        quantityRemaining: 0,
        updatedAt: now,
        version: batch.version + 1,
      ),
      enqueueSync: true,
    );
    await loadLocalData();
  }

  /// Xuất kho FIFO cho 1 hoặc nhiều cây lan, ghi nhận riêng lượng dùng & chi phí cho từng cây
  Future<void> useSupplyFifoForPlants({
    required SupplyItem item,
    required String usageDate,
    required Map<Orchid, double> quantityByPlant,
    String note = '',
  }) async {
    if (quantityByPlant.isEmpty) throw Exception('Vui lòng chọn ít nhất 1 cây lan.');
    final totalNeeded = quantityByPlant.values.fold<double>(0, (s, q) => s + q);
    if (totalNeeded <= 0) throw Exception('Tổng khối lượng sử dụng phải lớn hơn 0.');

    // Tạo bản sao tạm để chạy kiểm tra đủ tồn kho trước khi ghi DB
    final workingBatches = batchesForSupply(item.itemId)
        .map((b) => b.copyWith())
        .toList();

    // Kiểm tra tổng tồn kho đủ cho toàn bộ đợt xuất
    CostEngine.allocateFifo(itemBatches: workingBatches, quantityNeeded: totalNeeded);

    final now = AppFormatters.nowUtcIso();
    final groupId = _uuid.v4();
    final txType = item.category == AppConstants.categoryPesticide
        ? AppConstants.txPesticide
        : AppConstants.txFertilizer;

    for (final entry in quantityByPlant.entries) {
      final orchid = entry.key;
      final qty = entry.value;
      if (qty <= 0) continue;

      final slices = CostEngine.allocateFifo(itemBatches: workingBatches, quantityNeeded: qty);

      for (final slice in slices) {
        // Trừ dần trên bản sao workingBatches cho cây tiếp theo trong cùng đợt
        final idx = workingBatches.indexWhere((b) => b.batchId == slice.batchId);
        if (idx >= 0) {
          final updatedBatch = workingBatches[idx].copyWith(
            quantityRemaining: workingBatches[idx].quantityRemaining - slice.quantity,
            updatedAt: now,
            version: workingBatches[idx].version + 1,
          );
          workingBatches[idx] = updatedBatch;
          await db.upsertSupplyBatch(updatedBatch, enqueueSync: true);
        }

        final usageId = _uuid.v4();
        await db.upsertSupplyUsage(
          SupplyUsage(
            usageId: usageId,
            usageGroupId: groupId,
            usageDate: usageDate,
            itemId: item.itemId,
            batchId: slice.batchId,
            orchidId: orchid.recordId,
            maCay: orchid.maCay,
            quantityUsed: slice.quantity,
            unitCost: slice.unitCost,
            totalCost: slice.totalCost,
            note: note,
            createdAt: now,
            updatedAt: now,
          ),
          enqueueSync: true,
        );

        await db.upsertCostTransaction(
          CostTransaction(
            txId: _uuid.v4(),
            txDate: usageDate,
            orchidId: orchid.recordId,
            maCay: orchid.maCay,
            txType: txType,
            amount: slice.totalCost,
            description:
                '${item.itemName}: ${AppFormatters.formatQty(slice.quantity)} ${item.unit}'
                '${note.isNotEmpty ? " ($note)" : ""}',
            refId: usageId,
            createdAt: now,
            updatedAt: now,
          ),
          enqueueSync: true,
        );
      }
    }

    await loadLocalData();
  }

  // ================= XÓA CÂY, ẢNH & LỊCH SỬ CHĂM SÓC =================
  Future<void> deleteOrchid(String recordId) async {
    await db.softDeleteOrchid(recordId);
    final imgs = await db.getImagesByOrchid(recordId);
    final now = AppFormatters.nowUtcIso();
    for (final img in imgs) {
      await db.upsertImage(img.copyWith(isDeleted: true, updatedAt: now), enqueueSync: true);
    }
    await loadLocalData();
  }

  Future<OrchidImage> addImageToOrchid({
    required String orchidId,
    required String maCay,
    required File file,
    required String loaiAnh,
    bool makeAvatar = false,
  }) async {
    final now = AppFormatters.nowUtcIso();
    final existing = await db.getImagesByOrchid(orchidId);
    final shouldBeAvatar = makeAvatar || existing.isEmpty;

    final img = OrchidImage(
      imageId: _uuid.v4(),
      orchidId: orchidId,
      maCay: maCay,
      loaiAnh: loaiAnh,
      isAvatar: shouldBeAvatar,
      localPath: file.path,
      capturedAt: now,
      updatedAt: now,
    );

    if (shouldBeAvatar) {
      for (final old in existing) {
        if (old.isAvatar) {
          await db.upsertImage(old.copyWith(isAvatar: false, updatedAt: now), enqueueSync: true);
        }
      }
      final orchid = await db.getOrchidById(orchidId);
      if (orchid != null) {
        await db.upsertOrchid(
          orchid.copyWith(avatarImageId: img.imageId, updatedAt: now, version: orchid.version + 1),
          enqueueSync: true,
        );
      }
    }

    await db.upsertImage(img, enqueueSync: true, needsUpload: true);
    await loadLocalData();
    return img;
  }

  Future<void> setAvatarImage(String orchidId, String imageId) async {
    final now = AppFormatters.nowUtcIso();
    final imgs = await db.getImagesByOrchid(orchidId);
    for (final img in imgs) {
      final isTarget = img.imageId == imageId;
      if (img.isAvatar != isTarget) {
        await db.upsertImage(img.copyWith(isAvatar: isTarget, updatedAt: now), enqueueSync: true);
      }
    }
    final orchid = await db.getOrchidById(orchidId);
    if (orchid != null) {
      await db.upsertOrchid(
        orchid.copyWith(avatarImageId: imageId, updatedAt: now, version: orchid.version + 1),
        enqueueSync: true,
      );
    }
    await loadLocalData();
  }

  Future<void> deleteImage(OrchidImage img) async {
    final now = AppFormatters.nowUtcIso();
    await db.upsertImage(img.copyWith(isDeleted: true, updatedAt: now), enqueueSync: true);
    await loadLocalData();
  }

  Future<List<CareLog>> getCareLogs(String orchidId) => db.getCareLogsByOrchid(orchidId);

  Future<void> addCareLog({
    required String orchidId,
    required String maCay,
    required String ngayThucHien,
    required String loaiSuKien,
    required String noiDung,
  }) async {
    final now = AppFormatters.nowUtcIso();
    await db.upsertCareLog(
      CareLog(
        logId: _uuid.v4(),
        orchidId: orchidId,
        maCay: maCay,
        ngayThucHien: ngayThucHien,
        loaiSuKien: loaiSuKien,
        noiDung: noiDung,
        createdAt: now,
        updatedAt: now,
        version: 1,
      ),
      enqueueSync: true,
    );
    await loadLocalData();
  }

  Future<void> deleteCareLog(CareLog log) async {
    final now = AppFormatters.nowUtcIso();
    await db.upsertCareLog(
      log.copyWith(isDeleted: true, updatedAt: now, version: log.version + 1),
      enqueueSync: true,
    );
    await loadLocalData();
  }

  // ================= GOOGLE AUTH, SYNC & EXCEL =================
  Future<bool> signInGoogle() async {
    try {
      final user = await authService.signIn();
      notifyListeners();
      return user != null;
    } catch (_) {
      return false;
    }
  }

  Future<void> signOutGoogle() async {
    await authService.signOut();
    notifyListeners();
  }

  Future<SyncResult> syncWithGoogleDrive() async {
    if (!isSignedIn) {
      return const SyncResult(
        success: false,
        message: 'Vui lòng đăng nhập tài khoản Google trong mục Cài đặt trước khi đồng bộ.',
      );
    }
    if (_isSyncing) {
      return const SyncResult(success: false, message: 'Đang tiến hành đồng bộ...');
    }

    _isSyncing = true;
    notifyListeners();
    try {
      await runDailyElectricityCatchUp();
      final result = await syncService.syncNow();
      _lastSyncMessage = result.message;
      await loadLocalData();
      return result;
    } finally {
      _isSyncing = false;
      notifyListeners();
    }
  }

  Future<List<Orchid>> lookupByQrCode(String rawCode) async {
    final localMatches = await db.findOrchidsByQrValue(rawCode);
    if (localMatches.isNotEmpty) return localMatches;
    if (isSignedIn) {
      final remoteMatches = await syncService.fetchOrchidsByQrFromDrive(rawCode);
      if (remoteMatches.isNotEmpty) {
        await loadLocalData();
        return remoteMatches;
      }
    }
    return [];
  }

  Future<File> exportExcelBackup({bool uploadToDrive = false}) =>
      backupService.exportToExcel(uploadToDrive: uploadToDrive && isSignedIn);

  Future<File> exportOrchidCostExcel({
    required Orchid orchid,
    String? fromDate,
    String? toDate,
  }) =>
      backupService.exportOrchidCostToExcel(
        orchid: orchid,
        transactions: transactionsForOrchid(orchid.recordId),
        fromDate: fromDate,
        toDate: toDate,
      );
}
