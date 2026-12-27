import 'dart:io';
import 'dart:typed_data';
import 'package:googleapis/drive/v3.dart' as drive;
import '../../core/constants/app_constants.dart';
import 'google_auth_service.dart';

class DriveWorkspace {
  final String rootFolderId;
  final String databaseFolderId;
  final String imagesFolderId;
  final String qrFolderId;
  final String barcodeFolderId;
  final String backupFolderId;
  final String spreadsheetId;

  const DriveWorkspace({
    required this.rootFolderId,
    required this.databaseFolderId,
    required this.imagesFolderId,
    required this.qrFolderId,
    required this.barcodeFolderId,
    required this.backupFolderId,
    required this.spreadsheetId,
  });
}

class GoogleDriveService {
  final GoogleAuthService _authService;

  GoogleDriveService(this._authService);

  Future<drive.DriveApi> _getDriveApi() async {
    final client = await _authService.getAuthenticatedClient();
    if (client == null) {
      throw Exception('Chưa đăng nhập Google hoặc phiên đăng nhập đã hết hạn.');
    }
    return drive.DriveApi(client);
  }

  Future<String> _findOrCreateFolder(
    drive.DriveApi api,
    String folderName, {
    String? parentId,
  }) async {
    final safeName = folderName.replaceAll("'", r"\'");
    final parentQuery = parentId != null ? " and '$parentId' in parents" : " and 'root' in parents";
    final q = "mimeType = 'application/vnd.google-apps.folder' and name = '$safeName' and trashed = false$parentQuery";

    final res = await api.files.list(q: q, spaces: 'drive', $fields: 'files(id, name)');
    if (res.files != null && res.files!.isNotEmpty) {
      return res.files!.first.id!;
    }

    final folder = drive.File()
      ..name = folderName
      ..mimeType = 'application/vnd.google-apps.folder';
    if (parentId != null) {
      folder.parents = [parentId];
    }
    final created = await api.files.create(folder, $fields: 'id');
    return created.id!;
  }

  Future<String> _findOrCreateSpreadsheet(
    drive.DriveApi api,
    String name,
    String parentFolderId,
  ) async {
    final safeName = name.replaceAll("'", r"\'");
    final q =
        "mimeType = 'application/vnd.google-apps.spreadsheet' and name = '$safeName' and '$parentFolderId' in parents and trashed = false";
    final res = await api.files.list(q: q, spaces: 'drive', $fields: 'files(id, name)');
    if (res.files != null && res.files!.isNotEmpty) {
      return res.files!.first.id!;
    }

    final file = drive.File()
      ..name = name
      ..mimeType = 'application/vnd.google-apps.spreadsheet'
      ..parents = [parentFolderId];
    final created = await api.files.create(file, $fields: 'id');
    return created.id!;
  }

  /// Khởi tạo toàn bộ cấu trúc thư mục chuẩn trên Google Drive cá nhân
  Future<DriveWorkspace> ensureWorkspace() async {
    final api = await _getDriveApi();
    final rootId = await _findOrCreateFolder(api, AppConstants.driveRootFolder);
    final dbFolderId = await _findOrCreateFolder(api, AppConstants.driveDatabaseFolder, parentId: rootId);
    final imagesFolderId = await _findOrCreateFolder(api, AppConstants.driveImagesFolder, parentId: rootId);
    final qrFolderId = await _findOrCreateFolder(api, AppConstants.driveQrFolder, parentId: rootId);
    final barcodeFolderId = await _findOrCreateFolder(api, AppConstants.driveBarcodeFolder, parentId: rootId);
    final backupFolderId = await _findOrCreateFolder(api, AppConstants.driveBackupFolder, parentId: rootId);
    final spreadsheetId = await _findOrCreateSpreadsheet(api, AppConstants.spreadsheetName, dbFolderId);

    return DriveWorkspace(
      rootFolderId: rootId,
      databaseFolderId: dbFolderId,
      imagesFolderId: imagesFolderId,
      qrFolderId: qrFolderId,
      barcodeFolderId: barcodeFolderId,
      backupFolderId: backupFolderId,
      spreadsheetId: spreadsheetId,
    );
  }

  Future<Map<String, String>> uploadImageForOrchid({
    required String imagesRootFolderId,
    required String maCay,
    required File file,
    required String fileName,
  }) async {
    final api = await _getDriveApi();
    final orchidFolderId = await _findOrCreateFolder(api, maCay, parentId: imagesRootFolderId);

    final driveFile = drive.File()
      ..name = fileName
      ..parents = [orchidFolderId];

    final media = drive.Media(file.openRead(), await file.length());
    final uploaded = await api.files.create(
      driveFile,
      uploadMedia: media,
      $fields: 'id, webViewLink',
    );

    return {
      'id': uploaded.id ?? '',
      'webViewLink': uploaded.webViewLink ?? 'https://drive.google.com/file/d/${uploaded.id}/view',
    };
  }

  Future<String> uploadBytes({
    required String parentFolderId,
    required String fileName,
    required Uint8List bytes,
    required String mimeType,
  }) async {
    final api = await _getDriveApi();
    final safeName = fileName.replaceAll("'", r"\'");
    final q = "name = '$safeName' and '$parentFolderId' in parents and trashed = false";
    final existing = await api.files.list(q: q, spaces: 'drive', $fields: 'files(id)');

    final media = drive.Media(Stream.value(bytes), bytes.length, contentType: mimeType);

    if (existing.files != null && existing.files!.isNotEmpty) {
      final fileId = existing.files!.first.id!;
      await api.files.update(drive.File(), fileId, uploadMedia: media);
      return fileId;
    }

    final driveFile = drive.File()
      ..name = fileName
      ..mimeType = mimeType
      ..parents = [parentFolderId];
    final created = await api.files.create(driveFile, uploadMedia: media, $fields: 'id');
    return created.id ?? '';
  }

  Future<Uint8List?> downloadFileBytes(String driveFileId) async {
    final api = await _getDriveApi();
    final media = await api.files.get(
      driveFileId,
      downloadOptions: drive.DownloadOptions.fullMedia,
    );
    if (media is! drive.Media) return null;
    final chunks = <int>[];
    await for (final chunk in media.stream) {
      chunks.addAll(chunk);
    }
    return Uint8List.fromList(chunks);
  }

  Future<void> deleteFileSafely(String driveFileId) async {
    final api = await _getDriveApi();
    try {
      await api.files.delete(driveFileId);
    } catch (_) {
      // Bỏ qua nếu file đã bị xóa trước đó
    }
  }
}
