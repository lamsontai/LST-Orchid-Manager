import 'dart:io';
import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:uuid/uuid.dart';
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
  Map<String, List<OrchidImage>> _imagesByOrchid = {};
  bool _isLoading = false;
  bool _isSyncing = false;
  String? _lastSyncAt;
  int _pendingSyncCount = 0;
  String? _lastSyncMessage;

  AppProvider() {
    driveService = GoogleDriveService(authService);
    sheetsService = GoogleSheetsService(authService);
    syncService = SyncService(db, driveService, sheetsService, imageService, qrBarcodeService);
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
  int get totalPots =>
      _orchids.map((o) => o.maChau.trim().toUpperCase()).where((s) => s.isNotEmpty).toSet().length;
  int get floweringCount => _orchids.where((o) => o.tinhTrang == 'Đang có hoa').length;
  int get growingCount => _orchids.where((o) => o.tinhTrang == 'Đang phát triển').length;
  int get withoutImageCount =>
      _orchids.where((o) => (_imagesByOrchid[o.maCay] ?? []).isEmpty).length;

  List<OrchidImage> imagesFor(String maCay) => _imagesByOrchid[maCay] ?? [];

  OrchidImage? avatarFor(Orchid orchid) {
    final imgs = _imagesByOrchid[orchid.maCay] ?? [];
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
      map.putIfAbsent(img.maCay, () => []).add(img);
    }
    _imagesByOrchid = map;
    _lastSyncAt = await db.getMetadata('last_sync_at');
    _pendingSyncCount = await db.getPendingSyncCount();
    notifyListeners();
  }

  Future<String> generateNextOrchidCode() async {
    final all = await db.getAllOrchids(includeDeleted: true);
    return CodeGenerator.generateNextOrchidCode(all.map((o) => o.maCay));
  }

  Future<String> generateNextPotCode() async {
    final all = await db.getAllOrchids(includeDeleted: true);
    return CodeGenerator.generateNextPotCode(all.map((o) => o.maChau));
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

  Future<void> deleteOrchid(String maCay) async {
    await db.softDeleteOrchid(maCay);
    final imgs = await db.getImagesByOrchid(maCay);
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
    required String maCay,
    required File file,
    required String loaiAnh,
    bool makeAvatar = false,
  }) async {
    final now = AppFormatters.nowUtcIso();
    final existing = await db.getImagesByOrchid(maCay);
    final shouldBeAvatar = makeAvatar || existing.isEmpty;

    final img = OrchidImage(
      imageId: _uuid.v4(),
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
      final orchid = await db.getOrchidByCode(maCay);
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

  Future<void> setAvatarImage(String maCay, String imageId) async {
    final now = AppFormatters.nowUtcIso();
    final imgs = await db.getImagesByOrchid(maCay);
    for (final img in imgs) {
      final isTarget = img.imageId == imageId;
      if (img.isAvatar != isTarget) {
        await db.upsertImage(img.copyWith(isAvatar: isTarget, updatedAt: now), enqueueSync: true);
      }
    }
    final orchid = await db.getOrchidByCode(maCay);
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

  Future<List<CareLog>> getCareLogs(String maCay) async {
    return db.getCareLogsByOrchid(maCay);
  }

  Future<void> addCareLog({
    required String maCay,
    required String ngayThucHien,
    required String loaiSuKien,
    required String noiDung,
  }) async {
    final now = AppFormatters.nowUtcIso();
    final log = CareLog(
      logId: _uuid.v4(),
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

  Future<Orchid?> lookupByQrCode(String rawCode) async {
    final code = rawCode.trim().toUpperCase();
    final local = await db.getOrchidByCode(code);
    if (local != null && !local.isDeleted) return local;

    if (isSignedIn) {
      final remote = await syncService.fetchSingleOrchidFromDrive(code);
      if (remote != null) {
        await loadLocalData();
        return remote;
      }
    }
    return null;
  }

  Future<File> exportExcelBackup({bool uploadToDrive = false}) async {
    return backupService.exportToExcel(uploadToDrive: uploadToDrive && isSignedIn);
  }
}
