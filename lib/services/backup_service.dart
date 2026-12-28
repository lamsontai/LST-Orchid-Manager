import 'dart:io';
import 'dart:typed_data';
import 'package:excel/excel.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import '../core/constants/app_constants.dart';
import '../core/utils/code_generator.dart';
import '../data/local/database_helper.dart';
import '../data/models/cost_transaction.dart';
import '../data/models/orchid.dart';
import '../data/remote/google_drive_service.dart';
import 'cost_engine.dart';

class BackupService {
  final DatabaseHelper _db;
  final GoogleDriveService _driveService;

  BackupService(this._db, this._driveService);

  /// Xuất toàn bộ dữ liệu bộ sưu tập lan + giá vốn + giao dịch ra file Excel (.xlsx)
  Future<File> exportToExcel({bool uploadToDrive = false}) async {
    final orchids = await _db.getAllOrchids();
    final images = await _db.getAllImages();
    final careLogs = await _db.getAllCareLogs();
    final allTxs = await _db.getAllCostTransactions();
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
      TextCellValue('TongGiaVonHienTai'),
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
      final summary = CostEngine.summarizeTransactions(
        allTxs.where((t) => t.orchidId == o.recordId),
      );
      orchidSheet.appendRow([
        TextCellValue(o.maCay),
        TextCellValue(o.tenCay),
        TextCellValue(o.maChau),
        TextCellValue(parentLabel),
        TextCellValue(o.ngaySoHuu ?? ''),
        TextCellValue(o.nguonGoc),
        DoubleCellValue(o.giaMua),
        DoubleCellValue(summary.totalCost.roundToDouble()),
        TextCellValue(o.mauHoa),
        TextCellValue(o.ngayNoHoa ?? ''),
        TextCellValue(o.viTri),
        TextCellValue(o.tinhTrang),
        TextCellValue(o.ghiChu),
        TextCellValue(o.qrCodeValue),
        IntCellValue(imgCount),
      ]);
    }

    final txSheet = excel['Giao_Dich_Gia_Von'];
    txSheet.appendRow([
      TextCellValue('MaGiaoDich'),
      TextCellValue('NgayPhatSinh'),
      TextCellValue('MaCay'),
      TextCellValue('LoaiGiaoDich'),
      TextCellValue('SoTien_VND'),
      TextCellValue('NoiDung'),
      TextCellValue('DaHuyDao'),
    ]);
    for (final tx in allTxs) {
      txSheet.appendRow([
        TextCellValue(tx.txId),
        TextCellValue(tx.txDate),
        TextCellValue(tx.maCay),
        TextCellValue(AppConstants.txTypeLabel(tx.txType)),
        DoubleCellValue(tx.amount),
        TextCellValue(tx.description),
        TextCellValue(tx.isReversed ? 'Đã hủy' : ''),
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
    if (bytes == null) throw Exception('Không thể tạo file Excel.');

    final stamp = DateFormat('yyyyMMdd_HHmm').format(DateTime.now());
    final fileName = 'LST_Orchid_Backup_$stamp.xlsx';
    final dir = await getApplicationDocumentsDirectory();
    final backupDir = Directory(p.join(dir.path, 'backups'));
    if (!await backupDir.exists()) await backupDir.create(recursive: true);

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

  /// Xuất Excel chi tiết giá vốn & lịch sử giao dịch của 1 cây lan cụ thể
  Future<File> exportOrchidCostToExcel({
    required Orchid orchid,
    required List<CostTransaction> transactions,
    String? fromDate,
    String? toDate,
  }) async {
    final summary = CostEngine.summarizeTransactions(
      transactions,
      fromDate: fromDate,
      toDate: toDate,
    );

    final excel = Excel.createExcel();
    final defaultSheet = excel.getDefaultSheet();
    final sumSheet = excel['Tong_Hop_Gia_Von'];
    if (defaultSheet != null && defaultSheet != 'Tong_Hop_Gia_Von') {
      excel.delete(defaultSheet);
    }

    sumSheet.appendRow([TextCellValue('Thông tin cây'), TextCellValue('${orchid.maCay} - ${orchid.maChau} (${orchid.tenCay})')]);
    sumSheet.appendRow([TextCellValue('Khoảng thời gian'), TextCellValue('${fromDate ?? "Tất cả"} đến ${toDate ?? "Hiện tại"}')]);
    sumSheet.appendRow([TextCellValue(''), TextCellValue('')]);
    sumSheet.appendRow([TextCellValue('Nhóm chi phí'), TextCellValue('Số tiền (VNĐ)')]);
    sumSheet.appendRow([TextCellValue('Tiền mua cây / Vốn phân bổ từ cây mẹ'), DoubleCellValue(summary.purchaseOrParentCost)]);
    sumSheet.appendRow([TextCellValue('Tiền chậu ban đầu'), DoubleCellValue(summary.initialPotCost)]);
    sumSheet.appendRow([TextCellValue('Tiền móc treo ban đầu'), DoubleCellValue(summary.initialHookCost)]);
    sumSheet.appendRow([TextCellValue('Chi phí điện máy bơm lũy kế'), DoubleCellValue(summary.electricityCost)]);
    sumSheet.appendRow([TextCellValue('Thay chậu mới'), DoubleCellValue(summary.replacePotCost)]);
    sumSheet.appendRow([TextCellValue('Thay móc treo mới'), DoubleCellValue(summary.replaceHookCost)]);
    sumSheet.appendRow([TextCellValue('Phân bón (FIFO)'), DoubleCellValue(summary.fertilizerCost)]);
    sumSheet.appendRow([TextCellValue('Thuốc BVTV (FIFO)'), DoubleCellValue(summary.pesticideCost)]);
    sumSheet.appendRow([TextCellValue('TỔNG GIÁ VỐN HIỆN TẠI'), DoubleCellValue(summary.totalCost)]);

    final txSheet = excel['Lich_Su_Giao_Dich'];
    txSheet.appendRow([
      TextCellValue('Mã GD'),
      TextCellValue('Ngày'),
      TextCellValue('Loại chi phí'),
      TextCellValue('Số tiền (VNĐ)'),
      TextCellValue('Nội dung'),
      TextCellValue('Trạng thái'),
    ]);

    for (final tx in transactions) {
      if (fromDate != null && fromDate.isNotEmpty && tx.txDate.compareTo(fromDate) < 0) continue;
      if (toDate != null && toDate.isNotEmpty && tx.txDate.compareTo(toDate) > 0) continue;
      txSheet.appendRow([
        TextCellValue(tx.txId),
        TextCellValue(tx.txDate),
        TextCellValue(AppConstants.txTypeLabel(tx.txType)),
        DoubleCellValue(tx.amount),
        TextCellValue(tx.description),
        TextCellValue(tx.isReversed ? 'Đã hủy bằng GD đảo' : 'Hiệu lực'),
      ]);
    }

    final bytes = excel.encode();
    if (bytes == null) throw Exception('Không thể tạo file Excel.');

    final dir = await getApplicationDocumentsDirectory();
    final exportDir = Directory(p.join(dir.path, 'exports'));
    if (!await exportDir.exists()) await exportDir.create(recursive: true);

    final safe = CodeGenerator.safeFileName('${orchid.maCay}_${orchid.maChau}');
    final stamp = DateFormat('yyyyMMdd_HHmm').format(DateTime.now());
    final file = File(p.join(exportDir.path, 'GiaVon_${safe}_$stamp.xlsx'));
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }
}
