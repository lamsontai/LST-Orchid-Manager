import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:connectivity_plus/connectivity_plus.dart';
import '../core/constants/app_constants.dart';
import '../core/utils/code_generator.dart';
import '../core/utils/formatters.dart';
import '../data/local/database_helper.dart';
import '../data/models/orchid.dart';
import '../data/remote/google_drive_service.dart';
import '../data/remote/google_sheets_service.dart';
import 'image_service.dart';
import 'qr_barcode_service.dart';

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

class SyncService {
  final DatabaseHelper _db;
  final GoogleDriveService _driveService;
  final GoogleSheetsService _sheetsService;
  final ImageService _imageService;
  final QrBarcodeService _qrService;

  SyncService(
    this._db,
    this._driveService,
    this._sheetsService,
    this._imageService,
    this._qrService,
  );

  Future<bool> hasInternet() async {
    final results = await Connectivity().checkConnectivity();
    return results.any((r) => r != ConnectivityResult.none);
  }

  /// Đồng bộ hai chiều có kiểm soát giữa SQLite cục bộ và Google Drive / Google Sheets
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

      // 1. Tải lên ảnh mới chưa có trên Drive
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

      // 2. Đồng bộ bảng Orchids theo recordId (cho phép 1 mã cây có nhiều chậu độc lập)
      final remoteOrchids = await _sheetsService.fetchOrchids(workspace.spreadsheetId);
      final localOrchidsList = await _db.getAllOrchids(includeDeleted: true);
      final localOrchids = {for (final o in localOrchidsList) o.recordId: o};

      final allRecordIds = <String>{...remoteOrchids.keys, ...localOrchids.keys};
      for (final recId in allRecordIds) {
        final local = localOrchids[recId];
        final remoteEntry = remoteOrchids[recId];

        if (local != null && remoteEntry == null) {
          await _sheetsService.upsertRow(
            spreadsheetId: workspace.spreadsheetId,
            sheetName: AppConstants.sheetOrchids,
            rowValues: local.toSheetRow(),
          );
          if (!local.isDeleted) {
            final qrBytes = await _qrService.generateQrPngBytes(local.qrCodeValue);
            final safeQrName = CodeGenerator.safeFileName('${local.maCay}_${local.maChau}_QR');
            await _driveService.uploadBytes(
              parentFolderId: workspace.qrFolderId,
              fileName: '$safeQrName.png',
              bytes: qrBytes,
              mimeType: 'image/png',
            );
          }
          pushed++;
        } else if (local == null && remoteEntry != null) {
          await _db.upsertOrchid(remoteEntry.data, enqueueSync: false);
          pulled++;
        } else if (local != null && remoteEntry != null) {
          final remote = remoteEntry.data;
          final localTime = DateTime.tryParse(local.updatedAt) ?? DateTime.fromMillisecondsSinceEpoch(0);
          final remoteTime = DateTime.tryParse(remote.updatedAt) ?? DateTime.fromMillisecondsSinceEpoch(0);

          if (local.version > remote.version ||
              (local.version == remote.version && localTime.isAfter(remoteTime))) {
            if (local.version == remote.version && localTime.isAfter(remoteTime)) {
              conflicts++;
              conflictLogs.add({'entity': 'orchid', 'id': recId, 'kept': 'local', 'archived_remote': remote.toMap()});
            }
            await _sheetsService.upsertRow(
              spreadsheetId: workspace.spreadsheetId,
              sheetName: AppConstants.sheetOrchids,
              rowValues: local.toSheetRow(),
              existingRowNumber: remoteEntry.rowNumber,
            );
            pushed++;
          } else if (remote.version > local.version ||
              (remote.version == local.version && remoteTime.isAfter(localTime))) {
            if (remote.version == local.version && remoteTime.isAfter(localTime)) {
              conflicts++;
              conflictLogs.add({'entity': 'orchid', 'id': recId, 'kept': 'remote', 'archived_local': local.toMap()});
            }
            await _db.upsertOrchid(remote, enqueueSync: false);
            pulled++;
          }
        }
      }

      // 3. Đồng bộ bảng Orchid_Images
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
          final localTime = DateTime.tryParse(local.updatedAt) ?? DateTime.fromMillisecondsSinceEpoch(0);
          final remoteTime = DateTime.tryParse(remote.updatedAt) ?? DateTime.fromMillisecondsSinceEpoch(0);
          if (localTime.isAfter(remoteTime)) {
            await _sheetsService.upsertRow(
              spreadsheetId: workspace.spreadsheetId,
              sheetName: AppConstants.sheetImages,
              rowValues: local.toSheetRow(),
              existingRowNumber: remoteEntry.rowNumber,
            );
            if (local.isDeleted && local.driveFileId != null && local.driveFileId!.isNotEmpty) {
              final refCount = await _db.countActiveReferencesToDriveFile(local.driveFileId!);
              if (refCount == 0) {
                await _driveService.deleteFileSafely(local.driveFileId!);
              }
            }
            pushed++;
          } else if (remoteTime.isAfter(localTime)) {
            await _db.upsertImage(
              remote.copyWith(localPath: local.localPath),
              enqueueSync: false,
            );
            pulled++;
          }
        }
      }

      // 4. Đồng bộ bảng Care_Logs
      final remoteLogs = await _sheetsService.fetchCareLogs(workspace.spreadsheetId);
      final localLogsList = await _db.getAllCareLogs(includeDeleted: true);
      final localLogsMap = {for (final l in localLogsList) l.logId: l};

      final allLogIds = <String>{...remoteLogs.keys, ...localLogsMap.keys};
      for (final logId in allLogIds) {
        final local = localLogsMap[logId];
        final remoteEntry = remoteLogs[logId];
        if (local != null && remoteEntry == null) {
          await _sheetsService.upsertRow(
            spreadsheetId: workspace.spreadsheetId,
            sheetName: AppConstants.sheetCareLogs,
            rowValues: local.toSheetRow(),
          );
          pushed++;
        } else if (local == null && remoteEntry != null) {
          await _db.upsertCareLog(remoteEntry.data, enqueueSync: false);
          pulled++;
        } else if (local != null && remoteEntry != null) {
          final remote = remoteEntry.data;
          final localTime = DateTime.tryParse(local.updatedAt) ?? DateTime.fromMillisecondsSinceEpoch(0);
          final remoteTime = DateTime.tryParse(remote.updatedAt) ?? DateTime.fromMillisecondsSinceEpoch(0);
          if (local.version > remote.version || localTime.isAfter(remoteTime)) {
            await _sheetsService.upsertRow(
              spreadsheetId: workspace.spreadsheetId,
              sheetName: AppConstants.sheetCareLogs,
              rowValues: local.toSheetRow(),
              existingRowNumber: remoteEntry.rowNumber,
            );
            pushed++;
          } else if (remote.version > local.version || remoteTime.isAfter(localTime)) {
            await _db.upsertCareLog(remote, enqueueSync: false);
            pulled++;
          }
        }
      }

      // 5. Lưu log dự phòng nếu có xung đột
      if (conflictLogs.isNotEmpty) {
        final jsonBytes = Uint8List.fromList(utf8.encode(jsonEncode(conflictLogs)));
        final stamp = DateTime.now().millisecondsSinceEpoch;
        await _driveService.uploadBytes(
          parentFolderId: workspace.backupFolderId,
          fileName: 'Conflict_Log_$stamp.json',
          bytes: jsonBytes,
          mimeType: 'application/json',
        );
      }

      await _db.clearAllSyncTasks();
      await _db.setMetadata('last_sync_at', AppFormatters.nowUtcIso());
      await _db.setMetadata('spreadsheet_id', workspace.spreadsheetId);

      return SyncResult(
        success: true,
        message: 'Đồng bộ thành công! Tải lên: $pushed, Tải về: $pulled, Ảnh mới: $uploadedImages.',
        pushedCount: pushed,
        pulledCount: pulled,
        uploadedImages: uploadedImages,
        conflictsResolved: conflicts,
      );
    } catch (e) {
      return SyncResult(
        success: false,
        message: 'Lỗi đồng bộ: ${e.toString()}',
      );
    }
  }

  /// Tra cứu trực tiếp từ Google Sheets khi máy chưa có dữ liệu offline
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
