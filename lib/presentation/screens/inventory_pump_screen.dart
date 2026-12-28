import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/orchid.dart';
import '../../data/models/supply_batch.dart';
import '../../data/models/supply_item.dart';
import '../../providers/app_provider.dart';
import '../../services/cost_engine.dart';

class InventoryPumpScreen extends StatefulWidget {
  final int initialTab;

  const InventoryPumpScreen({super.key, this.initialTab = 0});

  @override
  State<InventoryPumpScreen> createState() => _InventoryPumpScreenState();
}

class _InventoryPumpScreenState extends State<InventoryPumpScreen> {
  String _elecViewMode = 'day'; // day | month | year

  // ==================== DIALOG THÊM MÃ HÀNG MỚI (KÈM NHẬP TỔNG THÀNH TIỀN BAN ĐẦU) ====================
  Future<void> _showAddItemDialog(String category) async {
    final isPest = category == AppConstants.categoryPesticide;
    final codeCtrl = TextEditingController();
    final nameCtrl = TextEditingController();
    final ingredientCtrl = TextEditingController();
    final specCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    final initQtyCtrl = TextEditingController();
    final initTotalPriceCtrl = TextEditingController();
    final supplierCtrl = TextEditingController();

    final units = isPest ? AppConstants.pesticideUnits : AppConstants.fertilizerUnits;
    String selectedUnit = units.first;
    bool importNow = true;
    DateTime importDate = DateTime.now();
    DateTime? expiryDate;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) {
          final q = double.tryParse(initQtyCtrl.text.replaceAll(',', '.')) ?? 0;
          final totalP = double.tryParse(initTotalPriceCtrl.text.replaceAll(RegExp(r'[^0-9.]'), '')) ?? 0;
          final unitCost = q > 0 ? totalP / q : 0.0;

          return AlertDialog(
            title: Text(isPest ? 'Thêm mã thuốc BVTV' : 'Thêm mã phân bón'),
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
                  const Divider(height: 20),
                  SwitchListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Nhập kho lô đầu tiên ngay', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                    value: importNow,
                    onChanged: (v) => setDlg(() => importNow = v),
                  ),
                  if (importNow) ...[
                    TextField(
                      controller: initQtyCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(labelText: 'Khối lượng / Số lượng nhập ($selectedUnit)'),
                      onChanged: (_) => setDlg(() {}),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: initTotalPriceCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Tổng thành tiền nhập vào (VNĐ)'),
                      onChanged: (_) => setDlg(() {}),
                    ),
                    const SizedBox(height: 6),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Đơn giá nhập: ${AppFormatters.formatVndDecimal(unitCost)} / $selectedUnit',
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppTheme.primaryGreen),
                      ),
                    ),
                    const SizedBox(height: 6),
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
                  ],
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
          );
        },
      ),
    );

    if (ok == true && mounted) {
      if (codeCtrl.text.trim().isEmpty || nameCtrl.text.trim().isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Vui lòng nhập đầy đủ mã và tên vật tư.')),
        );
        return;
      }
      final q = double.tryParse(initQtyCtrl.text.replaceAll(',', '.'));
      final totalP = double.tryParse(initTotalPriceCtrl.text.replaceAll(RegExp(r'[^0-9.]'), ''));
      await context.read<AppProvider>().addSupplyItem(
            itemCode: codeCtrl.text,
            itemName: nameCtrl.text,
            category: category,
            activeIngredient: ingredientCtrl.text,
            specification: specCtrl.text,
            unit: selectedUnit,
            note: noteCtrl.text,
            initialQuantity: importNow ? q : null,
            initialTotalPrice: importNow ? totalP : null,
            initialImportDate: AppFormatters.formatDateIso(importDate),
            initialExpiryDate: expiryDate != null ? AppFormatters.formatDateIso(expiryDate!) : null,
            initialSupplier: supplierCtrl.text,
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đã thêm mã vật tư thành công!'), backgroundColor: AppTheme.primaryGreen),
      );
    }
  }

  // ==================== DIALOG CHỈNH SỬA THÔNG TIN MÃ HÀNG TỒN KHO ====================
  Future<void> _showEditItemDialog(SupplyItem item) async {
    final isPest = item.category == AppConstants.categoryPesticide;
    final codeCtrl = TextEditingController(text: item.itemCode);
    final nameCtrl = TextEditingController(text: item.itemName);
    final ingredientCtrl = TextEditingController(text: item.activeIngredient);
    final specCtrl = TextEditingController(text: item.specification);
    final noteCtrl = TextEditingController(text: item.note);
    final units = isPest ? AppConstants.pesticideUnits : AppConstants.fertilizerUnits;
    String selectedUnit = units.contains(item.unit) ? item.unit : units.first;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: Text('Điều chỉnh mã hàng: ${item.itemCode}'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: codeCtrl,
                  textCapitalization: TextCapitalization.characters,
                  decoration: InputDecoration(labelText: isPest ? 'Mã thuốc *' : 'Mã phân bón *'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: nameCtrl,
                  decoration: InputDecoration(labelText: isPest ? 'Tên thuốc *' : 'Tên phân bón *'),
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
                  decoration: const InputDecoration(labelText: 'Quy cách'),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  value: selectedUnit,
                  decoration: const InputDecoration(labelText: 'Đơn vị tính'),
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
            ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Lưu thay đổi')),
          ],
        ),
      ),
    );

    if (ok == true && mounted) {
      if (codeCtrl.text.trim().isEmpty || nameCtrl.text.trim().isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Mã và tên vật tư không được để trống.')),
        );
        return;
      }
      await context.read<AppProvider>().updateSupplyItem(
            existing: item,
            itemCode: codeCtrl.text,
            itemName: nameCtrl.text,
            activeIngredient: ingredientCtrl.text,
            specification: specCtrl.text,
            unit: selectedUnit,
            note: noteCtrl.text,
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đã cập nhật thông tin mã hàng tồn kho!'), backgroundColor: AppTheme.primaryGreen),
      );
    }
  }

  // ==================== DIALOG NHẬP KHO LÔ MỚI (CÓ KHUNG TỔNG THÀNH TIỀN) ====================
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
                    decoration: const InputDecoration(
                      labelText: 'Tổng thành tiền nhập vào (VNĐ) *',
                      hintText: 'VD: 150000',
                    ),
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

  // ==================== DIALOG ĐIỀU CHỈNH LÔ NHẬP KHO ====================
  Future<void> _showEditBatchDialog(SupplyItem item, SupplyBatch batch) async {
    final provider = context.read<AppProvider>();
    final hasUsages = provider.hasActiveUsagesForBatch(batch.batchId);
    final qtyCtrl = TextEditingController(text: batch.quantityIn.toString());
    final priceCtrl = TextEditingController(text: batch.totalPurchasePrice.toStringAsFixed(0));
    final supplierCtrl = TextEditingController(text: batch.supplier);
    final noteCtrl = TextEditingController(text: batch.note);
    DateTime importDate = DateTime.tryParse(batch.importDate) ?? DateTime.now();
    DateTime? expiryDate = batch.expiryDate != null ? DateTime.tryParse(batch.expiryDate!) : null;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) {
          final q = double.tryParse(qtyCtrl.text.replaceAll(',', '.')) ?? 0;
          final p = double.tryParse(priceCtrl.text.replaceAll(RegExp(r'[^0-9.]'), '')) ?? 0;
          final unitCost = q > 0 ? p / q : 0.0;

          return AlertDialog(
            title: Text('Điều chỉnh lô nhập: ${item.itemName}'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (hasUsages)
                    Container(
                      width: double.infinity,
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.orange.shade50,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        'Lô này đã phát sinh lượt xuất kho nên khóa sửa khối lượng & tổng thành tiền để bảo toàn lịch sử FIFO.',
                        style: TextStyle(fontSize: 11.5, color: Colors.orange.shade900),
                      ),
                    ),
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    enabled: !hasUsages,
                    title: const Text('Ngày nhập'),
                    subtitle: Text(AppFormatters.formatDateDisplay(AppFormatters.formatDateIso(importDate))),
                    trailing: const Icon(Icons.calendar_today, size: 18),
                    onTap: hasUsages
                        ? null
                        : () async {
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
                    enabled: !hasUsages,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(labelText: 'Khối lượng nhập (${item.unit})'),
                    onChanged: (_) => setDlg(() {}),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: priceCtrl,
                    enabled: !hasUsages,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Tổng thành tiền nhập vào (VNĐ)'),
                    onChanged: (_) => setDlg(() {}),
                  ),
                  const SizedBox(height: 6),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Đơn giá: ${AppFormatters.formatVndDecimal(unitCost)} / ${item.unit}',
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppTheme.primaryGreen),
                    ),
                  ),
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
              ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Lưu thay đổi')),
            ],
          );
        },
      ),
    );

    if (ok == true && mounted) {
      try {
        final q = double.tryParse(qtyCtrl.text.replaceAll(',', '.')) ?? batch.quantityIn;
        final p = double.tryParse(priceCtrl.text.replaceAll(RegExp(r'[^0-9.]'), '')) ?? batch.totalPurchasePrice;
        await provider.updateSupplyBatch(
          existing: batch,
          importDate: AppFormatters.formatDateIso(importDate),
          quantityIn: q,
          totalPurchasePrice: p,
          expiryDate: expiryDate != null ? AppFormatters.formatDateIso(expiryDate!) : null,
          supplier: supplierCtrl.text,
          note: noteCtrl.text,
        );
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Đã cập nhật lô nhập kho!'), backgroundColor: AppTheme.primaryGreen),
        );
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$e'), backgroundColor: Colors.red.shade700),
        );
      }
    }
  }

  // ==================== DIALOG BÓN PHÂN / PHUN THUỐC CHO CẢ VƯỜN (1 LẦN) ====================
  Future<void> _showGardenWideSupplyDialog(String category) async {
    final provider = context.read<AppProvider>();
    final isPest = category == AppConstants.categoryPesticide;
    final items = provider
        .supplyItemsByCategory(category)
        .where((i) => provider.stockQuantityForSupply(i.itemId) > 0)
        .toList();

    if (items.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isPest
                ? 'Chưa có thuốc BVTV nào còn tồn kho. Hãy nhập kho trước.'
                : 'Chưa có phân bón nào còn tồn kho. Hãy nhập kho trước.',
          ),
        ),
      );
      return;
    }

    DateTime usageDate = DateTime.now();
    final noteCtrl = TextEditingController();
    final selectedItemIds = <String>{items.first.itemId};
    final qtyCtrls = <String, TextEditingController>{
      for (final i in items) i.itemId: TextEditingController(),
    };

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) {
          final dateStr = AppFormatters.formatDateIso(usageDate);
          final gardenPlants = provider.activePlantsAtDate(dateStr);
          final plantCount = gardenPlants.length;

          double previewTotalCost = 0;
          String? previewError;
          for (final item in items) {
            if (!selectedItemIds.contains(item.itemId)) continue;
            final q = double.tryParse((qtyCtrls[item.itemId]?.text ?? '').replaceAll(',', '.')) ?? 0;
            if (q > 0) {
              try {
                final slices = CostEngine.allocateFifo(
                  itemBatches: provider.batchesForSupply(item.itemId),
                  quantityNeeded: q,
                );
                previewTotalCost += slices.fold<double>(0, (s, sl) => s + sl.totalCost);
              } catch (e) {
                previewError = '${item.itemName}: vượt tồn kho';
              }
            }
          }
          final perPlant = plantCount > 0 ? previewTotalCost / plantCount : 0.0;

          return AlertDialog(
            title: Text(isPest ? 'Phun thuốc BVTV cả vườn' : 'Bón phân cả vườn'),
            content: SizedBox(
              width: double.maxFinite,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Ngày thực hiện'),
                      subtitle: Text(AppFormatters.formatDateDisplay(dateStr)),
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
                    TextField(
                      controller: noteCtrl,
                      decoration: InputDecoration(
                        labelText: 'Ghi chú đợt ${isPest ? "phun thuốc" : "bón phân"}',
                        hintText: isPest ? 'VD: Phun phòng nấm định kỳ' : 'VD: Bón NPK 20-20-20 toàn vườn',
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Chọn ${isPest ? "thuốc BVTV" : "phân bón"} & nhập tổng lượng xuất kho:',
                      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                    ),
                    const SizedBox(height: 6),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 220),
                      child: ListView.builder(
                        shrinkWrap: true,
                        itemCount: items.length,
                        itemBuilder: (_, idx) {
                          final item = items[idx];
                          final checked = selectedItemIds.contains(item.itemId);
                          final stock = provider.stockQuantityForSupply(item.itemId);
                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 2),
                            child: Row(
                              children: [
                                Checkbox(
                                  value: checked,
                                  onChanged: (v) {
                                    setDlg(() {
                                      if (v == true) {
                                        selectedItemIds.add(item.itemId);
                                      } else {
                                        selectedItemIds.remove(item.itemId);
                                      }
                                    });
                                  },
                                ),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(item.itemName,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5)),
                                      Text('Tồn: ${AppFormatters.formatQty(stock)} ${item.unit}',
                                          style: const TextStyle(fontSize: 11, color: AppTheme.textMuted)),
                                    ],
                                  ),
                                ),
                                if (checked)
                                  SizedBox(
                                    width: 82,
                                    child: TextField(
                                      controller: qtyCtrls[item.itemId],
                                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                      decoration: InputDecoration(
                                        isDense: true,
                                        hintText: item.unit,
                                        contentPadding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                                      ),
                                      onChanged: (_) => setDlg(() {}),
                                    ),
                                  ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 10),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: previewError != null ? Colors.red.shade50 : AppTheme.lightGreenSurface,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: previewError != null
                          ? Text(previewError, style: TextStyle(color: Colors.red.shade800, fontSize: 12))
                          : Text(
                              'Tổng số cây tại ngày thực hiện: $plantCount cây\n'
                              'Tổng giá trị xuất kho (FIFO): ${AppFormatters.formatVndDecimal(previewTotalCost)}\n'
                              'Phân bổ cho 1 cây: ${AppFormatters.formatVndDecimal(perPlant)} / cây',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: AppTheme.primaryGreen,
                              ),
                            ),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Hủy')),
              ElevatedButton(
                onPressed: previewError != null ? null : () => Navigator.pop(ctx, true),
                child: const Text('Xác nhận phân bổ'),
              ),
            ],
          );
        },
      ),
    );

    if (ok == true && mounted) {
      try {
        final map = <SupplyItem, double>{};
        for (final item in items) {
          if (!selectedItemIds.contains(item.itemId)) continue;
          final q = double.tryParse((qtyCtrls[item.itemId]?.text ?? '').replaceAll(',', '.')) ?? 0;
          if (q > 0) map[item] = q;
        }
        final res = await provider.useSupplyFifoForWholeGarden(
          quantityByItem: map,
          usageDate: AppFormatters.formatDateIso(usageDate),
          note: noteCtrl.text.trim(),
        );
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Đã phân bổ ${AppFormatters.formatVndDecimal(res['totalCost'] as double)} '
              'cho ${res['plantCount']} cây (${AppFormatters.formatVndDecimal(res['costPerPlant'] as double)}/cây)!',
            ),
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

  // ==================== DIALOG XUẤT KHO FIFO CHO 1 HOẶC NHIỀU CÂY CỤ THỂ ====================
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
          content: Text('Đã lưu phiên bản cấu hình mới và tự động tính phân bổ tiền điện đến cuối ngày hôm trước!'),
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
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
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
                      label: const Text('Thêm mã'),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppTheme.primaryGreen,
                      side: const BorderSide(color: AppTheme.primaryGreen),
                      backgroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 10),
                    ),
                    onPressed: () => _showGardenWideSupplyDialog(category),
                    icon: Icon(isPest ? Icons.sanitizer_outlined : Icons.yard_outlined, size: 19),
                    label: Text(
                      isPest
                          ? 'Phun thuốc BVTV cho CẢ VƯỜN (1 lần)'
                          : 'Bón phân cho CẢ VƯỜN (1 lần)',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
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
                    ? 'Chưa có danh mục thuốc BVTV. Bấm "Thêm mã" để tạo danh mục và nhập kho.'
                    : 'Chưa có danh mục phân bón. Bấm "Thêm mã" để tạo danh mục và nhập kho.',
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
                title: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${item.itemCode} — ${item.itemName}',
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14.5),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Điều chỉnh mã hàng tồn kho',
                      icon: const Icon(Icons.edit_outlined, size: 19, color: AppTheme.primaryGreen),
                      onPressed: () => _showEditItemDialog(item),
                    ),
                  ],
                ),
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
                          label: const Text('Xuất theo cây'),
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
                          'Tổng tiền: ${AppFormatters.formatVnd(b.totalPurchasePrice)} • Đơn giá: ${AppFormatters.formatVndDecimal(b.unitCost)}/${item.unit}'
                          '${b.expiryDate != null ? " • HSD: ${AppFormatters.formatDateDisplay(b.expiryDate)}" : ""}',
                          style: const TextStyle(fontSize: 11.5),
                        ),
                        trailing: !b.isVoided
                            ? Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    tooltip: 'Điều chỉnh lô nhập',
                                    icon: const Icon(Icons.edit_note, size: 19, color: AppTheme.primaryGreen),
                                    onPressed: () => _showEditBatchDialog(item, b),
                                  ),
                                  IconButton(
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
                                  ),
                                ],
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
        Card(
          color: AppTheme.lightGreenSurface,
          child: const Padding(
            padding: EdgeInsets.all(10),
            child: Row(
              children: [
                Icon(Icons.info_outline, color: AppTheme.primaryGreen, size: 20),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Tiền điện tự động chốt tính đến cuối ngày hôm trước mỗi khi mở ứng dụng trong ngày '
                    '(Tiền điện/cây = Tổng tiền điện ngày / Tổng số cây tại cuối ngày đó).',
                    style: TextStyle(fontSize: 12, color: AppTheme.textDark),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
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
                          ? 'Đã tính bổ sung và phân bổ tiền điện cho $added ngày (đến cuối ngày hôm trước).'
                          : 'Dữ liệu tiền điện đã được cập nhật đầy đủ đến cuối ngày hôm trước.',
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
                  const Text('Chưa phát sinh lịch sử tiền điện (chốt tính vào cuối ngày hôm trước).',
                      style: TextStyle(color: AppTheme.textMuted))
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
