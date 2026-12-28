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
import '../data/remote/google_auth_service.dart';
import '../data/remote/google_drive_service.dart';
import '../data/remote/google_sheets_service.dart';
import '../services/backup_service.dart';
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

  /// Danh sách tiền tố 3 ký tự đã dùng + các tiền tố gợi ý mặc định
  List<String> get prefixSuggestions {
    final used = CodeGenerator.extractAllPrefixes(_orchids.map((o) => o.maCay));
    final merged = <String>{...used, ...AppConstants.defaultPrefixHints.keys};
    return merged.toList()..sort();
  }

  /// Danh sách các mã cây duy nhất đã tồn tại (để chọn dùng lại khi thêm chậu cùng loại)
  List<String> get existingOrchidCodes {
    final set = _orchids.map((o) => o.maCay.trim().toUpperCase()).where((e) => e.isNotEmpty).toSet();
    final list = set.toList()..sort();
    return list;
  }

  /// Danh sách tên giống lan duy nhất đã có trong hệ thống
  List<String> get existingVarieties {
    final map = <String, String>{};
    for (final o in _orchids) {
      final t = o.tenCay.trim();
      if (t.isNotEmpty) {
        map.putIfAbsent(t.toLowerCase(), () => t);
      }
    }
    final list = map.values.toList()..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return list;
  }

  /// Danh sách màu hoa duy nhất đã có trong hệ thống
  List<String> get existingFlowerColors {
    final map = <String, String>{};
    for (final o in _orchids) {
      final c = o.mauHoa.trim();
      if (c.isNotEmpty) {
        map.putIfAbsent(c.toLowerCase(), () => c);
      }
    }
    final list = map.values.toList()..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return list;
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

  List<Orchid> childrenOf(String parentRecordId) {
    return _orchids.where((o) => o.parentId == parentRecordId).toList();
  }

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

  Future<void> initialize() async {
    _isLoading = true;
    notifyListeners();
    try {
      await authService.signInSilently();
      await loadLocalData();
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
    _lastSyncAt = await db.getMetadata('last_sync_at');
    _pendingSyncCount = await db.getPendingSyncCount();
    notifyListeners();
  }

  /// Sinh số thứ tự mã cây tiếp theo (không có tiền tố và số 0 đầu) theo đúng tiền tố 3 ký tự
  Future<int> generateNextOrchidNumber({String prefix = AppConstants.defaultOrchidPrefix}) async {
    final all = await db.getAllOrchids(includeDeleted: true);
    return CodeGenerator.generateNextOrchidNumber(all.map((o) => o.maCay), prefix: prefix);
  }

  /// Sinh mã cây đầy đủ tiếp theo theo đúng tiền tố 3 ký tự (VD: HDP-000002)
  Future<String> generateNextOrchidCode({String prefix = AppConstants.defaultOrchidPrefix}) async {
    final nextNum = await generateNextOrchidNumber(prefix: prefix);
    return CodeGenerator.formatOrchidCode(prefix, nextNum.toString());
  }

  /// Sinh số thứ tự mã chậu tiếp theo (không có chữ CH và số 0 đầu) cho từng mã cây / từng loại
  Future<int> generateNextPotNumber({String? forMaCay}) async {
    final all = await db.getAllOrchids(includeDeleted: true);
    final codes = (forMaCay != null && forMaCay.trim().isNotEmpty)
        ? all.where((o) => o.maCay.toUpperCase() == forMaCay.trim().toUpperCase()).map((o) => o.maChau)
        : all.map((o) => o.maChau);
    return CodeGenerator.generateNextPotNumber(codes);
  }

  /// Sinh mã chậu đầy đủ tiếp theo định dạng CH-000001 (6 chữ số)
  Future<String> generateNextPotCode({String? forMaCay}) async {
    final nextNum = await generateNextPotNumber(forMaCay: forMaCay);
    return CodeGenerator.formatPotCode(nextNum.toString());
  }

  Future<bool> isDuplicateCodeAndPot(String maCay, String maChau, {String? excludeRecordId}) {
    return db.existsOrchidPotPair(maCay, maChau, excludeRecordId: excludeRecordId);
  }

  Future<void> saveOrchid({
    required Orchid orchid,
    List<OrchidImage> newImages = const [],
    bool isEdit = false,
  }) async {
    final now = AppFormatters.nowUtcIso();
    String? avatarId = orchid.avatarImageId;
    if (avatarId == null && newImages.isNotEmpty) {
      final avatarImg = newImages.firstWhere((e) => e.isAvatar, orElse: () => newImages.first);
      avatarId = avatarImg.imageId;
    }

    final toSave = orchid.copyWith(
      avatarImageId: avatarId,
      updatedAt: now,
      version: isEdit ? orchid.version + 1 : 1,
    );

    await db.upsertOrchid(toSave, enqueueSync: true);
    for (final img in newImages) {
      await db.upsertImage(img, enqueueSync: true, needsUpload: true);
    }

    await loadLocalData();
  }

  Future<void> deleteOrchid(String recordId) async {
    await db.softDeleteOrchid(recordId);
    final imgs = await db.getImagesByOrchid(recordId);
    final now = AppFormatters.nowUtcIso();
    for (final img in imgs) {
      await db.upsertImage(
        img.copyWith(isDeleted: true, updatedAt: now),
        enqueueSync: true,
      );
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

  Future<List<CareLog>> getCareLogs(String orchidId) async {
    return db.getCareLogsByOrchid(orchidId);
  }

  Future<void> addCareLog({
    required String orchidId,
    required String maCay,
    required String ngayThucHien,
    required String loaiSuKien,
    required String noiDung,
  }) async {
    final now = AppFormatters.nowUtcIso();
    final log = CareLog(
      logId: _uuid.v4(),
      orchidId: orchidId,
      maCay: maCay,
      ngayThucHien: ngayThucHien,
      loaiSuKien: loaiSuKien,
      noiDung: noiDung,
      createdAt: now,
      updatedAt: now,
      version: 1,
    );
    await db.upsertCareLog(log, enqueueSync: true);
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

  // ================= GOOGLE AUTH & SYNC =================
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

  Future<File> exportExcelBackup({bool uploadToDrive = false}) async {
    return backupService.exportToExcel(uploadToDrive: uploadToDrive && isSignedIn);
  }
}
