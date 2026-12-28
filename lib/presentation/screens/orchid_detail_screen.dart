import 'dart:io';
import 'package:barcode_widget/barcode_widget.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/care_log.dart';
import '../../data/models/orchid.dart';
import '../../providers/app_provider.dart';
import '../../services/qr_barcode_service.dart';
import '../widgets/care_log_dialog.dart';
import '../widgets/image_viewer_screen.dart';
import 'orchid_form_screen.dart';

class OrchidDetailScreen extends StatefulWidget {
  final String recordId;

  const OrchidDetailScreen({super.key, required this.recordId});

  @override
  State<OrchidDetailScreen> createState() => _OrchidDetailScreenState();
}

class _OrchidDetailScreenState extends State<OrchidDetailScreen> {
  List<CareLog> _careLogs = [];

  @override
  void initState() {
    super.initState();
    _loadLogs();
  }

  Future<void> _loadLogs() async {
    final logs = await context.read<AppProvider>().getCareLogs(widget.recordId);
    if (mounted) setState(() => _careLogs = logs);
  }

  Future<void> _confirmDelete(Orchid orchid) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Xác nhận xóa cây lan'),
        content: Text(
          'Bạn có chắc muốn xóa ${orchid.maCay} - Chậu ${orchid.maChau} (${orchid.tenCay})? Thao tác này sẽ đồng bộ lên Google Drive.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Hủy')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red.shade700),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Xóa'),
          ),
        ],
      ),
    );
    if (ok == true && mounted) {
      await context.read<AppProvider>().deleteOrchid(orchid.recordId);
      if (mounted) Navigator.pop(context);
    }
  }

  Future<void> _addImage(Orchid orchid, {required bool fromCamera}) async {
    final provider = context.read<AppProvider>();
    String selectedCat = AppConstants.imageCategories.first;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          title: const Text('Chọn loại ảnh'),
          content: DropdownButtonFormField<String>(
            value: selectedCat,
            items: AppConstants.imageCategories
                .map((e) => DropdownMenuItem(value: e, child: Text(e)))
                .toList(),
            onChanged: (v) {
              if (v != null) setDlgState(() => selectedCat = v);
            },
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Hủy')),
            ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Tiếp tục')),
          ],
        ),
      ),
    );
    if (confirmed != true) return;

    if (fromCamera) {
      final file = await provider.imageService.captureFromCamera(orchid.maCay);
      if (file != null) {
        await provider.addImageToOrchid(
          orchidId: orchid.recordId,
          maCay: orchid.maCay,
          file: file,
          loaiAnh: selectedCat,
        );
      }
    } else {
      final files = await provider.imageService.pickMultipleFromGallery(orchid.maCay);
      for (final f in files) {
        await provider.addImageToOrchid(
          orchidId: orchid.recordId,
          maCay: orchid.maCay,
          file: f,
          loaiAnh: selectedCat,
        );
      }
    }
  }

  Future<void> _showPrintDialog(Orchid orchid, {required bool includeBarcode}) async {
    LabelSizeOption selected = LabelSizeOption.medium60x40;
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          title: Text(includeBarcode ? 'In tem QR + Mã vạch' : 'In tem nhãn QR Code'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: LabelSizeOption.values
                .map(
                  (opt) => RadioListTile<LabelSizeOption>(
                    title: Text(opt.label),
                    value: opt,
                    groupValue: selected,
                    onChanged: (v) {
                      if (v != null) setDlgState(() => selected = v);
                    },
                  ),
                )
                .toList(),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Hủy')),
            ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('In ngay')),
          ],
        ),
      ),
    );

    if (ok == true && mounted) {
      await context.read<AppProvider>().qrBarcodeService.printOrchidLabel(
            orchid: orchid,
            sizeOption: selected,
            includeBarcode: includeBarcode,
          );
    }
  }

  Future<void> _shareOrchid(Orchid orchid) async {
    final provider = context.read<AppProvider>();
    final avatar = provider.avatarFor(orchid);
    final parent = provider.findOrchidById(orchid.parentId);
    final info = StringBuffer()
      ..writeln('🌿 LST ORCHID MANAGER')
      ..writeln('Mã cây: ${orchid.maCay}')
      ..writeln('Tên giống: ${orchid.tenCay}')
      ..writeln('Mã chậu: ${orchid.maChau}')
      ..writeln('Màu hoa: ${orchid.mauHoa}')
      ..writeln('Tình trạng: ${orchid.tinhTrang}')
      ..writeln('Vị trí: ${orchid.viTri}')
      ..writeln('Ngày sở hữu: ${AppFormatters.formatDateDisplay(orchid.ngaySoHuu)}')
      ..writeln('Nguồn gốc: ${orchid.nguonGoc}');
    if (parent != null) {
      info.writeln('Cây mẹ: ${parent.maCay} (${parent.maChau}) - ${parent.tenCay}');
    }
    info.writeln('Ghi chú: ${orchid.ghiChu}');

    if (avatar?.localPath != null && File(avatar!.localPath!).existsSync()) {
      await Share.shareXFiles([XFile(avatar.localPath!)], text: info.toString());
    } else {
      await Share.share(info.toString());
    }
  }

  /// Lưu trực tiếp PNG QR / Barcode (có sẵn Mã cây & Mã chậu bên dưới) vào Thư viện ảnh Android
  Future<void> _saveCodeToGallery(Orchid orchid, {required bool isBarcode}) async {
    final provider = context.read<AppProvider>();
    try {
      final file = isBarcode
          ? await provider.qrBarcodeService.saveBarcodeToGallery(orchid)
          : await provider.qrBarcodeService.saveQrToGallery(orchid);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Đã lưu ${isBarcode ? "Barcode" : "QR Code"} vào Thư viện ảnh (${AppConstants.galleryAlbumName})!',
          ),
          backgroundColor: AppTheme.primaryGreen,
          action: SnackBarAction(
            label: 'Chia sẻ',
            textColor: Colors.white,
            onPressed: () {
              Share.shareXFiles(
                [XFile(file.path)],
                text: '${isBarcode ? "Barcode" : "QR Code"} - ${orchid.maCay} (${orchid.maChau})',
              );
            },
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Không thể lưu vào thư viện ảnh: $e'),
          backgroundColor: Colors.red.shade700,
        ),
      );
    }
  }

  Future<void> _openCareLogDialog(Orchid orchid) async {
    final res = await showDialog<CareLogResult>(
      context: context,
      builder: (_) => const CareLogDialog(),
    );
    if (res != null && mounted) {
      await context.read<AppProvider>().addCareLog(
            orchidId: orchid.recordId,
            maCay: orchid.maCay,
            ngayThucHien: res.ngayThucHien,
            loaiSuKien: res.loaiSuKien,
            noiDung: res.noiDung,
          );
      await _loadLogs();
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final orchid = provider.findOrchidById(widget.recordId);
    if (orchid == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Chi tiết cây lan')),
        body: const Center(child: Text('Không tìm thấy dữ liệu cây lan này.')),
      );
    }

    final images = provider.imagesFor(orchid.recordId);
    final avatar = provider.avatarFor(orchid);
    final parent = provider.findOrchidById(orchid.parentId);
    final children = provider.childrenOf(orchid.recordId);
    final otherPots = provider.potsWithSameCode(orchid.maCay, excludeRecordId: orchid.recordId);

    return Scaffold(
      appBar: AppBar(
        title: Text('${orchid.maCay} • ${orchid.maChau}'),
        actions: [
          IconButton(
            tooltip: 'Chia sẻ',
            icon: const Icon(Icons.share),
            onPressed: () => _shareOrchid(orchid),
          ),
          IconButton(
            tooltip: 'Chỉnh sửa',
            icon: const Icon(Icons.edit),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => OrchidFormScreen(existingOrchid: orchid)),
            ),
          ),
          IconButton(
            tooltip: 'Xóa cây',
            icon: const Icon(Icons.delete_outline),
            onPressed: () => _confirmDelete(orchid),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          // Ảnh lớn đại diện
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: GestureDetector(
              onTap: avatar != null
                  ? () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => ImageViewerScreen(image: avatar)),
                      )
                  : null,
              child: Container(
                height: 240,
                width: double.infinity,
                color: AppTheme.lightGreenSurface,
                child: (avatar?.localPath != null && File(avatar!.localPath!).existsSync())
                    ? Image.file(File(avatar.localPath!), fit: BoxFit.cover)
                    : const Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.local_florist, size: 64, color: AppTheme.primaryGreen),
                          SizedBox(height: 8),
                          Text('Chưa có ảnh đại diện', style: TextStyle(color: AppTheme.textMuted)),
                        ],
                      ),
              ),
            ),
          ),
          const SizedBox(height: 12),

          Text(
            orchid.tenCay,
            style: const TextStyle(fontSize: 21, fontWeight: FontWeight.bold, color: AppTheme.textDark),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              Chip(
                avatar: const Icon(Icons.qr_code, size: 16, color: AppTheme.primaryGreen),
                label: Text(orchid.maCay),
                backgroundColor: AppTheme.lightGreenSurface,
              ),
              Chip(
                avatar: const Icon(Icons.yard_outlined, size: 16, color: AppTheme.primaryGreen),
                label: Text('Chậu: ${orchid.maChau}'),
                backgroundColor: AppTheme.lightGreenSurface,
              ),
              Chip(
                label: Text(orchid.tinhTrang),
                backgroundColor: Colors.green.shade50,
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Album ảnh
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text('Album hình ảnh (${images.length})',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                      const Spacer(),
                      IconButton(
                        tooltip: 'Chụp thêm ảnh',
                        icon: const Icon(Icons.camera_alt, color: AppTheme.primaryGreen),
                        onPressed: () => _addImage(orchid, fromCamera: true),
                      ),
                      IconButton(
                        tooltip: 'Thêm từ thư viện',
                        icon: const Icon(Icons.add_photo_alternate, color: AppTheme.primaryGreen),
                        onPressed: () => _addImage(orchid, fromCamera: false),
                      ),
                    ],
                  ),
                  if (images.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 10),
                      child: Text('Chưa có ảnh nào. Bấm biểu tượng máy ảnh để thêm.',
                          style: TextStyle(color: AppTheme.textMuted)),
                    )
                  else
                    SizedBox(
                      height: 112,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: images.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 8),
                        itemBuilder: (_, idx) {
                          final img = images[idx];
                          final exists = img.localPath != null && File(img.localPath!).existsSync();
                          return GestureDetector(
                            onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(builder: (_) => ImageViewerScreen(image: img)),
                            ),
                            onLongPress: () => showModalBottomSheet(
                              context: context,
                              builder: (ctx) => SafeArea(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    ListTile(
                                      leading: const Icon(Icons.star, color: AppTheme.primaryGreen),
                                      title: const Text('Đặt làm ảnh đại diện'),
                                      onTap: () async {
                                        Navigator.pop(ctx);
                                        await provider.setAvatarImage(orchid.recordId, img.imageId);
                                      },
                                    ),
                                    ListTile(
                                      leading: const Icon(Icons.delete, color: Colors.red),
                                      title: const Text('Xóa ảnh này'),
                                      onTap: () async {
                                        Navigator.pop(ctx);
                                        await provider.deleteImage(img);
                                      },
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            child: Stack(
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(10),
                                  child: exists
                                      ? Image.file(File(img.localPath!), width: 104, height: 104, fit: BoxFit.cover)
                                      : Container(
                                          width: 104,
                                          height: 104,
                                          color: Colors.grey.shade200,
                                          child: const Icon(Icons.cloud_download),
                                        ),
                                ),
                                if (img.isAvatar)
                                  const Positioned(
                                    top: 4,
                                    left: 4,
                                    child: CircleAvatar(
                                      radius: 10,
                                      backgroundColor: AppTheme.primaryGreen,
                                      child: Icon(Icons.star, size: 12, color: Colors.white),
                                    ),
                                  ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          // Mối quan hệ phả hệ (Cây mẹ, Cây con, Các chậu cùng mã cây)
          if (parent != null || children.isNotEmpty || otherPots.isNotEmpty) ...[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Mối quan hệ & Chậu cùng loại',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                    const Divider(),
                    if (parent != null)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const CircleAvatar(
                          backgroundColor: AppTheme.lightGreenSurface,
                          child: Icon(Icons.account_tree, color: AppTheme.primaryGreen, size: 20),
                        ),
                        title: const Text('Cây mẹ (Cây gốc)', style: TextStyle(fontSize: 12, color: AppTheme.textMuted)),
                        subtitle: Text(
                          '${parent.maCay} • Chậu ${parent.maChau} — ${parent.tenCay}',
                          style: const TextStyle(fontWeight: FontWeight.w600, color: AppTheme.textDark),
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => OrchidDetailScreen(recordId: parent.recordId)),
                        ),
                      ),
                    if (children.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text('Các cây con (${children.length}):',
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppTheme.primaryGreen)),
                      ...children.map(
                        (child) => ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.subdirectory_arrow_right, color: AppTheme.secondaryGreen),
                          title: Text('${child.maCay} • Chậu ${child.maChau}'),
                          subtitle: Text(child.tenCay, maxLines: 1, overflow: TextOverflow.ellipsis),
                          trailing: const Icon(Icons.chevron_right, size: 18),
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => OrchidDetailScreen(recordId: child.recordId)),
                          ),
                        ),
                      ),
                    ],
                    if (otherPots.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text('Chậu khác cùng mã ${orchid.maCay} (${otherPots.length}):',
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppTheme.textMuted)),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: otherPots
                            .map(
                              (p) => ActionChip(
                                avatar: const Icon(Icons.yard_outlined, size: 16, color: AppTheme.primaryGreen),
                                label: Text('Chậu ${p.maChau}'),
                                onPressed: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(builder: (_) => OrchidDetailScreen(recordId: p.recordId)),
                                ),
                              ),
                            )
                            .toList(),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],

          // Thông tin hồ sơ đầy đủ (hiển thị tất cả các trường đã nhập)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Thông tin hồ sơ đầy đủ', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                  const Divider(),
                  _InfoRow('Mã cây', orchid.maCay),
                  _InfoRow('Mã chậu', orchid.maChau),
                  _InfoRow('Tên giống lan', orchid.tenCay),
                  _InfoRow('Tình trạng', orchid.tinhTrang),
                  _InfoRow('Màu hoa', orchid.mauHoa.isEmpty ? 'Chưa cập nhật' : orchid.mauHoa),
                  _InfoRow(
                    'Mối quan hệ',
                    parent != null
                        ? 'Con của ${parent.maCay} (${parent.maChau}) - ${parent.tenCay}'
                        : 'Không có (Cây gốc độc lập)',
                  ),
                  _InfoRow('Ngày sở hữu', AppFormatters.formatDateDisplay(orchid.ngaySoHuu)),
                  _InfoRow('Ngày nở hoa', AppFormatters.formatDateDisplay(orchid.ngayNoHoa)),
                  _InfoRow('Nguồn gốc', orchid.nguonGoc.isEmpty ? 'Chưa cập nhật' : orchid.nguonGoc),
                  _InfoRow('Giá mua', AppFormatters.formatCurrency(orchid.giaMua)),
                  _InfoRow('Vị trí đặt chậu', orchid.viTri.isEmpty ? 'Chưa cập nhật' : orchid.viTri),
                  _InfoRow('Ghi chú', orchid.ghiChu.isEmpty ? 'Không có' : orchid.ghiChu),
                  _InfoRow('Mã QR / Barcode', orchid.qrCodeValue),
                  _InfoRow('Ngày tạo hồ sơ', AppFormatters.formatDateTimeDisplay(orchid.createdAt)),
                  _InfoRow('Cập nhật gần nhất', AppFormatters.formatDateTimeDisplay(orchid.updatedAt)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          // QR Code & Barcode Code 128 + Lưu vào Thư viện ảnh
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                children: [
                  const Text('QR Code & Mã vạch Code 128',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                  const SizedBox(height: 12),
                  QrImageView(
                    data: orchid.qrCodeValue,
                    version: QrVersions.auto,
                    size: 165,
                    backgroundColor: Colors.white,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Mã cây: ${orchid.maCay}',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5, color: AppTheme.primaryGreen),
                  ),
                  Text(
                    'Mã chậu: ${orchid.maChau}',
                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: AppTheme.textDark),
                  ),
                  const SizedBox(height: 14),
                  BarcodeWidget(
                    barcode: Barcode.code128(),
                    data: orchid.qrCodeValue,
                    width: 240,
                    height: 62,
                    drawText: false,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Mã cây: ${orchid.maCay}  |  Mã chậu: ${orchid.maChau}',
                    style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: AppTheme.textDark),
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    alignment: WrapAlignment.center,
                    children: [
                      ElevatedButton.icon(
                        onPressed: () => _showPrintDialog(orchid, includeBarcode: false),
                        icon: const Icon(Icons.print, size: 18),
                        label: const Text('In tem QR'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => _showPrintDialog(orchid, includeBarcode: true),
                        icon: const Icon(Icons.qr_code_2, size: 18),
                        label: const Text('In QR + Barcode'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => _saveCodeToGallery(orchid, isBarcode: false),
                        icon: const Icon(Icons.save_alt, size: 18),
                        label: const Text('Lưu QR vào Thư viện'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => _saveCodeToGallery(orchid, isBarcode: true),
                        icon: const Icon(Icons.view_week, size: 18),
                        label: const Text('Lưu Barcode vào Thư viện'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          // Lịch sử chăm sóc & ra hoa
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Text('Lịch sử chăm sóc & ra hoa',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                      const Spacer(),
                      TextButton.icon(
                        onPressed: () => _openCareLogDialog(orchid),
                        icon: const Icon(Icons.add_circle_outline, size: 18),
                        label: const Text('Ghi nhận'),
                      ),
                    ],
                  ),
                  if (_careLogs.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 8),
                      child: Text('Chưa có lịch sử chăm sóc.', style: TextStyle(color: AppTheme.textMuted)),
                    )
                  else
                    ..._careLogs.map(
                      (log) => ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const CircleAvatar(
                          backgroundColor: AppTheme.lightGreenSurface,
                          child: Icon(Icons.event_note, color: AppTheme.primaryGreen, size: 18),
                        ),
                        title: Text(
                          '${log.loaiSuKien} • ${AppFormatters.formatDateDisplay(log.ngayThucHien)}',
                          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
                        ),
                        subtitle: log.noiDung.isNotEmpty ? Text(log.noiDung) : null,
                        trailing: IconButton(
                          icon: const Icon(Icons.delete_outline, size: 18, color: Colors.grey),
                          onPressed: () async {
                            await provider.deleteCareLog(log);
                            await _loadLogs();
                          },
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;

  const _InfoRow(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 118,
            child: Text(label, style: const TextStyle(color: AppTheme.textMuted, fontSize: 13.5)),
          ),
          Expanded(
            child: Text(value, style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 14)),
          ),
        ],
      ),
    );
  }
}
