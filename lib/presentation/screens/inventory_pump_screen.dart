import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/orchid.dart';
import '../../data/models/supply_item.dart';
import '../../providers/app_provider.dart';

class InventoryPumpScreen extends StatefulWidget {
  final int initialTab;

  const InventoryPumpScreen({super.key, this.initialTab = 0});

  @override
  State<InventoryPumpScreen> createState() => _InventoryPumpScreenState();
}

class _InventoryPumpScreenState extends State<InventoryPumpScreen> {
  String _elecViewMode = 'day'; // day | month | year

  // ==================== DIALOG THÊM DANH MỤC VẬT TƯ ====================
  Future<void> _showAddItemDialog(String category) async {
    final isPest = category == AppConstants.categoryPesticide;
    final codeCtrl = TextEditingController();
    final nameCtrl = TextEditingController();
    final ingredientCtrl = TextEditingController();
    final specCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    final units = isPest ? AppConstants.pesticideUnits : AppConstants.fertilizerUnits;
    String selectedUnit = units.first;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: Text(isPest ? 'Thêm danh mục thuốc BVTV' : 'Thêm danh mục phân bón'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: codeCtrl,
                  textCapitalization: TextCapitalization.characters,
                  decoration: InputDecoration(
                    labelText: isPest ? 'Mã thuốc *' : 'Mã phân bón *',
                    hintText: isPest ? 'VD: TBV01' : 'VD: PB01',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: nameCtrl,
                  decoration: InputDecoration(
                    labelText: isPest ? 'Tên thuốc *' : 'Tên phân bón *',
                  ),
                ),
                if (isPest) ...[
                  const SizedBox(height: 10),
                  TextField(
                    controller: ingredientCtrl,
                    decoration: const InputDecoration(labelText: 'Hoạt chất'),
                  ),
                ],
                const SizedBox(height: 10),
                TextField(
                  controller: specCtrl,
                  decoration: const InputDecoration(labelText: 'Quy cách', hintText: 'VD: Lọ 100ml, Gói 500g'),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  value: selectedUnit,
                  decoration: const InputDecoration(labelText: 'Đơn vị tính (không tự quy đổi g/ml)'),
                  items: units.map((u) => DropdownMenuItem(value: u, child: Text(u))).toList(),
                  onChanged: (v) {
                    if (v != null) setDlg(() => selectedUnit = v);
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: noteCtrl,
                  decoration: const InputDecoration(labelText: 'Ghi chú'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Hủy')),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Lưu'),
            ),
          ],
        ),
      ),
    );

    if (ok == true && mounted) {
      if (codeCtrl.text.trim().isEmpty || nameCtrl.text.trim().isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Vui lòng nhập đầy đủ mã và tên vật tư.')),
        );
        return;
      }
      await context.read<AppProvider>().addSupplyItem(
            itemCode: codeCtrl.text,
            itemName: nameCtrl.text,
            category: category,
            activeIngredient: ingredientCtrl.text,
            specification: specCtrl.text,
            unit: selectedUnit,
            note: noteCtrl.text,
          );
    }
  }

  // ==================== DIALOG NHẬP KHO LÔ MỚI ====================
  Future<void> _showImportBatchDialog(SupplyItem item) async {
    final qtyCtrl = TextEditingController();
    final priceCtrl = TextEditingController();
    final supplierCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    DateTime importDate = DateTime.now();
    DateTime? expiryDate;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) {
          final q = double.tryParse(qtyCtrl.text.replaceAll(',', '.')) ?? 0;
          final p = double.tryParse(priceCtrl.text.replaceAll(RegExp(r'[^0-9.]'), '')) ?? 0;
          final unitCost = q > 0 ? p / q : 0.0;

          return AlertDialog(
            title: Text('Nhập kho: ${item.itemName}'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Ngày nhập'),
                    subtitle: Text(AppFormatters.formatDateDisplay(AppFormatters.formatDateIso(importDate))),
                    trailing: const Icon(Icons.calendar_today, size: 18),
                    onTap: () async {
                      final picked = await showDatePicker(
                        context: ctx,
                        initialDate: importDate,
                        firstDate: DateTime(2015),
                        lastDate: DateTime(2100),
                        locale: const Locale('vi', 'VN'),
                      );
                      if (picked != null) setDlg(() => importDate = picked);
                    },
                  ),
                  TextField(
                    controller: qtyCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(labelText: 'Khối lượng nhập (${item.unit}) *'),
                    onChanged: (_) => setDlg(() {}),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: priceCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Tổng giá mua lô (VNĐ) *'),
                    onChanged: (_) => setDlg(() {}),
                  ),
                  const SizedBox(height: 6),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Đơn giá nhập: ${AppFormatters.formatVndDecimal(unitCost)} / ${item.unit}',
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppTheme.primaryGreen),
                    ),
                  ),
                  const SizedBox(height: 8),
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Hạn sử dụng'),
                    subtitle: Text(
                      expiryDate == null
                          ? 'Chưa chọn'
                          : AppFormatters.formatDateDisplay(AppFormatters.formatDateIso(expiryDate!)),
                    ),
                    trailing: const Icon(Icons.event, size: 18),
                    onTap: () async {
                      final picked = await showDatePicker(
                        context: ctx,
                        initialDate: expiryDate ?? DateTime.now().add(const Duration(days: 365)),
                        firstDate: DateTime(2020),
                        lastDate: DateTime(2100),
                        locale: const Locale('vi', 'VN'),
                      );
                      if (picked != null) setDlg(() => expiryDate = picked);
                    },
                  ),
                  TextField(
                    controller: supplierCtrl,
                    decoration: const InputDecoration(labelText: 'Nhà cung cấp'),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: noteCtrl,
                    decoration: const InputDecoration(labelText: 'Ghi chú'),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Hủy')),
              ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Nhập kho')),
            ],
          );
        },
      ),
    );

    if (ok == true && mounted) {
      try {
        final q = double.tryParse(qtyCtrl.text.replaceAll(',', '.')) ?? 0;
        final p = double.tryParse(priceCtrl.text.replaceAll(RegExp(r'[^0-9.]'), '')) ?? 0;
        await context.read<AppProvider>().importSupplyBatch(
              itemId: item.itemId,
              importDate: AppFormatters.formatDateIso(importDate),
              quantityIn: q,
              totalPurchasePrice: p,
              expiryDate: expiryDate != null ? AppFormatters.formatDateIso(expiryDate!) : null,
              supplier: supplierCtrl.text,
              note: noteCtrl.text,
            );
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Đã nhập kho thành công!'), backgroundColor: AppTheme.primaryGreen),
        );
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$e'), backgroundColor: Colors.red.shade700),
        );
      }
    }
  }

  // ==================== DIALOG XUẤT KHO FIFO CHO 1 HOẶC NHIỀU CÂY ====================
  Future<void> _showUseSupplyDialog(SupplyItem item) async {
    final provider = context.read<AppProvider>();
    final stock = provider.stockQuantityForSupply(item.itemId);
    if (stock <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Vật tư này đã hết tồn kho. Hãy nhập kho trước.')),
      );
      return;
    }

    final orchids = provider.orchids.where((o) => o.isActiveForElectricity).toList();
    if (orchids.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Chưa có cây lan nào để xuất kho sử dụng.')),
      );
      return;
    }

    DateTime usageDate = DateTime.now();
    final totalQtyCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    bool splitEqually = true;
    final selectedIds = <String>{};
    final customQtyCtrls = <String, TextEditingController>{};

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) {
          return AlertDialog(
            title: Text('Xuất FIFO: ${item.itemName}'),
            content: SizedBox(
              width: double.maxFinite,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Tồn kho hiện tại: ${AppFormatters.formatQty(stock)} ${item.unit}',
                      style: const TextStyle(fontWeight: FontWeight.bold, color: AppTheme.primaryGreen),
                    ),
                    const SizedBox(height: 8),
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Ngày sử dụng'),
                      subtitle: Text(AppFormatters.formatDateDisplay(AppFormatters.formatDateIso(usageDate))),
                      trailing: const Icon(Icons.calendar_today, size: 18),
                      onTap: () async {
                        final picked = await showDatePicker(
                          context: ctx,
                          initialDate: usageDate,
                          firstDate: DateTime(2015),
                          lastDate: DateTime(2100),
                          locale: const Locale('vi', 'VN'),
                        );
                        if (picked != null) setDlg(() => usageDate = picked);
                      },
                    ),
                    SwitchListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Chia đều tổng lượng cho các cây đã chọn', style: TextStyle(fontSize: 13)),
                      value: splitEqually,
                      onChanged: (v) => setDlg(() => splitEqually = v),
                    ),
                    if (splitEqually)
                      TextField(
                        controller: totalQtyCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: InputDecoration(labelText: 'Tổng khối lượng dùng (${item.unit}) *'),
                      ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: noteCtrl,
                      decoration: const InputDecoration(labelText: 'Ghi chú đợt bón / phun'),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Text('Chọn cây áp dụng (${selectedIds.length}/${orchids.length}):',
                            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                        const Spacer(),
                        TextButton(
                          onPressed: () {
                            setDlg(() {
                              if (selectedIds.length == orchids.length) {
                                selectedIds.clear();
                              } else {
                                selectedIds.addAll(orchids.map((e) => e.recordId));
                              }
                            });
                          },
                          child: Text(selectedIds.length == orchids.length ? 'Bỏ hết' : 'Chọn tất cả'),
                        ),
                      ],
                    ),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 220),
                      child: ListView.builder(
                        shrinkWrap: true,
                        itemCount: orchids.length,
                        itemBuilder: (_, idx) {
                          final o = orchids[idx];
                          final checked = selectedIds.contains(o.recordId);
                          customQtyCtrls.putIfAbsent(o.recordId, () => TextEditingController());
                          return Row(
                            children: [
                              Checkbox(
                                value: checked,
                                onChanged: (v) {
                                  setDlg(() {
                                    if (v == true) {
                                      selectedIds.add(o.recordId);
                                    } else {
                                      selectedIds.remove(o.recordId);
                                    }
                                  });
                                },
                              ),
                              Expanded(
                                child: Text(
                                  '${o.maCay} (${o.maChau}) - ${o.tenCay}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 12.5),
                                ),
                              ),
                              if (!splitEqually && checked)
                                SizedBox(
                                  width: 72,
                                  child: TextField(
                                    controller: customQtyCtrls[o.recordId],
                                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                    decoration: InputDecoration(
                                      isDense: true,
                                      hintText: item.unit,
                                      contentPadding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                                    ),
                                  ),
                                ),
                            ],
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Hủy')),
              ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Xuất kho FIFO')),
            ],
          );
        },
      ),
    );

    if (ok == true && mounted) {
      try {
        final map = <Orchid, double>{};
        final selectedPlants = orchids.where((o) => selectedIds.contains(o.recordId)).toList();
        if (selectedPlants.isEmpty) {
          throw Exception('Chưa chọn cây lan nào.');
        }
        if (splitEqually) {
          final total = double.tryParse(totalQtyCtrl.text.replaceAll(',', '.')) ?? 0;
          if (total <= 0) throw Exception('Nhập tổng khối lượng sử dụng > 0.');
          final perPlant = total / selectedPlants.length;
          for (final o in selectedPlants) {
            map[o] = perPlant;
          }
        } else {
          for (final o in selectedPlants) {
            final q = double.tryParse((customQtyCtrls[o.recordId]?.text ?? '').replaceAll(',', '.')) ?? 0;
            if (q > 0) map[o] = q;
          }
        }

        await provider.useSupplyFifoForPlants(
          item: item,
          usageDate: AppFormatters.formatDateIso(usageDate),
          quantityByPlant: map,
          note: noteCtrl.text.trim(),
        );
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Đã xuất kho FIFO và phân bổ chi phí cho ${map.length} cây lan!'),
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

  // ==================== DIALOG CẤU HÌNH ĐIỆN MÁY BƠM ====================
  Future<void> _showAddPumpConfigDialog() async {
    final pumpCtrl = TextEditingController(text: 'Máy bơm chính');
    final wattCtrl = TextEditingController(text: '1500');
    final minCtrl = TextEditingController(text: '30');
    final priceCtrl = TextEditingController(text: '3000');
    final noteCtrl = TextEditingController();
    DateTime effectiveDate = DateTime.now();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) {
          final w = double.tryParse(wattCtrl.text) ?? 0;
          final m = double.tryParse(minCtrl.text) ?? 0;
          final p = double.tryParse(priceCtrl.text) ?? 0;
          final kwh = (w * m) / 60.0 / 1000.0;
          final cost = kwh * p;

          return AlertDialog(
            title: const Text('Cấu hình điện máy bơm mới'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: pumpCtrl,
                    decoration: const InputDecoration(labelText: 'Tên máy bơm'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: wattCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Công suất máy bơm (W) *'),
                    onChanged: (_) => setDlg(() {}),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: minCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Số phút hoạt động mỗi ngày *'),
                    onChanged: (_) => setDlg(() {}),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: priceCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Đơn giá điện (VNĐ/kWh) *'),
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
                      'Dự tính: ${kwh.toStringAsFixed(3)} kWh/ngày ≈ ${AppFormatters.formatVndDecimal(cost)}/ngày',
                      style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: AppTheme.primaryGreen),
                    ),
                  ),
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Ngày bắt đầu áp dụng'),
                    subtitle: Text(AppFormatters.formatDateDisplay(AppFormatters.formatDateIso(effectiveDate))),
                    trailing: const Icon(Icons.calendar_today, size: 18),
                    onTap: () async {
                      final picked = await showDatePicker(
                        context: ctx,
                        initialDate: effectiveDate,
                        firstDate: DateTime(2020),
                        lastDate: DateTime(2100),
                        locale: const Locale('vi', 'VN'),
                      );
                      if (picked != null) setDlg(() => effectiveDate = picked);
                    },
                  ),
                  TextField(
                    controller: noteCtrl,
                    decoration: const InputDecoration(labelText: 'Ghi chú (VD: Đổi bơm 750W)'),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Hủy')),
              ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Lưu cấu hình')),
            ],
          );
        },
      ),
    );

    if (ok == true && mounted) {
      final w = double.tryParse(wattCtrl.text) ?? 0;
      final m = double.tryParse(minCtrl.text) ?? 0;
      final p = double.tryParse(priceCtrl.text) ?? 0;
      if (w <= 0 || m <= 0 || p <= 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Công suất, số phút và đơn giá điện phải lớn hơn 0.')),
        );
        return;
      }
      await context.read<AppProvider>().addPumpConfig(
            pumpName: pumpCtrl.text,
            powerWatts: w,
            minutesPerDay: m,
            unitPriceKwh: p,
            effectiveFrom: AppFormatters.formatDateIso(effectiveDate),
            note: noteCtrl.text.trim(),
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Đã lưu phiên bản cấu hình mới và tự động tính phân bổ tiền điện!'),
          backgroundColor: AppTheme.primaryGreen,
        ),
      );
    }
  }

  Widget _buildSupplyTab(AppProvider provider, String category) {
    final isPest = category == AppConstants.categoryPesticide;
    final items = provider.supplyItemsByCategory(category);
    final totalStockVal = provider.stockValueForCategory(category);
    final expiring = provider.expiringOrExpiredBatches
        .where((b) => items.any((i) => i.itemId == b.itemId))
        .toList();

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Card(
          color: AppTheme.lightGreenSurface,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isPest ? 'Tổng giá trị tồn kho thuốc BVTV' : 'Tổng giá trị tồn kho phân bón',
                        style: const TextStyle(fontSize: 12.5, color: AppTheme.textMuted),
                      ),
                      Text(
                        AppFormatters.formatVnd(totalStockVal),
                        style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold, color: AppTheme.primaryGreen),
                      ),
                    ],
                  ),
                ),
                ElevatedButton.icon(
                  onPressed: () => _showAddItemDialog(category),
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Thêm mục'),
                ),
              ],
            ),
          ),
        ),
        if (expiring.isNotEmpty) ...[
          const SizedBox(height: 8),
          Card(
            color: Colors.orange.shade50,
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Row(
                children: [
                  Icon(Icons.warning_amber_rounded, color: Colors.orange.shade800),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Cảnh báo: Có ${expiring.length} lô vật tư sắp hết hạn (<=30 ngày) hoặc đã quá hạn!',
                      style: TextStyle(color: Colors.orange.shade900, fontWeight: FontWeight.w600, fontSize: 12.5),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
        const SizedBox(height: 10),
        if (items.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                isPest
                    ? 'Chưa có danh mục thuốc BVTV. Bấm "Thêm mục" để tạo danh mục và nhập kho.'
                    : 'Chưa có danh mục phân bón. Bấm "Thêm mục" để tạo danh mục và nhập kho.',
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppTheme.textMuted),
              ),
            ),
          )
        else
          ...items.map((item) {
            final stock = provider.stockQuantityForSupply(item.itemId);
            final batches = provider.batchesForSupply(item.itemId);
            final stockVal = batches.where((b) => !b.isVoided).fold<double>(0, (s, b) => s + b.remainingValue);
            return Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: ExpansionTile(
                title: Text('${item.itemCode} — ${item.itemName}',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14.5)),
                subtitle: Text(
                  'Tồn: ${AppFormatters.formatQty(stock)} ${item.unit} (${AppFormatters.formatVnd(stockVal)})'
                  '${item.activeIngredient.isNotEmpty ? "\nHoạt chất: ${item.activeIngredient}" : ""}',
                  style: const TextStyle(fontSize: 12.5),
                ),
                childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                children: [
                  if (item.specification.isNotEmpty)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text('Quy cách: ${item.specification}',
                          style: const TextStyle(fontSize: 12, color: AppTheme.textMuted)),
                    ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _showImportBatchDialog(item),
                          icon: const Icon(Icons.add_box_outlined, size: 18),
                          label: const Text('Nhập kho'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: stock > 0 ? () => _showUseSupplyDialog(item) : null,
                          icon: const Icon(Icons.outbox_outlined, size: 18),
                          label: const Text('Xuất bón/phun'),
                        ),
                      ),
                    ],
                  ),
                  if (batches.isNotEmpty) ...[
                    const Divider(height: 18),
                    const Align(
                      alignment: Alignment.centerLeft,
                      child: Text('Các lô nhập kho (FIFO - cũ nhất xuất trước):',
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                    ),
                    ...batches.map((b) {
                      final warn = b.isExpired
                          ? ' [ĐÃ HẾT HẠN]'
                          : b.isExpiringSoon
                              ? ' [SẮP HẾT HẠN]'
                              : '';
                      return ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          'Nhập ${AppFormatters.formatDateDisplay(b.importDate)} • Còn ${AppFormatters.formatQty(b.quantityRemaining)}/${AppFormatters.formatQty(b.quantityIn)} ${item.unit}$warn',
                          style: TextStyle(
                            fontSize: 12,
                            color: b.isVoided
                                ? Colors.grey
                                : (b.isExpired || b.isExpiringSoon)
                                    ? Colors.red.shade700
                                    : AppTheme.textDark,
                            decoration: b.isVoided ? TextDecoration.lineThrough : null,
                          ),
                        ),
                        subtitle: Text(
                          'Đơn giá: ${AppFormatters.formatVndDecimal(b.unitCost)}/${item.unit}'
                          '${b.expiryDate != null ? " • HSD: ${AppFormatters.formatDateDisplay(b.expiryDate)}" : ""}',
                          style: const TextStyle(fontSize: 11.5),
                        ),
                        trailing: !b.isVoided
                            ? IconButton(
                                tooltip: 'Hủy lô nhập',
                                icon: const Icon(Icons.cancel_outlined, size: 18, color: Colors.red),
                                onPressed: () async {
                                  try {
                                    await provider.voidSupplyBatch(b);
                                    if (!mounted) return;
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(content: Text('Đã hủy lô nhập kho.')),
                                    );
                                  } catch (e) {
                                    if (!mounted) return;
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(content: Text('$e'), backgroundColor: Colors.red.shade700),
                                    );
                                  }
                                },
                              )
                            : const Text('Đã hủy', style: TextStyle(fontSize: 11, color: Colors.grey)),
                      );
                    }),
                  ],
                ],
              ),
            );
          }),
      ],
    );
  }

  Widget _buildElectricityTab(AppProvider provider) {
    final configs = provider.pumpConfigs;
    final logs = provider.electricityLogs;

    // Gom nhóm theo ngày / tháng / năm
    final grouped = <String, Map<String, double>>{};
    for (final log in logs) {
      final key = _elecViewMode == 'day'
          ? log.logDate
          : _elecViewMode == 'month'
              ? (log.logDate.length >= 7 ? log.logDate.substring(0, 7) : log.logDate)
              : (log.logDate.length >= 4 ? log.logDate.substring(0, 4) : log.logDate);
      grouped.putIfAbsent(key, () => {'kwh': 0, 'cost': 0});
      grouped[key]!['kwh'] = (grouped[key]!['kwh'] ?? 0) + log.kwhConsumed;
      grouped[key]!['cost'] = (grouped[key]!['cost'] ?? 0) + log.totalCost;
    }
    final sortedKeys = grouped.keys.toList()..sort((a, b) => b.compareTo(a));

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Row(
          children: [
            Expanded(
              child: ElevatedButton.icon(
                onPressed: _showAddPumpConfigDialog,
                icon: const Icon(Icons.settings_power),
                label: const Text('Cấu hình máy bơm'),
              ),
            ),
            const SizedBox(width: 8),
            OutlinedButton.icon(
              onPressed: () async {
                final added = await provider.runDailyElectricityCatchUp();
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      added > 0
                          ? 'Đã tính bổ sung và phân bổ tiền điện cho $added ngày.'
                          : 'Dữ liệu tiền điện đã được cập nhật đầy đủ đến hôm nay.',
                    ),
                    backgroundColor: AppTheme.primaryGreen,
                  ),
                );
              },
              icon: const Icon(Icons.bolt),
              label: const Text('Tính ngay'),
            ),
          ],
        ),
        const SizedBox(height: 12),

        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Lịch sử cấu hình máy bơm (theo phiên bản)',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14.5)),
                const Divider(),
                if (configs.isEmpty)
                  const Text('Chưa có cấu hình điện máy bơm. Bấm "Cấu hình máy bơm" để thiết lập.',
                      style: TextStyle(color: AppTheme.textMuted))
                else
                  ...configs.map(
                    (c) => ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: const CircleAvatar(
                        backgroundColor: AppTheme.lightGreenSurface,
                        child: Icon(Icons.electric_bolt, color: AppTheme.primaryGreen, size: 18),
                      ),
                      title: Text('${c.pumpName} • ${c.powerWatts.toStringAsFixed(0)}W × ${c.minutesPerDay.toStringAsFixed(0)} phút/ngày',
                          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                      subtitle: Text(
                        'Áp dụng từ: ${AppFormatters.formatDateDisplay(c.effectiveFrom)} • Giá: ${AppFormatters.formatVnd(c.unitPriceKwh)}/kWh\n'
                        'Ước tính: ${c.dailyKwh.toStringAsFixed(3)} kWh/ngày (${AppFormatters.formatVndDecimal(c.dailyCost)}/ngày)',
                        style: const TextStyle(fontSize: 11.5),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text('Lịch sử tiền điện đã phân bổ',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14.5)),
                    ),
                    DropdownButton<String>(
                      value: _elecViewMode,
                      underline: const SizedBox.shrink(),
                      items: const [
                        DropdownMenuItem(value: 'day', child: Text('Theo ngày')),
                        DropdownMenuItem(value: 'month', child: Text('Theo tháng')),
                        DropdownMenuItem(value: 'year', child: Text('Theo năm')),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => _elecViewMode = v);
                      },
                    ),
                  ],
                ),
                const Divider(),
                if (sortedKeys.isEmpty)
                  const Text('Chưa phát sinh lịch sử tiền điện.', style: TextStyle(color: AppTheme.textMuted))
                else
                  ...sortedKeys.take(30).map((k) {
                    final info = grouped[k]!;
                    final label = _elecViewMode == 'day' ? AppFormatters.formatDateDisplay(k) : k;
                    return ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(label, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                      subtitle: Text('${info['kwh']!.toStringAsFixed(3)} kWh'),
                      trailing: Text(
                        AppFormatters.formatVndDecimal(info['cost']!),
                        style: const TextStyle(fontWeight: FontWeight.bold, color: AppTheme.primaryGreen),
                      ),
                    );
                  }),
              ],
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    return DefaultTabController(
      length: 3,
      initialIndex: widget.initialTab,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Kho vật tư & Điện máy bơm'),
          bottom: const TabBar(
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            indicatorColor: Colors.white,
            tabs: [
              Tab(icon: Icon(Icons.grass, size: 18), text: 'Phân bón'),
              Tab(icon: Icon(Icons.science_outlined, size: 18), text: 'Thuốc BVTV'),
              Tab(icon: Icon(Icons.bolt, size: 18), text: 'Điện bơm'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _buildSupplyTab(provider, AppConstants.categoryFertilizer),
            _buildSupplyTab(provider, AppConstants.categoryPesticide),
            _buildElectricityTab(provider),
          ],
        ),
      ),
    );
  }
}
