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
import '../../data/models/cost_transaction.dart';
import '../../data/models/orchid.dart';
import '../../providers/app_provider.dart';
import '../../services/qr_barcode_service.dart';
import '../widgets/care_log_dialog.dart';
import '../widgets/cost_charts.dart';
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
  String? _costFromDate;
  String? _costToDate;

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
    final summary = provider.costSummaryForOrchid(orchid.recordId);
    final info = StringBuffer()
      ..writeln('🌿 LST ORCHID MANAGER')
      ..writeln('Mã cây: ${orchid.maCay}')
      ..writeln('Tên giống: ${orchid.tenCay}')
      ..writeln('Mã chậu: ${orchid.maChau}')
      ..writeln('Màu hoa: ${orchid.mauHoa}')
      ..writeln('Tình trạng: ${orchid.tinhTrang}')
      ..writeln('Vị trí: ${orchid.viTri}')
      ..writeln('Tổng giá vốn: ${AppFormatters.formatVnd(summary.totalCost)}')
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
        SnackBar(content: Text('Không thể lưu vào thư viện ảnh: $e'), backgroundColor: Colors.red.shade700),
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

  /// Dialog tách nhanh 1 hoặc nhiều cây con từ cây mẹ hiện tại (phân bổ đều giá vốn còn lại)
  Future<void> _showPropagateDialog(Orchid parent) async {
    final provider = context.read<AppProvider>();
    final countCtrl = TextEditingController(text: '2');
    final potCtrl = TextEditingController(text: '0');
    final hookCtrl = TextEditingController(text: '0');
    final noteCtrl = TextEditingController();
    DateTime propDate = DateTime.now();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) {
          final rem = provider.remainingBaseCostForOrchid(parent.recordId);
          return AlertDialog(
            title: Text('Tách cây con từ ${parent.maCay}'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Giá vốn gốc còn lại cây mẹ: ${AppFormatters.formatVnd(rem)}',
                      style: const TextStyle(fontWeight: FontWeight.bold, color: AppTheme.primaryGreen)),
                  const SizedBox(height: 8),
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Ngày tách cây con'),
                    subtitle: Text(AppFormatters.formatDateDisplay(AppFormatters.formatDateIso(propDate))),
                    trailing: const Icon(Icons.calendar_today, size: 18),
                    onTap: () async {
                      final picked = await showDatePicker(
                        context: ctx,
                        initialDate: propDate,
                        firstDate: DateTime(2015),
                        lastDate: DateTime(2100),
                        locale: const Locale('vi', 'VN'),
                      );
                      if (picked != null) setDlg(() => propDate = picked);
                    },
                  ),
                  TextField(
                    controller: countCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Số lượng cây con tách đợt này *'),
                    onChanged: (_) => setDlg(() {}),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppTheme.lightGreenSurface,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      'Giá vốn gốc mỗi cây con: 0 đ (không khấu trừ cây mẹ)\n'
                      'Cây mẹ giữ nguyên: ${AppFormatters.formatVnd(rem)}',
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: potCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Tiền chậu mỗi cây con (VNĐ)'),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: hookCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Tiền móc treo mỗi cây con (VNĐ)'),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: noteCtrl,
                    decoration: const InputDecoration(labelText: 'Ghi chú đợt nhân giống'),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Hủy')),
              ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Xác nhận tách')),
            ],
          );
        },
      ),
    );

    if (ok == true && mounted) {
      try {
        await provider.propagateMultipleChildren(
          parent: parent,
          propagationDate: AppFormatters.formatDateIso(propDate),
          childCount: int.tryParse(countCtrl.text) ?? 1,
          potCostPerChild: double.tryParse(potCtrl.text) ?? 0,
          hookCostPerChild: double.tryParse(hookCtrl.text) ?? 0,
          note: noteCtrl.text.trim(),
        );
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Đã tách cây con thành công (giá vốn gốc cây con = 0 đ)!'),
            backgroundColor: AppTheme.primaryGreen,
          ),
        );
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$e'), backgroundColor: Colors.red.shade700),
        );
      }
    }
  }

  /// Dialog ghi nhận chi phí phát sinh (Thay chậu mới / Thay móc treo mới)
  Future<void> _showAddIncurredCostDialog(Orchid orchid) async {
    String txType = AppConstants.txReplacePot;
    DateTime txDate = DateTime.now();
    final amountCtrl = TextEditingController();
    final descCtrl = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('Ghi nhận thay chậu / thay móc'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  value: txType,
                  decoration: const InputDecoration(labelText: 'Loại chi phí phát sinh'),
                  items: const [
                    DropdownMenuItem(value: AppConstants.txReplacePot, child: Text('Thay chậu mới')),
                    DropdownMenuItem(value: AppConstants.txReplaceHook, child: Text('Thay móc treo mới')),
                  ],
                  onChanged: (v) {
                    if (v != null) setDlg(() => txType = v);
                  },
                ),
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Ngày phát sinh'),
                  subtitle: Text(AppFormatters.formatDateDisplay(AppFormatters.formatDateIso(txDate))),
                  trailing: const Icon(Icons.calendar_today, size: 18),
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: ctx,
                      initialDate: txDate,
                      firstDate: DateTime(2015),
                      lastDate: DateTime(2100),
                      locale: const Locale('vi', 'VN'),
                    );
                    if (picked != null) setDlg(() => txDate = picked);
                  },
                ),
                TextField(
                  controller: amountCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Số tiền (VNĐ) *'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: descCtrl,
                  decoration: const InputDecoration(labelText: 'Nội dung / ghi chú', hintText: 'VD: Chậu gỗ căm xe phi 25'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Hủy')),
            ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Lưu giao dịch')),
          ],
        ),
      ),
    );

    if (ok == true && mounted) {
      try {
        final amount = double.tryParse(amountCtrl.text.replaceAll(RegExp(r'[^0-9.]'), '')) ?? 0;
        await context.read<AppProvider>().addIncurredCost(
              orchid: orchid,
              txDate: AppFormatters.formatDateIso(txDate),
              txType: txType,
              amount: amount,
              description: descCtrl.text.trim().isEmpty
                  ? AppConstants.txTypeLabel(txType)
                  : descCtrl.text.trim(),
            );
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Đã ghi nhận chi phí vào giá vốn cây!'), backgroundColor: AppTheme.primaryGreen),
        );
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$e'), backgroundColor: Colors.red.shade700),
        );
      }
    }
  }

  Future<void> _confirmReverseTx(CostTransaction tx) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Hủy bằng giao dịch đảo'),
        content: Text(
          'Hủy giao dịch "${AppConstants.txTypeLabel(tx.txType)}" (${AppFormatters.formatVnd(tx.amount)})?\n'
          'Hệ thống sẽ tạo 1 giao dịch đảo giá trị âm (và tự hoàn kho FIFO nếu là phân bón/thuốc) mà không xóa lịch sử.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Đóng')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red.shade700),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Xác nhận hủy'),
          ),
        ],
      ),
    );
    if (ok == true && mounted) {
      try {
        await context.read<AppProvider>().reverseTransaction(tx);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Đã tạo giao dịch đảo và cập nhật lại giá vốn!'), backgroundColor: AppTheme.primaryGreen),
        );
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$e'), backgroundColor: Colors.red.shade700),
        );
      }
    }
  }

  Future<void> _pickCostFilterDate({required bool isFrom}) async {
    final cur = isFrom ? _costFromDate : _costToDate;
    final init = (cur != null && cur.isNotEmpty) ? (DateTime.tryParse(cur) ?? DateTime.now()) : DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: init,
      firstDate: DateTime(2015),
      lastDate: DateTime(2100),
      locale: const Locale('vi', 'VN'),
    );
    if (picked != null) {
      setState(() {
        final iso = AppFormatters.formatDateIso(picked);
        if (isFrom) {
          _costFromDate = iso;
        } else {
          _costToDate = iso;
        }
      });
    }
  }

  Widget _buildCostTab(AppProvider provider, Orchid orchid) {
    final allTxs = provider.transactionsForOrchid(orchid.recordId);
    final summary = provider.costSummaryForOrchid(
      orchid.recordId,
      fromDate: _costFromDate,
      toDate: _costToDate,
    );
    final filteredTxs = allTxs.where((t) {
      if (_costFromDate != null && _costFromDate!.isNotEmpty && t.txDate.compareTo(_costFromDate!) < 0) return false;
      if (_costToDate != null && _costToDate!.isNotEmpty && t.txDate.compareTo(_costToDate!) > 0) return false;
      return true;
    }).toList();

    final total = summary.totalCost;
    String pct(double part) => total > 0 ? '${(part / total * 100).toStringAsFixed(1)}%' : '0%';

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        // Tổng giá vốn hiện tại
        Card(
          color: AppTheme.primaryGreen,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('TỔNG GIÁ VỐN HIỆN TẠI',
                    style: TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w600)),
                const SizedBox(height: 4),
                Text(
                  AppFormatters.formatVnd(total),
                  style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 6),
                Text(
                  'Ban đầu: ${pct(summary.initialTotal)} • Điện: ${pct(summary.electricityCost)} • Phát sinh: ${pct(summary.incurredTotal)}',
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),

        // Nút thao tác nhanh: Thay chậu/móc & Xuất Excel
        Row(
          children: [
            Expanded(
              child: ElevatedButton.icon(
                onPressed: () => _showAddIncurredCostDialog(orchid),
                icon: const Icon(Icons.add_card, size: 18),
                label: const Text('Thay chậu / móc'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () async {
                  final file = await provider.exportOrchidCostExcel(
                    orchid: orchid,
                    fromDate: _costFromDate,
                    toDate: _costToDate,
                  );
                  if (!mounted) return;
                  await Share.shareXFiles([XFile(file.path)], text: 'Báo cáo giá vốn ${orchid.maCay}');
                },
                icon: const Icon(Icons.table_view, size: 18),
                label: const Text('Xuất Excel'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),

        // Lọc từ ngày - đến ngày
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => _pickCostFilterDate(isFrom: true),
                icon: const Icon(Icons.date_range, size: 16),
                label: Text(_costFromDate == null ? 'Từ ngày' : AppFormatters.formatDateDisplay(_costFromDate)),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => _pickCostFilterDate(isFrom: false),
                icon: const Icon(Icons.date_range, size: 16),
                label: Text(_costToDate == null ? 'Đến ngày' : AppFormatters.formatDateDisplay(_costToDate)),
              ),
            ),
            if (_costFromDate != null || _costToDate != null)
              IconButton(
                icon: const Icon(Icons.clear, color: Colors.red),
                onPressed: () => setState(() {
                  _costFromDate = null;
                  _costToDate = null;
                }),
              ),
          ],
        ),
        const SizedBox(height: 10),

        // Chi tiết 3 nhóm chi phí
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Chi tiết cơ cấu giá vốn', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                const Divider(),
                _CostRow('1. Chi phí ban đầu', summary.initialTotal, pct(summary.initialTotal), isBold: true),
                _CostRow('   • Tiền mua cây ban đầu', summary.purchaseOrParentCost, pct(summary.purchaseOrParentCost)),
                _CostRow('   • Tiền chậu ban đầu', summary.initialPotCost, pct(summary.initialPotCost)),
                _CostRow('   • Tiền móc treo ban đầu', summary.initialHookCost, pct(summary.initialHookCost)),
                const Divider(height: 16),
                _CostRow('2. Chi phí điện lũy kế', summary.electricityCost, pct(summary.electricityCost), isBold: true),
                if (summary.monthlyElectricity.isNotEmpty)
                  Builder(
                    builder: (_) {
                      final sortedMonths = summary.monthlyElectricity.keys.toList()..sort();
                      final latestMonth = sortedMonths.last;
                      final latestVal = summary.monthlyElectricity[latestMonth] ?? 0;
                      return Padding(
                        padding: const EdgeInsets.only(left: 14, top: 2, bottom: 4),
                        child: Text(
                          'Theo tháng gần nhất: $latestMonth (${AppFormatters.formatVndDecimal(latestVal)})',
                          style: const TextStyle(fontSize: 11.5, color: AppTheme.textMuted),
                        ),
                      );
                    },
                  ),
                const Divider(height: 16),
                _CostRow('3. Chi phí phát sinh', summary.incurredTotal, pct(summary.incurredTotal), isBold: true),
                _CostRow('   • Thay chậu mới', summary.replacePotCost, pct(summary.replacePotCost)),
                _CostRow('   • Thay móc treo mới', summary.replaceHookCost, pct(summary.replaceHookCost)),
                _CostRow('   • Phân bón (FIFO)', summary.fertilizerCost, pct(summary.fertilizerCost)),
                _CostRow('   • Thuốc BVTV (FIFO)', summary.pesticideCost, pct(summary.pesticideCost)),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),

        // Biểu đồ cơ cấu chi phí
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Biểu đồ cơ cấu chi phí', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                const SizedBox(height: 12),
                CostDonutChart(
                  slices: [
                    ChartSlice(label: 'Mua/Vốn mẹ', value: summary.purchaseOrParentCost, color: const Color(0xFF1B5E20)),
                    ChartSlice(
                      label: 'Chậu & móc',
                      value: summary.initialPotCost + summary.initialHookCost + summary.replacePotCost + summary.replaceHookCost,
                      color: const Color(0xFF00897B),
                    ),
                    ChartSlice(label: 'Điện bơm', value: summary.electricityCost, color: const Color(0xFF1E88E5)),
                    ChartSlice(label: 'Phân bón', value: summary.fertilizerCost, color: const Color(0xFFFB8C00)),
                    ChartSlice(label: 'Thuốc BVTV', value: summary.pesticideCost, color: const Color(0xFFE53935)),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),

        // Biểu đồ chi phí theo thời gian
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Biểu đồ chi phí theo tháng', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                const SizedBox(height: 12),
                CostBarChart(data: summary.monthlyCosts),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),

        // Lịch sử giao dịch sổ cái
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Lịch sử giao dịch (${filteredTxs.length})',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                const Divider(),
                if (filteredTxs.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Text('Chưa có giao dịch chi phí nào.', style: TextStyle(color: AppTheme.textMuted)),
                  )
                else
                  ...filteredTxs.map((tx) {
                    final isNeg = tx.amount < 0;
                    final canReverse = !tx.isReversed && tx.txType != AppConstants.txReversal;
                    return ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        '${AppConstants.txTypeLabel(tx.txType)} • ${AppFormatters.formatDateDisplay(tx.txDate)}',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                          decoration: tx.isReversed ? TextDecoration.lineThrough : null,
                          color: tx.isReversed ? Colors.grey : AppTheme.textDark,
                        ),
                      ),
                      subtitle: Text(
                        tx.description.isEmpty ? 'Mã GD: ${tx.txId.substring(0, 8)}' : tx.description,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 11.5),
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '${isNeg ? "" : "+"}${AppFormatters.formatVndDecimal(tx.amount)}',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 12.5,
                              color: isNeg ? Colors.red.shade700 : AppTheme.primaryGreen,
                            ),
                          ),
                          if (canReverse)
                            IconButton(
                              tooltip: 'Hủy bằng giao dịch đảo',
                              icon: const Icon(Icons.undo, size: 18, color: Colors.orange),
                              onPressed: () => _confirmReverseTx(tx),
                            ),
                        ],
                      ),
                    );
                  }),
              ],
            ),
          ),
        ),
        const SizedBox(height: 24),
      ],
    );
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
    final propHistory = provider.propagationHistoryForParent(orchid.recordId);

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text('${orchid.maCay} • ${orchid.maChau}'),
          actions: [
            IconButton(tooltip: 'Chia sẻ', icon: const Icon(Icons.share), onPressed: () => _shareOrchid(orchid)),
            IconButton(
              tooltip: 'Chỉnh sửa',
              icon: const Icon(Icons.edit),
              onPressed: () async {
                await Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => OrchidFormScreen(existingOrchid: orchid)),
                );
                if (mounted) await _loadLogs();
              },
            ),
            IconButton(tooltip: 'Xóa cây', icon: const Icon(Icons.delete_outline), onPressed: () => _confirmDelete(orchid)),
          ],
          bottom: const TabBar(
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            indicatorColor: Colors.white,
            tabs: [
              Tab(icon: Icon(Icons.local_florist, size: 18), text: 'Hồ sơ & Chăm sóc'),
              Tab(icon: Icon(Icons.account_balance_wallet, size: 18), text: 'Chi phí & Giá vốn'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            // TAB 1: HỒ SƠ & CHĂM SÓC (Giữ nguyên đầy đủ V1.4 + Nút Tách cây con & Lịch sử nhân giống)
            ListView(
              padding: const EdgeInsets.all(14),
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: GestureDetector(
                    onTap: avatar != null
                        ? () => Navigator.push(context, MaterialPageRoute(builder: (_) => ImageViewerScreen(image: avatar)))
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

                Text(orchid.tenCay,
                    style: const TextStyle(fontSize: 21, fontWeight: FontWeight.bold, color: AppTheme.textDark)),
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
                    Chip(label: Text(orchid.tinhTrang), backgroundColor: Colors.green.shade50),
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

                // Mối quan hệ phả hệ & Tách cây con
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Expanded(
                              child: Text('Phả hệ & Nhân giống',
                                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                            ),
                            TextButton.icon(
                              onPressed: () => _showPropagateDialog(orchid),
                              icon: const Icon(Icons.call_split, size: 18),
                              label: const Text('Tách cây con'),
                            ),
                          ],
                        ),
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
                          const SizedBox(height: 4),
                          Text('Các cây con (${children.length}):',
                              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppTheme.primaryGreen)),
                          ...children.map(
                            (child) => ListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              leading: const Icon(Icons.subdirectory_arrow_right, color: AppTheme.secondaryGreen),
                              title: Text('${child.maCay} • Chậu ${child.maChau}'),
                              subtitle: Text(
                                '${child.tenCay}${child.allocatedParentCost > 0 ? " • Vốn nhận: ${AppFormatters.formatVnd(child.allocatedParentCost)}" : ""}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              trailing: const Icon(Icons.chevron_right, size: 18),
                              onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute(builder: (_) => OrchidDetailScreen(recordId: child.recordId)),
                              ),
                            ),
                          ),
                        ],
                        if (propHistory.isNotEmpty) ...[
                          const Divider(),
                          const Text('Lịch sử đợt tách cây con:',
                              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                          ...propHistory.map(
                            (b) => Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(
                                '• ${AppFormatters.formatDateDisplay(b.propagationDate)}: Tách ${b.childCount} cây con '
                                '(Giá vốn cây con: ${AppFormatters.formatVnd(b.allocatedPerPlant)}/cây)',
                                style: const TextStyle(fontSize: 12, color: AppTheme.textMuted),
                              ),
                            ),
                          ),
                        ],
                        if (otherPots.isNotEmpty) ...[
                          const SizedBox(height: 8),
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
                        if (parent == null && children.isEmpty && otherPots.isEmpty)
                          const Text('Cây gốc độc lập. Bấm "Tách cây con" khi nhân giống để phân bổ giá vốn tự động.',
                              style: TextStyle(fontSize: 12.5, color: AppTheme.textMuted)),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),

                // Thông tin hồ sơ đầy đủ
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
                        if (orchid.propagationDate != null)
                          _InfoRow('Ngày tách cây con', AppFormatters.formatDateDisplay(orchid.propagationDate)),
                        _InfoRow('Ngày sở hữu', AppFormatters.formatDateDisplay(orchid.ngaySoHuu)),
                        _InfoRow('Ngày nở hoa', AppFormatters.formatDateDisplay(orchid.ngayNoHoa)),
                        _InfoRow('Nguồn gốc', orchid.nguonGoc.isEmpty ? 'Chưa cập nhật' : orchid.nguonGoc),
                        _InfoRow('Tiền mua cây', AppFormatters.formatCurrency(orchid.giaMua)),
                        _InfoRow('Tiền chậu ban đầu', AppFormatters.formatCurrency(orchid.initialPotCost)),
                        _InfoRow('Tiền móc ban đầu', AppFormatters.formatCurrency(orchid.initialHookCost)),
                        if (orchid.allocatedParentCost > 0)
                          _InfoRow('Vốn phân bổ từ mẹ', AppFormatters.formatVnd(orchid.allocatedParentCost)),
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

                // QR Code & Barcode Code 128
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

            // TAB 2: CHI PHÍ & GIÁ VỐN
            _buildCostTab(provider, orchid),
          ],
        ),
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
            width: 122,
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

class _CostRow extends StatelessWidget {
  final String label;
  final double amount;
  final String pct;
  final bool isBold;

  const _CostRow(this.label, this.amount, this.pct, {this.isBold = false});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3.5),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: isBold ? 13.5 : 12.5,
                fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
                color: isBold ? AppTheme.textDark : AppTheme.textMuted,
              ),
            ),
          ),
          Text(
            AppFormatters.formatVnd(amount),
            style: TextStyle(
              fontSize: isBold ? 13.5 : 12.5,
              fontWeight: isBold ? FontWeight.bold : FontWeight.w500,
              color: isBold ? AppTheme.primaryGreen : AppTheme.textDark,
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 44,
            child: Text(
              pct,
              textAlign: TextAlign.right,
              style: const TextStyle(fontSize: 11.5, color: AppTheme.textMuted),
            ),
          ),
        ],
      ),
    );
  }
}
