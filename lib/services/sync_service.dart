import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:connectivity_plus/connectivity_plus.dart';
import '../core/constants/app_constants.dart';
import '../core/utils/formatters.dart';
import '../data/local/database_helper.dart';
import '../data/models/orchid.dart';
import '../data/remote/google_drive_service.dart';
import '../data/remote/google_sheets_service.dart';
import 'image_service.dart';

class SyncResult {
  final bool success;
  final String message;
  final int pushedCount;
  final int pulledCount;
  final int uploadedImages;
  final int conflictsResolved;

  const SyncResult({
    required this.success,
    required this.message,
    this.pushedCount = 0,
    this.pulledCount = 0,
    this.uploadedImages = 0,
    this.conflictsResolved = 0,
  });
}

class _TableSyncStats {
  int pushed = 0;
  int pulled = 0;
  int conflicts = 0;
}

class SyncService {
  final DatabaseHelper _db;
  final GoogleDriveService _driveService;
  final GoogleSheetsService _sheetsService;
  final ImageService _imageService;

  SyncService(
    this._db,
    this._driveService,
    this._sheetsService,
    this._imageService,
  );

  Future<bool> hasInternet() async {
    final results = await Connectivity().checkConnectivity();
    return results.any((r) => r != ConnectivityResult.none);
  }

  Future<_TableSyncStats> _syncVersionedTable<T>({
    required String spreadsheetId,
    required String sheetName,
    required String entityName,
    required List<T> localList,
    required Map<String, IndexedSheetRow<T>> remoteMap,
    required String Function(T) getId,
    required int Function(T) getVersion,
    required String Function(T) getUpdatedAt,
    required List<Object> Function(T) toSheetRow,
    required Map<String, dynamic> Function(T) toMap,
    required Future<void> Function(T) saveLocal,
    required List<Map<String, dynamic>> conflictLogs,
  }) async {
    final stats = _TableSyncStats();
    final localMap = {for (final item in localList) getId(item): item};
    final allIds = <String>{...remoteMap.keys, ...localMap.keys};

    for (final id in allIds) {
      final local = localMap[id];
      final remoteEntry = remoteMap[id];

      if (local != null && remoteEntry == null) {
        await _sheetsService.upsertRow(
          spreadsheetId: spreadsheetId,
          sheetName: sheetName,
          rowValues: toSheetRow(local),
        );
        stats.pushed++;
      } else if (local == null && remoteEntry != null) {
        await saveLocal(remoteEntry.data);
        stats.pulled++;
      } else if (local != null && remoteEntry != null) {
        final remote = remoteEntry.data;
        final lVer = getVersion(local);
        final rVer = getVersion(remote);
        final lTime = DateTime.tryParse(getUpdatedAt(local)) ?? DateTime.fromMillisecondsSinceEpoch(0);
        final rTime = DateTime.tryParse(getUpdatedAt(remote)) ?? DateTime.fromMillisecondsSinceEpoch(0);

        if (lVer > rVer || (lVer == rVer && lTime.isAfter(rTime))) {
          if (lVer == rVer && lTime.isAfter(rTime)) {
            stats.conflicts++;
            conflictLogs.add({'entity': entityName, 'id': id, 'kept': 'local', 'archived_remote': toMap(remote)});
          }
          await _sheetsService.upsertRow(
            spreadsheetId: spreadsheetId,
            sheetName: sheetName,
            rowValues: toSheetRow(local),
            existingRowNumber: remoteEntry.rowNumber,
            allRowNumbers: remoteEntry.allRowNumbers,
          );
          stats.pushed++;
        } else if (rVer > lVer || (rVer == lVer && rTime.isAfter(lTime))) {
          if (rVer == lVer && rTime.isAfter(lTime)) {
            stats.conflicts++;
            conflictLogs.add({'entity': entityName, 'id': id, 'kept': 'remote', 'archived_local': toMap(local)});
          }
          await saveLocal(remote);
          stats.pulled++;
        }
      }
    }
    return stats;
  }

  Future<SyncResult> syncNow() async {
    if (!await hasInternet()) {
      return const SyncResult(
        success: false,
        message: 'Không có kết nối Internet. Dữ liệu đã được lưu an toàn trên máy và sẽ tự đồng bộ khi có mạng.',
      );
    }

    try {
      final workspace = await _driveService.ensureWorkspace();
      await _sheetsService.ensureSchema(workspace.spreadsheetId);

      int uploadedImages = 0;
      int pushed = 0;
      int pulled = 0;
      int conflicts = 0;
      final conflictLogs = <Map<String, dynamic>>[];

      void addStats(_TableSyncStats s) {
        pushed += s.pushed;
        pulled += s.pulled;
        conflicts += s.conflicts;
      }

      // 1. Tải lên ảnh mới chưa có trên Drive (Images/<MaCay>/)
      final localImages = await _db.getAllImages(includeDeleted: true);
      for (final img in localImages) {
        if (!img.isDeleted &&
            (img.driveFileId == null || img.driveFileId!.isEmpty) &&
            img.localPath != null &&
            File(img.localPath!).existsSync()) {
          final file = File(img.localPath!);
          final uploaded = await _driveService.uploadImageForOrchid(
            imagesRootFolderId: workspace.imagesFolderId,
            maCay: img.maCay,
            file: file,
            fileName: '${img.imageId}.jpg',
          );
          final updatedImg = img.copyWith(
            driveFileId: uploaded['id'],
            driveWebLink: uploaded['webViewLink'],
            updatedAt: AppFormatters.nowUtcIso(),
          );
          await _db.upsertImage(updatedImg, enqueueSync: false);
          uploadedImages++;
        }
      }

      // 2. Đồng bộ Orchids
      addStats(await _syncVersionedTable(
        spreadsheetId: workspace.spreadsheetId,
        sheetName: AppConstants.sheetOrchids,
        entityName: 'orchid',
        localList: await _db.getAllOrchids(includeDeleted: true),
        remoteMap: await _sheetsService.fetchOrchids(workspace.spreadsheetId),
        getId: (o) => o.recordId,
        getVersion: (o) => o.version,
        getUpdatedAt: (o) => o.updatedAt,
        toSheetRow: (o) => o.toSheetRow(),
        toMap: (o) => o.toMap(),
        saveLocal: (o) => _db.upsertOrchid(o, enqueueSync: false),
        conflictLogs: conflictLogs,
      ));

      // 3. Đồng bộ Orchid_Images
      final remoteImages = await _sheetsService.fetchImages(workspace.spreadsheetId);
      final refreshedLocalImages = await _db.getAllImages(includeDeleted: true);
      final localImagesMap = {for (final i in refreshedLocalImages) i.imageId: i};
      final allImageIds = <String>{...remoteImages.keys, ...localImagesMap.keys};
      for (final imgId in allImageIds) {
        final local = localImagesMap[imgId];
        final remoteEntry = remoteImages[imgId];
        if (local != null && remoteEntry == null) {
          await _sheetsService.upsertRow(
            spreadsheetId: workspace.spreadsheetId,
            sheetName: AppConstants.sheetImages,
            rowValues: local.toSheetRow(),
          );
          pushed++;
        } else if (local == null && remoteEntry != null) {
          var imgToSave = remoteEntry.data;
          if (!imgToSave.isDeleted && imgToSave.driveFileId != null && imgToSave.driveFileId!.isNotEmpty) {
            final bytes = await _driveService.downloadFileBytes(imgToSave.driveFileId!);
            if (bytes != null) {
              final savedFile = await _imageService.saveDownloadedBytes(
                imgToSave.maCay,
                imgToSave.imageId,
                bytes,
              );
              imgToSave = imgToSave.copyWith(localPath: savedFile.path);
            }
          }
          await _db.upsertImage(imgToSave, enqueueSync: false);
          pulled++;
        } else if (local != null && remoteEntry != null) {
          final remote = remoteEntry.data;
          final lTime = DateTime.tryParse(local.updatedAt) ?? DateTime.fromMillisecondsSinceEpoch(0);
          final rTime = DateTime.tryParse(remote.updatedAt) ?? DateTime.fromMillisecondsSinceEpoch(0);
          if (lTime.isAfter(rTime)) {
            await _sheetsService.upsertRow(
              spreadsheetId: workspace.spreadsheetId,
              sheetName: AppConstants.sheetImages,
              rowValues: local.toSheetRow(),
              existingRowNumber: remoteEntry.rowNumber,
            allRowNumbers: remoteEntry.allRowNumbers,
            );
            if (local.isDeleted && local.driveFileId != null && local.driveFileId!.isNotEmpty) {
              final refCount = await _db.countActiveReferencesToDriveFile(local.driveFileId!);
              if (refCount == 0) {
                await _driveService.deleteFileSafely(local.driveFileId!);
              }
            }
            pushed++;
          } else if (rTime.isAfter(lTime)) {
            await _db.upsertImage(remote.copyWith(localPath: local.localPath), enqueueSync: false);
            pulled++;
          }
        }
      }

      // 4. Đồng bộ Care_Logs
      addStats(await _syncVersionedTable(
        spreadsheetId: workspace.spreadsheetId,
        sheetName: AppConstants.sheetCareLogs,
        entityName: 'care_log',
        localList: await _db.getAllCareLogs(includeDeleted: true),
        remoteMap: await _sheetsService.fetchCareLogs(workspace.spreadsheetId),
        getId: (l) => l.logId,
        getVersion: (l) => l.version,
        getUpdatedAt: (l) => l.updatedAt,
        toSheetRow: (l) => l.toSheetRow(),
        toMap: (l) => l.toMap(),
        saveLocal: (l) => _db.upsertCareLog(l, enqueueSync: false),
        conflictLogs: conflictLogs,
      ));

      // 5..11. Đồng bộ 7 bảng Chi phí & Giá vốn (V2.0)
      addStats(await _syncVersionedTable(
        spreadsheetId: workspace.spreadsheetId,
        sheetName: AppConstants.sheetCostTransactions,
        entityName: 'cost_tx',
        localList: await _db.getAllCostTransactions(includeDeleted: true),
        remoteMap: await _sheetsService.fetchCostTransactions(workspace.spreadsheetId),
        getId: (t) => t.txId,
        getVersion: (t) => t.version,
        getUpdatedAt: (t) => t.updatedAt,
        toSheetRow: (t) => t.toSheetRow(),
        toMap: (t) => t.toMap(),
        saveLocal: (t) => _db.upsertCostTransaction(t, enqueueSync: false),
        conflictLogs: conflictLogs,
      ));

      addStats(await _syncVersionedTable(
        spreadsheetId: workspace.spreadsheetId,
        sheetName: AppConstants.sheetPropagationBatches,
        entityName: 'propagation_batch',
        localList: await _db.getAllPropagationBatches(includeDeleted: true),
        remoteMap: await _sheetsService.fetchPropagationBatches(workspace.spreadsheetId),
        getId: (b) => b.batchId,
        getVersion: (b) => b.version,
        getUpdatedAt: (b) => b.updatedAt,
        toSheetRow: (b) => b.toSheetRow(),
        toMap: (b) => b.toMap(),
        saveLocal: (b) => _db.upsertPropagationBatch(b, enqueueSync: false),
        conflictLogs: conflictLogs,
      ));

      addStats(await _syncVersionedTable(
        spreadsheetId: workspace.spreadsheetId,
        sheetName: AppConstants.sheetPumpConfigs,
        entityName: 'pump_config',
        localList: await _db.getAllPumpConfigs(includeDeleted: true),
        remoteMap: await _sheetsService.fetchPumpConfigs(workspace.spreadsheetId),
        getId: (c) => c.configId,
        getVersion: (c) => c.version,
        getUpdatedAt: (c) => c.updatedAt,
        toSheetRow: (c) => c.toSheetRow(),
        toMap: (c) => c.toMap(),
        saveLocal: (c) => _db.upsertPumpConfig(c, enqueueSync: false),
        conflictLogs: conflictLogs,
      ));

      addStats(await _syncVersionedTable(
        spreadsheetId: workspace.spreadsheetId,
        sheetName: AppConstants.sheetElectricityLogs,
        entityName: 'electricity_log',
        localList: await _db.getAllElectricityLogs(includeDeleted: true),
        remoteMap: await _sheetsService.fetchElectricityLogs(workspace.spreadsheetId),
        getId: (l) => l.logId,
        getVersion: (l) => l.version,
        getUpdatedAt: (l) => l.updatedAt,
        toSheetRow: (l) => l.toSheetRow(),
        toMap: (l) => l.toMap(),
        saveLocal: (l) => _db.upsertElectricityLog(l, enqueueSync: false),
        conflictLogs: conflictLogs,
      ));

      addStats(await _syncVersionedTable(
        spreadsheetId: workspace.spreadsheetId,
        sheetName: AppConstants.sheetSupplyItems,
        entityName: 'supply_item',
        localList: await _db.getAllSupplyItems(includeDeleted: true),
        remoteMap: await _sheetsService.fetchSupplyItems(workspace.spreadsheetId),
        getId: (s) => s.itemId,
        getVersion: (s) => s.version,
        getUpdatedAt: (s) => s.updatedAt,
        toSheetRow: (s) => s.toSheetRow(),
        toMap: (s) => s.toMap(),
        saveLocal: (s) => _db.upsertSupplyItem(s, enqueueSync: false),
        conflictLogs: conflictLogs,
      ));

      addStats(await _syncVersionedTable(
        spreadsheetId: workspace.spreadsheetId,
        sheetName: AppConstants.sheetSupplyBatches,
        entityName: 'supply_batch',
        localList: await _db.getAllSupplyBatches(includeDeleted: true),
        remoteMap: await _sheetsService.fetchSupplyBatches(workspace.spreadsheetId),
        getId: (b) => b.batchId,
        getVersion: (b) => b.version,
        getUpdatedAt: (b) => b.updatedAt,
        toSheetRow: (b) => b.toSheetRow(),
        toMap: (b) => b.toMap(),
        saveLocal: (b) => _db.upsertSupplyBatch(b, enqueueSync: false),
        conflictLogs: conflictLogs,
      ));

      addStats(await _syncVersionedTable(
        spreadsheetId: workspace.spreadsheetId,
        sheetName: AppConstants.sheetSupplyUsages,
        entityName: 'supply_usage',
        localList: await _db.getAllSupplyUsages(includeDeleted: true),
        remoteMap: await _sheetsService.fetchSupplyUsages(workspace.spreadsheetId),
        getId: (u) => u.usageId,
        getVersion: (u) => u.version,
        getUpdatedAt: (u) => u.updatedAt,
        toSheetRow: (u) => u.toSheetRow(),
        toMap: (u) => u.toMap(),
        saveLocal: (u) => _db.upsertSupplyUsage(u, enqueueSync: false),
        conflictLogs: conflictLogs,
      ));

      if (conflictLogs.isNotEmpty) {
        final jsonBytes = Uint8List.fromList(utf8.encode(jsonEncode(conflictLogs)));
        final stamp = DateTime.now().millisecondsSinceEpoch;
        await _driveService.uploadBytes(
          parentFolderId: workspace.databaseFolderId,
          fileName: 'Conflict_Log_$stamp.json',
          bytes: jsonBytes,
          mimeType: 'application/json',
        );
      }

      final now = AppFormatters.nowUtcIso();
      await _db.clearAllSyncTasks();
      await _db.setMetadata('last_sync_at', now);
      await _db.setMetadata('spreadsheet_id', workspace.spreadsheetId);

      final resultMsg =
          'Đồng bộ thành công! Tải lên: $pushed, Tải về: $pulled, Ảnh mới: $uploadedImages'
          '${conflicts > 0 ? ", Xung đột đã xử lý: $conflicts" : ""}.';
      await _appendSyncLog(now, true, resultMsg);

      return SyncResult(
        success: true,
        message: resultMsg,
        pushedCount: pushed,
        pulledCount: pulled,
        uploadedImages: uploadedImages,
        conflictsResolved: conflicts,
      );
    } catch (e) {
      final errMsg = 'Lỗi đồng bộ: ${e.toString()}';
      await _appendSyncLog(AppFormatters.nowUtcIso(), false, errMsg);
      return SyncResult(success: false, message: errMsg);
    }
  }

  Future<void> _appendSyncLog(String timeIso, bool ok, String msg) async {
    final raw = await _db.getMetadata('sync_history_json');
    final list = <Map<String, dynamic>>[];
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          for (final item in decoded) {
            if (item is Map<String, dynamic>) list.add(item);
          }
        }
      } catch (_) {}
    }
    list.insert(0, {'time': timeIso, 'ok': ok, 'msg': msg});
    if (list.length > 25) list.removeRange(25, list.length);
    await _db.setMetadata('sync_history_json', jsonEncode(list));
  }

  Future<List<Orchid>> fetchOrchidsByQrFromDrive(String rawCode) async {
    if (!await hasInternet()) return [];
    try {
      final workspace = await _driveService.ensureWorkspace();
      final remoteOrchids = await _sheetsService.fetchOrchids(workspace.spreadsheetId);
      final norm = rawCode.trim().toUpperCase();
      final matches = <Orchid>[];
      for (final entry in remoteOrchids.values) {
        final o = entry.data;
        if (o.isDeleted) continue;
        if (o.qrCodeValue.toUpperCase() == norm ||
            o.recordId.toUpperCase() == norm ||
            o.maCay.toUpperCase() == norm) {
          await _db.upsertOrchid(o, enqueueSync: false);
          matches.add(o);
        }
      }
      return matches;
    } catch (_) {
      return [];
    }
  }
}
