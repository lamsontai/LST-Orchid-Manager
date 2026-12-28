import 'dart:io';
import 'dart:typed_data';
import 'package:excel/excel.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import '../data/local/database_helper.dart';
import '../data/remote/google_drive_service.dart';

class BackupService {
  final DatabaseHelper _db;
  final GoogleDriveService _driveService;

  BackupService(this._db, this._driveService);

  /// Xuất toàn bộ dữ liệu bộ sưu tập lan ra file Excel (.xlsx)
  Future<File> exportToExcel({bool uploadToDrive = false}) async {
    final orchids = await _db.getAllOrchids();
    final images = await _db.getAllImages();
    final careLogs = await _db.getAllCareLogs();
    final orchidById = {for (final o in orchids) o.recordId: o};

    final excel = Excel.createExcel();
    final defaultSheet = excel.getDefaultSheet();
    final orchidSheet = excel['Danh_Sach_Lan'];
    if (defaultSheet != null && defaultSheet != 'Danh_Sach_Lan') {
      excel.delete(defaultSheet);
    }

    orchidSheet.appendRow([
      TextCellValue('MaCay'),
      TextCellValue('TenCay'),
      TextCellValue('MaChau'),
      TextCellValue('CayMe'),
      TextCellValue('NgaySoHuu'),
      TextCellValue('NguonGoc'),
      TextCellValue('GiaMua'),
      TextCellValue('MauHoa'),
      TextCellValue('NgayNoHoa'),
      TextCellValue('ViTri'),
      TextCellValue('TinhTrang'),
      TextCellValue('GhiChu'),
      TextCellValue('QRCode'),
      TextCellValue('SoLuongAnh'),
    ]);

    for (final o in orchids) {
      final imgCount = images.where((i) => i.orchidId == o.recordId).length;
      final parent = o.parentId != null ? orchidById[o.parentId] : null;
      final parentLabel = parent != null ? '${parent.maCay} (${parent.maChau}) - ${parent.tenCay}' : '';
      orchidSheet.appendRow([
        TextCellValue(o.maCay),
        TextCellValue(o.tenCay),
        TextCellValue(o.maChau),
        TextCellValue(parentLabel),
        TextCellValue(o.ngaySoHuu ?? ''),
        TextCellValue(o.nguonGoc),
        DoubleCellValue(o.giaMua),
        TextCellValue(o.mauHoa),
        TextCellValue(o.ngayNoHoa ?? ''),
        TextCellValue(o.viTri),
        TextCellValue(o.tinhTrang),
        TextCellValue(o.ghiChu),
        TextCellValue(o.qrCodeValue),
        IntCellValue(imgCount),
      ]);
    }

    final careSheet = excel['Lich_Su_Cham_Soc'];
    careSheet.appendRow([
      TextCellValue('MaCay'),
      TextCellValue('MaChau'),
      TextCellValue('NgayThucHien'),
      TextCellValue('LoaiSuKien'),
      TextCellValue('NoiDung'),
    ]);
    for (final log in careLogs) {
      final plant = orchidById[log.orchidId];
      careSheet.appendRow([
        TextCellValue(log.maCay),
        TextCellValue(plant?.maChau ?? ''),
        TextCellValue(log.ngayThucHien),
        TextCellValue(log.loaiSuKien),
        TextCellValue(log.noiDung),
      ]);
    }

    final bytes = excel.encode();
    if (bytes == null) {
      throw Exception('Không thể tạo file Excel.');
    }

    final stamp = DateFormat('yyyyMMdd_HHmm').format(DateTime.now());
    final fileName = 'LST_Orchid_Backup_$stamp.xlsx';
    final dir = await getApplicationDocumentsDirectory();
    final backupDir = Directory(p.join(dir.path, 'backups'));
    if (!await backupDir.exists()) {
      await backupDir.create(recursive: true);
    }

    final file = File(p.join(backupDir.path, fileName));
    await file.writeAsBytes(bytes, flush: true);

    if (uploadToDrive) {
      final workspace = await _driveService.ensureWorkspace();
      await _driveService.uploadBytes(
        parentFolderId: workspace.databaseFolderId,
        fileName: fileName,
        bytes: Uint8List.fromList(bytes),
        mimeType: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
      );
    }

    return file;
  }
}
