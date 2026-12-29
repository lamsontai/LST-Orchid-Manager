import 'dart:async';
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
  bool _syncRequestedWhileBusy = false;
  Timer? _autoSyncTimer;
  String? _lastSyncAt;
  int _pendingSyncCount = 0;
  String? _lastSyncMessage;

  AppProvider() {
    driveService = GoogleDriveService(authService);
    sheetsService = GoogleSheetsService(authService);
    syncService = SyncService(db, driveService, sheetsService, imageService);
    backupService = BackupService(db, driveService);
  }

  /// Tự động đồng bộ ngầm lên Google Drive sau mỗi thao tác thêm / sửa / xóa (debounce 2 giây)
  /// Đảm bảo dữ liệu trên Google Drive luôn khớp với máy kể cả khi người dùng gỡ và cài lại app.
  void _scheduleAutoSync() {
    if (!isSignedIn) return;
    _autoSyncTimer?.cancel();
    _autoSyncTimer = Timer(const Duration(seconds: 2), () async {
      if (!isSignedIn) return;
      if (_isSyncing) {
        _syncRequestedWhileBusy = true;
        return;
      }
      if (!await syncService.hasInternet()) return;
      await syncWithGoogleDrive();
    });
  }

  @override
  void dispose() {
    _autoSyncTimer?.cancel();
    super.dispose();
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
    final allTxs = await db.getAllCostTransactions(includeDeleted: true);
    final existingList = allTxs.where((t) => t.txId == txId).toList();
    final existing = existingList.isNotEmpty ? existingList.first : null;

    // Dọn mọi giao dịch đảo cũ gắn với txId này để tránh triệt tiêu sai khi người dùng cập nhật lại giá
    final oldReversals = allTxs
        .where((t) => !t.isDeleted && t.txType == AppConstants.txReversal && t.refId == txId)
        .toList();
    for (final rev in oldReversals) {
      await db.upsertCostTransaction(
        rev.copyWith(isDeleted: true, updatedAt: now, version: rev.version + 1),
        enqueueSync: true,
      );
    }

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

  List<PropagationBatch> propagationHistoryForParent(String parentId) => _propagationBatches
      .where((b) => b.parentOrchidId == parentId && !b.isDeleted && b.childCount > 0)
      .toList();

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

  /// Danh sách các cây đang hoạt động tính đến cuối ngày [dateStr] (yyyy-MM-dd)
  List<Orchid> activePlantsAtDate(String dateStr) {
    return _orchids.where((o) {
      if (!o.isActiveForElectricity) return false;
      final owned = o.ngaySoHuu?.trim() ?? '';
      if (owned.isNotEmpty) {
        return owned.compareTo(dateStr) <= 0;
      }
      if (o.createdAt.length >= 10) {
        return o.createdAt.substring(0, 10).compareTo(dateStr) <= 0;
      }
      return true;
    }).toList();
  }

  /// Kiểm tra lô nhập kho đã có giao dịch xuất kho còn hiệu lực hay chưa
  bool hasActiveUsagesForBatch(String batchId) {
    return _supplyUsages.any((u) => u.batchId == batchId && !u.isReversed && !u.isDeleted);
  }

  // ================= KHỞI TẠO & NẠP DỮ LIỆU =================
  Future<void> initialize() async {
    _isLoading = true;
    notifyListeners();
    try {
      await authService.signInSilently();
      await loadLocalData();
      await reconcileAllLinks();
      await runDailyElectricityCatchUp();
      if (isSignedIn) {
        _scheduleAutoSync();
      }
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

  // ================= SINH MÃ CÂY / MÃ CHẬU (CHỈ TÍNH TRÊN DỮ LIỆU ĐANG TỒN TẠI) =================
  Future<int> generateNextOrchidNumber({String prefix = AppConstants.defaultOrchidPrefix}) async {
    final activeOrchids = await db.getAllOrchids(includeDeleted: false);
    return CodeGenerator.generateNextOrchidNumber(activeOrchids.map((o) => o.maCay), prefix: prefix);
  }

  Future<String> generateNextOrchidCode({String prefix = AppConstants.defaultOrchidPrefix}) async {
    final nextNum = await generateNextOrchidNumber(prefix: prefix);
    return CodeGenerator.formatOrchidCode(prefix, nextNum.toString());
  }

  Future<int> generateNextPotNumber({String? forMaCay}) async {
    final activeOrchids = await db.getAllOrchids(includeDeleted: false);
    final codes = (forMaCay != null && forMaCay.trim().isNotEmpty)
        ? activeOrchids.where((o) => o.maCay.toUpperCase() == forMaCay.trim().toUpperCase()).map((o) => o.maChau)
        : activeOrchids.map((o) => o.maChau);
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

    final hasParent = orchid.parentId != null && orchid.parentId!.isNotEmpty;
    final isChildFromParent = allocateFromParent && hasParent;
    final parentChanged = isEdit && previousOrchid != null && previousOrchid.parentId != orchid.parentId;

    if (isChildFromParent) {
      final parent = findOrchidById(orchid.parentId);
      final propDate = orchid.propagationDate ?? txDate;
      String? batchId = parentChanged ? null : toSave.propagationBatchId;

      if (parent != null && (batchId == null || batchId.isEmpty)) {
        batchId = _uuid.v4();
        final parentRemBefore = remainingBaseCostForOrchid(parent.recordId);
        final count = propagationChildCount < 1 ? 1 : propagationChildCount;
        await db.upsertPropagationBatch(
          PropagationBatch(
            batchId: batchId,
            parentOrchidId: parent.recordId,
            propagationDate: propDate,
            childCount: count,
            parentCostBefore: parentRemBefore,
            allocatedPerPlant: 0,
            note: 'Tách $count cây con từ ${parent.maCay} (${parent.maChau}) - Giá vốn cây con 0đ',
            createdAt: now,
            updatedAt: now,
          ),
          enqueueSync: true,
        );
      } else if (batchId != null && batchId.isNotEmpty && previousOrchid?.propagationDate != propDate) {
        // Cập nhật lại ngày tách trên đợt nhân giống nếu đợt này chỉ có 1 cây con hoặc người dùng đổi ngày tách
        final existingBatches = _propagationBatches.where((b) => b.batchId == batchId && !b.isDeleted).toList();
        if (existingBatches.isNotEmpty) {
          final b = existingBatches.first;
          await db.upsertPropagationBatch(
            b.copyWith(
              propagationDate: propDate,
              updatedAt: now,
              version: b.version + 1,
            ),
            enqueueSync: true,
          );
        }
      }

      // Đảm bảo không có giao dịch mua ban đầu cho cây con tách từ cây mẹ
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
        allocatedParentCost: 0,
        propagationDate: propDate,
        propagationBatchId: batchId,
      );
    } else {
      // Không còn là cây con tách từ cây mẹ -> gỡ liên kết propagationBatchId
      toSave = toSave.copyWith(
        clearPropagationBatch: true,
        clearPropagationDate: !hasParent,
        allocatedParentCost: 0,
      );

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

    // Đồng bộ tiền chậu ban đầu & tiền móc treo ban đầu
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

    if (isEdit && previousOrchid != null && previousOrchid.maCay != toSave.maCay) {
      await db.updateMaCayAcrossRelatedTables(toSave.recordId, toSave.maCay);
    }

    for (final img in newImages) {
      await db.upsertImage(img, enqueueSync: true, needsUpload: true);
    }

    await loadLocalData();
    await reconcileAllLinks();
    _scheduleAutoSync();
  }

  /// Tách nhanh nhiều cây con cùng 1 đợt từ cây mẹ (V2.1: giá vốn cây con = 0 đồng, không trừ vốn cây mẹ)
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
    final parentRemBefore = remainingBaseCostForOrchid(parent.recordId);
    final batchId = _uuid.v4();

    await db.upsertPropagationBatch(
      PropagationBatch(
        batchId: batchId,
        parentOrchidId: parent.recordId,
        propagationDate: propagationDate,
        childCount: childCount,
        parentCostBefore: parentRemBefore,
        allocatedPerPlant: 0,
        note: note.isEmpty ? 'Tách $childCount cây con từ ${parent.maCay} (giá vốn 0đ)' : note,
        createdAt: now,
        updatedAt: now,
      ),
      enqueueSync: true,
    );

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
        allocatedParentCost: 0,
        propagationDate: propagationDate,
        propagationBatchId: batchId,
        createdAt: now,
        updatedAt: now,
      );
      await db.upsertOrchid(child, enqueueSync: true);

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
    _scheduleAutoSync();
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
    _scheduleAutoSync();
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

    // 4. Nếu hủy khoản chi phí ban đầu (Mua cây / Chậu ban đầu / Móc ban đầu) -> cập nhật tương ứng về 0 trên hồ sơ cây
    if (tx.txType == AppConstants.txInitialPurchase ||
        tx.txType == AppConstants.txInitialPot ||
        tx.txType == AppConstants.txInitialHook) {
      final orchid = await db.getOrchidById(tx.orchidId);
      if (orchid != null && !orchid.isDeleted) {
        final updated = orchid.copyWith(
          giaMua: tx.txType == AppConstants.txInitialPurchase ? 0 : orchid.giaMua,
          initialPotCost: tx.txType == AppConstants.txInitialPot ? 0 : orchid.initialPotCost,
          initialHookCost: tx.txType == AppConstants.txInitialHook ? 0 : orchid.initialHookCost,
          updatedAt: now,
          version: orchid.version + 1,
        );
        await db.upsertOrchid(updated, enqueueSync: true);
      }
    }

    await loadLocalData();
    _scheduleAutoSync();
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
    _scheduleAutoSync();
  }

  /// Tự động tính & phân bổ chi phí điện đến CUỐI NGÀY HÔM TRƯỚC khi mở ứng dụng trong ngày.
  /// Công thức: Tiền điện 1 cây = Tổng tiền điện ngày / Tổng số cây đang chăm tại cuối ngày tính tiền điện.
  Future<int> runDailyElectricityCatchUp() async {
    if (_pumpConfigs.isEmpty) return 0;

    final existingLogIds = _electricityLogs.map((l) => l.logId).toSet();
    final pumpNames = _pumpConfigs.map((c) => c.pumpName).toSet();
    final today = DateTime.now();
    final todayOnly = DateTime(today.year, today.month, today.day);
    // Chỉ chốt tính tiền điện đến cuối ngày hôm trước
    final lastTargetDate = todayOnly.subtract(const Duration(days: 1));
    final now = AppFormatters.nowUtcIso();
    int createdCount = 0;

    for (final pump in pumpNames) {
      final configs = _pumpConfigs.where((c) => c.pumpName == pump && !c.isDeleted).toList()
        ..sort((a, b) => a.effectiveFrom.compareTo(b.effectiveFrom));
      if (configs.isEmpty) continue;

      final firstDate = DateTime.tryParse(configs.first.effectiveFrom);
      if (firstDate == null || firstDate.isAfter(lastTargetDate)) continue;

      // Giới hạn catch-up tối đa 365 ngày gần nhất để bảo vệ hiệu năng
      final minStart = lastTargetDate.subtract(const Duration(days: 365));
      var cursor = firstDate.isBefore(minStart) ? minStart : firstDate;

      final safePump = CodeGenerator.safeFileName(pump);

      while (!cursor.isAfter(lastTargetDate)) {
        final dateStr = AppFormatters.formatDateIso(cursor);
        final logId = 'ELEC_${safePump}_$dateStr';

        if (!existingLogIds.contains(logId)) {
          PumpConfig? activeCfg;
          for (final c in configs) {
            if (c.effectiveFrom.compareTo(dateStr) <= 0) {
              activeCfg = c;
            }
          }

          if (activeCfg != null) {
            // Lấy tổng số cây đang chăm tại cuối ngày dateStr
            final eligiblePlants = activePlantsAtDate(dateStr);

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
                    description: 'Điện $pump ngày ${AppFormatters.formatDateDisplay(dateStr)} (${eligiblePlants.length} cây)',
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
  Future<String> addSupplyItem({
    required String itemCode,
    required String itemName,
    required String category,
    String activeIngredient = '',
    String specification = '',
    required String unit,
    String note = '',
    double? initialQuantity,
    double? initialTotalPrice,
    String? initialImportDate,
    String? initialExpiryDate,
    String initialSupplier = '',
  }) async {
    final now = AppFormatters.nowUtcIso();
    final itemId = _uuid.v4();
    await db.upsertSupplyItem(
      SupplyItem(
        itemId: itemId,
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

    if (initialQuantity != null && initialQuantity > 0) {
      final totalPrice = initialTotalPrice ?? 0;
      await db.upsertSupplyBatch(
        SupplyBatch(
          batchId: _uuid.v4(),
          itemId: itemId,
          importDate: initialImportDate ?? AppFormatters.formatDateIso(DateTime.now()),
          quantityIn: initialQuantity,
          quantityRemaining: initialQuantity,
          totalPurchasePrice: totalPrice,
          unitCost: totalPrice / initialQuantity,
          expiryDate: initialExpiryDate,
          supplier: initialSupplier.trim(),
          note: 'Nhập kho ban đầu khi tạo mã hàng',
          createdAt: now,
          updatedAt: now,
        ),
        enqueueSync: true,
      );
    }

    await loadLocalData();
    _scheduleAutoSync();
    return itemId;
  }

  /// Chỉnh sửa thông tin mã hàng tồn kho (Phân bón / Thuốc BVTV)
  Future<void> updateSupplyItem({
    required SupplyItem existing,
    required String itemCode,
    required String itemName,
    String activeIngredient = '',
    String specification = '',
    required String unit,
    String note = '',
  }) async {
    final now = AppFormatters.nowUtcIso();
    await db.upsertSupplyItem(
      existing.copyWith(
        itemCode: itemCode.trim().toUpperCase(),
        itemName: itemName.trim(),
        activeIngredient: activeIngredient.trim(),
        specification: specification.trim(),
        unit: unit,
        note: note.trim(),
        updatedAt: now,
        version: existing.version + 1,
      ),
      enqueueSync: true,
    );
    await loadLocalData();
    _scheduleAutoSync();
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
    if (totalPurchasePrice < 0) throw Exception('Tổng thành tiền nhập không hợp lệ.');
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
    _scheduleAutoSync();
  }

  /// Chỉnh sửa thông tin lô nhập kho (nếu chưa có lượt xuất kho thì cho phép sửa cả khối lượng & tổng thành tiền)
  Future<void> updateSupplyBatch({
    required SupplyBatch existing,
    required String importDate,
    required double quantityIn,
    required double totalPurchasePrice,
    String? expiryDate,
    String supplier = '',
    String note = '',
  }) async {
    final hasUsages = hasActiveUsagesForBatch(existing.batchId);
    final now = AppFormatters.nowUtcIso();

    if (hasUsages) {
      // Đã có giao dịch xuất kho -> chỉ cho phép cập nhật thông tin mô tả, giữ nguyên số lượng & đơn giá FIFO
      await db.upsertSupplyBatch(
        existing.copyWith(
          expiryDate: expiryDate,
          clearExpiryDate: expiryDate == null || expiryDate.isEmpty,
          supplier: supplier.trim(),
          note: note.trim(),
          updatedAt: now,
          version: existing.version + 1,
        ),
        enqueueSync: true,
      );
    } else {
      if (quantityIn <= 0) throw Exception('Khối lượng nhập phải lớn hơn 0.');
      if (totalPurchasePrice < 0) throw Exception('Tổng thành tiền không hợp lệ.');
      final unitCost = totalPurchasePrice / quantityIn;
      await db.upsertSupplyBatch(
        existing.copyWith(
          importDate: importDate,
          quantityIn: quantityIn,
          quantityRemaining: quantityIn,
          totalPurchasePrice: totalPurchasePrice,
          unitCost: unitCost,
          expiryDate: expiryDate,
          clearExpiryDate: expiryDate == null || expiryDate.isEmpty,
          supplier: supplier.trim(),
          note: note.trim(),
          updatedAt: now,
          version: existing.version + 1,
        ),
        enqueueSync: true,
      );
    }
    await loadLocalData();
    _scheduleAutoSync();
  }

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
    _scheduleAutoSync();
  }

  /// Xuất kho FIFO cho 1 hoặc nhiều cây lan cụ thể
  Future<void> useSupplyFifoForPlants({
    required SupplyItem item,
    required String usageDate,
    required Map<Orchid, double> quantityByPlant,
    String note = '',
  }) async {
    if (quantityByPlant.isEmpty) throw Exception('Vui lòng chọn ít nhất 1 cây lan.');
    final totalNeeded = quantityByPlant.values.fold<double>(0, (s, q) => s + q);
    if (totalNeeded <= 0) throw Exception('Tổng khối lượng sử dụng phải lớn hơn 0.');

    final workingBatches = batchesForSupply(item.itemId).map((b) => b.copyWith()).toList();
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
    _scheduleAutoSync();
  }

  /// Ghi nhận bón phân / phun thuốc BVTV cho CẢ VƯỜN tại 1 lần cụ thể.
  /// Công thức: Chi phí cho 1 cây = Tổng giá trị tồn kho xuất ra (FIFO) / Tổng số lượng cây tại thời điểm thực hiện.
  Future<Map<String, dynamic>> useSupplyFifoForWholeGarden({
    required Map<SupplyItem, double> quantityByItem,
    required String usageDate,
    String note = '',
  }) async {
    final validEntries = quantityByItem.entries.where((e) => e.value > 0).toList();
    if (validEntries.isEmpty) {
      throw Exception('Vui lòng chọn ít nhất 1 vật tư và nhập khối lượng sử dụng > 0.');
    }

    final gardenPlants = activePlantsAtDate(usageDate);
    if (gardenPlants.isEmpty) {
      throw Exception('Không có cây lan nào đang hoạt động tại ngày ${AppFormatters.formatDateDisplay(usageDate)}.');
    }

    // Kiểm tra trước toàn bộ tồn kho FIFO cho tất cả vật tư trong đợt này
    final plannedSlicesByItem = <String, List<FifoSlice>>{};
    final workingBatchesByItem = <String, List<SupplyBatch>>{};
    for (final entry in validEntries) {
      final item = entry.key;
      final qty = entry.value;
      final batches = batchesForSupply(item.itemId).map((b) => b.copyWith()).toList();
      final slices = CostEngine.allocateFifo(itemBatches: batches, quantityNeeded: qty);
      plannedSlicesByItem[item.itemId] = slices;
      workingBatchesByItem[item.itemId] = batches;
    }

    final now = AppFormatters.nowUtcIso();
    final groupId = _uuid.v4();
    final plantCount = gardenPlants.length;
    double grandTotalCost = 0;

    for (final entry in validEntries) {
      final item = entry.key;
      final slices = plannedSlicesByItem[item.itemId]!;
      final workingBatches = workingBatchesByItem[item.itemId]!;
      final txType = item.category == AppConstants.categoryPesticide
          ? AppConstants.txPesticide
          : AppConstants.txFertilizer;

      // Trừ tồn kho trên từng lô FIFO bị lấy
      for (final slice in slices) {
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

        grandTotalCost += slice.totalCost;
        final qtyPerPlant = slice.quantity / plantCount;
        final costPerPlant = slice.totalCost / plantCount;

        // Phân bổ đều cho từng cây trong vườn tại thời điểm thực hiện
        for (final orchid in gardenPlants) {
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
              quantityUsed: qtyPerPlant,
              unitCost: slice.unitCost,
              totalCost: costPerPlant,
              note: note.isEmpty ? 'Cả vườn ($plantCount cây)' : '$note (Cả vườn $plantCount cây)',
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
              amount: costPerPlant,
              description:
                  '${item.itemName} (Cả vườn $plantCount cây): ${AppFormatters.formatQty(qtyPerPlant)} ${item.unit}'
                  '${note.isNotEmpty ? " - $note" : ""}',
              refId: usageId,
              createdAt: now,
              updatedAt: now,
            ),
            enqueueSync: true,
          );
        }
      }
    }

    await loadLocalData();
    _scheduleAutoSync();
    return {
      'plantCount': plantCount,
      'totalCost': grandTotalCost,
      'costPerPlant': grandTotalCost / plantCount,
    };
  }

  // ================= XÓA CÂY, ẢNH, LIÊN KẾT & ĐỐI SOÁT DỮ LIỆU =================

  /// Rà soát & đồng bộ toàn diện tính toàn vẹn dữ liệu:
  /// 1. Dọn liên kết cây mẹ mồ côi & đối soát lịch sử đợt tách (PropagationBatches)
  /// 2. Dọn sạch các giao dịch phân bổ vốn mẹ-con cũ (V2.0) để đảm bảo giá mua ban đầu của cây mẹ luôn đúng 100%
  /// 3. Dọn các bản ghi mồ côi (ảnh, lịch sử chăm sóc, chi phí, xuất vật tư) của các cây đã bị xóa
  /// 4. Đối soát 3 khoản chi phí ban đầu (Tiền mua cây, Chậu ban đầu, Móc ban đầu) giữa hồ sơ cây và sổ cái chi phí
  Future<void> reconcileAllLinks() async {
    final now = AppFormatters.nowUtcIso();
    final activeOrchids = await db.getAllOrchids();
    final activeOrchidById = {for (final o in activeOrchids) o.recordId: o};
    bool changed = false;

    // 1. Gỡ parentId mồ côi & đưa allocatedParentCost cũ về 0 (theo quy tắc V2.1+)
    for (final o in activeOrchids) {
      final hasOrphanParent =
          o.parentId != null && o.parentId!.isNotEmpty && !activeOrchidById.containsKey(o.parentId);
      final hasLegacyAlloc = o.allocatedParentCost != 0;
      if (hasOrphanParent || hasLegacyAlloc) {
        await db.upsertOrchid(
          o.copyWith(
            clearParent: hasOrphanParent,
            clearPropagationBatch: hasOrphanParent,
            clearPropagationDate: hasOrphanParent,
            allocatedParentCost: 0,
            updatedAt: now,
            version: o.version + 1,
          ),
          enqueueSync: true,
        );
        changed = true;
      }
    }

    final cleanOrchids = changed ? await db.getAllOrchids() : activeOrchids;
    final cleanOrchidById = {for (final o in cleanOrchids) o.recordId: o};
    final activeBatches = await db.getAllPropagationBatches();

    // 2. Đối soát từng đợt tách cây con với số cây con thực tế đang tồn tại
    for (final batch in activeBatches) {
      final parent = cleanOrchidById[batch.parentOrchidId];
      if (parent == null) {
        await db.upsertPropagationBatch(
          batch.copyWith(isDeleted: true, childCount: 0, updatedAt: now, version: batch.version + 1),
          enqueueSync: true,
        );
        changed = true;
        continue;
      }

      final linkedChildrenCount = cleanOrchids
          .where((o) => o.propagationBatchId == batch.batchId && o.parentId == batch.parentOrchidId)
          .length;

      if (linkedChildrenCount == 0) {
        await db.upsertPropagationBatch(
          batch.copyWith(isDeleted: true, childCount: 0, updatedAt: now, version: batch.version + 1),
          enqueueSync: true,
        );
        changed = true;
      } else if (linkedChildrenCount != batch.childCount || batch.allocatedPerPlant != 0) {
        await db.upsertPropagationBatch(
          batch.copyWith(
            childCount: linkedChildrenCount,
            allocatedPerPlant: 0,
            note: 'Tách $linkedChildrenCount cây con từ ${parent.maCay} (${parent.maChau})',
            updatedAt: now,
            version: batch.version + 1,
          ),
          enqueueSync: true,
        );
        changed = true;
      }
    }

    // 3. Dọn sạch các giao dịch phân bổ vốn mẹ-con cũ (V2.0) & các giao dịch mồ côi của cây đã bị xóa
    final allTxs = await db.getAllCostTransactions();
    final legacyParentTxIds = <String>{};
    for (final tx in allTxs) {
      if (tx.txType == AppConstants.txParentAllocOut || tx.txType == AppConstants.txParentAllocIn) {
        legacyParentTxIds.add(tx.txId);
      }
    }

    for (final tx in allTxs) {
      final isOrphan = !cleanOrchidById.containsKey(tx.orchidId);
      final isLegacyAlloc = tx.txType == AppConstants.txParentAllocOut ||
          tx.txType == AppConstants.txParentAllocIn ||
          (tx.txType == AppConstants.txReversal && tx.refId != null && legacyParentTxIds.contains(tx.refId));
      if (isOrphan || isLegacyAlloc) {
        await db.upsertCostTransaction(
          tx.copyWith(isDeleted: true, updatedAt: now, version: tx.version + 1),
          enqueueSync: true,
        );
        changed = true;
      }
    }

    // Dọn ảnh, lịch sử chăm sóc & phiếu xuất vật tư mồ côi
    final allImgs = await db.getAllImages();
    for (final img in allImgs) {
      if (!cleanOrchidById.containsKey(img.orchidId)) {
        await db.upsertImage(img.copyWith(isDeleted: true, updatedAt: now), enqueueSync: true);
        changed = true;
      }
    }
    final allLogs = await db.getAllCareLogs();
    for (final log in allLogs) {
      if (!cleanOrchidById.containsKey(log.orchidId)) {
        await db.upsertCareLog(
          log.copyWith(isDeleted: true, updatedAt: now, version: log.version + 1),
          enqueueSync: true,
        );
        changed = true;
      }
    }
    final allUsages = await db.getAllSupplyUsages();
    for (final u in allUsages) {
      if (!cleanOrchidById.containsKey(u.orchidId)) {
        await db.upsertSupplyUsage(
          u.copyWith(isDeleted: true, updatedAt: now, version: u.version + 1),
          enqueueSync: true,
        );
        changed = true;
      }
    }

    // 4. Đối soát 3 khoản chi phí ban đầu (Mua cây, Chậu ban đầu, Móc ban đầu) khớp 100% giữa Hồ sơ & Sổ cái
    final refreshedTxs = await db.getAllCostTransactions();
    final txById = {for (final t in refreshedTxs) t.txId: t};

    for (final o in cleanOrchids) {
      final txDate = (o.ngaySoHuu != null && o.ngaySoHuu!.isNotEmpty)
          ? o.ngaySoHuu!
          : AppFormatters.formatDateIso(DateTime.now());

      Future<void> ensureInit(String txId, String txType, double expectedAmount, String desc) async {
        final existing = txById[txId];
        if (expectedAmount > 0) {
          if (existing == null || existing.isReversed || (existing.amount - expectedAmount).abs() > 0.01) {
            await _syncInitialCostTx(
              txId: txId,
              txDate: txDate,
              orchidId: o.recordId,
              maCay: o.maCay,
              txType: txType,
              amount: expectedAmount,
              description: desc,
              now: now,
            );
            changed = true;
          }
        } else if (existing != null && !existing.isReversed && existing.amount > 0) {
          await _syncInitialCostTx(
            txId: txId,
            txDate: txDate,
            orchidId: o.recordId,
            maCay: o.maCay,
            txType: txType,
            amount: 0,
            description: desc,
            now: now,
          );
          changed = true;
        }
      }

      await ensureInit('INIT_${o.recordId}', AppConstants.txInitialPurchase, o.giaMua, 'Tiền mua cây ban đầu');
      await ensureInit('INITPOT_${o.recordId}', AppConstants.txInitialPot, o.initialPotCost, 'Tiền chậu ban đầu');
      await ensureInit('INITHOOK_${o.recordId}', AppConstants.txInitialHook, o.initialHookCost, 'Tiền móc treo ban đầu');
    }

    if (changed) {
      await loadLocalData();
    }
  }

  /// Xóa cây lan và tự động cập nhật / dọn sạch toàn bộ dữ liệu liên kết:
  /// Ảnh, Lịch sử chăm sóc, Sổ cái chi phí, Phiếu xuất vật tư, Cây con & Đợt tách trên cây mẹ
  Future<void> deleteOrchid(String recordId) async {
    final now = AppFormatters.nowUtcIso();

    // 1. Xóa mềm hồ sơ cây lan
    await db.softDeleteOrchid(recordId);

    // 2. Xóa mềm toàn bộ ảnh thuộc cây
    final imgs = await db.getImagesByOrchid(recordId);
    for (final img in imgs) {
      await db.upsertImage(img.copyWith(isDeleted: true, updatedAt: now), enqueueSync: true);
    }

    // 3. Xóa mềm toàn bộ lịch sử chăm sóc thuộc cây
    final logs = await db.getCareLogsByOrchid(recordId);
    for (final log in logs) {
      await db.upsertCareLog(
        log.copyWith(isDeleted: true, updatedAt: now, version: log.version + 1),
        enqueueSync: true,
      );
    }

    // 4. Xóa mềm toàn bộ giao dịch giá vốn của cây (tránh còn tồn đọng trong Tài chính vườn & Excel)
    final txs = _costTransactions.where((t) => t.orchidId == recordId && !t.isDeleted).toList();
    for (final tx in txs) {
      await db.upsertCostTransaction(
        tx.copyWith(isDeleted: true, updatedAt: now, version: tx.version + 1),
        enqueueSync: true,
      );
    }

    // 5. Xóa mềm toàn bộ phiếu xuất vật tư gắn với cây
    final usages = _supplyUsages.where((u) => u.orchidId == recordId && !u.isDeleted).toList();
    for (final u in usages) {
      await db.upsertSupplyUsage(
        u.copyWith(isDeleted: true, updatedAt: now, version: u.version + 1),
        enqueueSync: true,
      );
    }

    // 6. Nếu cây bị xóa là cây mẹ của các cây khác -> gỡ liên kết cây mẹ trên các cây con
    final childOrchids = _orchids.where((o) => o.parentId == recordId && !o.isDeleted).toList();
    for (final child in childOrchids) {
      await db.upsertOrchid(
        child.copyWith(
          clearParent: true,
          clearPropagationBatch: true,
          clearPropagationDate: true,
          updatedAt: now,
          version: child.version + 1,
        ),
        enqueueSync: true,
      );
    }

    // 7. Đối soát & cập nhật lại toàn bộ PropagationBatch (cập nhật/xóa đợt tách trên chậu mẹ)
    await reconcileAllLinks();
    await loadLocalData();
    _scheduleAutoSync();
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
    _scheduleAutoSync();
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
    _scheduleAutoSync();
  }

  /// Xóa ảnh và tự động cập nhật lại ảnh đại diện (avatar) của cây nếu ảnh bị xóa đang là ảnh đại diện
  Future<void> deleteImage(OrchidImage img) async {
    final now = AppFormatters.nowUtcIso();
    await db.upsertImage(img.copyWith(isDeleted: true, isAvatar: false, updatedAt: now), enqueueSync: true);

    final orchid = await db.getOrchidById(img.orchidId);
    if (orchid != null && (img.isAvatar || orchid.avatarImageId == img.imageId)) {
      final remaining = await db.getImagesByOrchid(img.orchidId);
      if (remaining.isNotEmpty) {
        final nextAvatar = remaining.first;
        await db.upsertImage(nextAvatar.copyWith(isAvatar: true, updatedAt: now), enqueueSync: true);
        await db.upsertOrchid(
          orchid.copyWith(avatarImageId: nextAvatar.imageId, updatedAt: now, version: orchid.version + 1),
          enqueueSync: true,
        );
      } else {
        await db.upsertOrchid(
          orchid.copyWith(clearAvatar: true, updatedAt: now, version: orchid.version + 1),
          enqueueSync: true,
        );
      }
    }
    await loadLocalData();
    _scheduleAutoSync();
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
    _scheduleAutoSync();
  }

  Future<void> deleteCareLog(CareLog log) async {
    final now = AppFormatters.nowUtcIso();
    await db.upsertCareLog(
      log.copyWith(isDeleted: true, updatedAt: now, version: log.version + 1),
      enqueueSync: true,
    );
    await loadLocalData();
    _scheduleAutoSync();
  }

  // ================= GOOGLE AUTH, SYNC & EXCEL =================
  Future<bool> signInGoogle() async {
    try {
      final user = await authService.signIn();
      notifyListeners();
      if (user != null) {
        _scheduleAutoSync();
      }
      return user != null;
    } catch (_) {
      return false;
    }
  }

  Future<void> signOutGoogle() async {
    _autoSyncTimer?.cancel();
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
      _syncRequestedWhileBusy = true;
      return const SyncResult(success: false, message: 'Đang tiến hành đồng bộ...');
    }

    _isSyncing = true;
    _syncRequestedWhileBusy = false;
    notifyListeners();
    try {
      await reconcileAllLinks();
      await runDailyElectricityCatchUp();
      final result = await syncService.syncNow();
      _lastSyncMessage = result.message;
      await loadLocalData();
      await reconcileAllLinks();
      // Nếu sau khi kéo dữ liệu từ Drive về mà đối soát có phát sinh điều chỉnh, tự lên lịch đồng bộ lại
      if (_pendingSyncCount > 0 && result.success) {
        _syncRequestedWhileBusy = true;
      }
      return result;
    } finally {
      _isSyncing = false;
      notifyListeners();
      if (_syncRequestedWhileBusy && isSignedIn) {
        _syncRequestedWhileBusy = false;
        _scheduleAutoSync();
      }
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
