import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/orchid.dart';
import '../../providers/app_provider.dart';
import '../../services/cost_engine.dart';
import '../widgets/cost_charts.dart';
import 'orchid_detail_screen.dart';

class FinanceDashboardScreen extends StatefulWidget {
  const FinanceDashboardScreen({super.key});

  @override
  State<FinanceDashboardScreen> createState() => _FinanceDashboardScreenState();
}

class _FinanceDashboardScreenState extends State<FinanceDashboardScreen> {
  String _filterStatus = 'Tất cả';
  String? _fromDate;
  String? _toDate;
  bool _groupByYear = false;

  Future<void> _pickDate({required bool isFrom}) async {
    final initStr = isFrom ? _fromDate : _toDate;
    final init = (initStr != null && initStr.isNotEmpty)
        ? (DateTime.tryParse(initStr) ?? DateTime.now())
        : DateTime.now();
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
          _fromDate = iso;
        } else {
          _toDate = iso;
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();

    final filteredOrchids = provider.orchids.where((o) {
      if (_filterStatus != 'Tất cả' && o.tinhTrang != _filterStatus) return false;
      return true;
    }).toList();
    final allowedIds = filteredOrchids.map((o) => o.recordId).toSet();

    final filteredTxs = provider.costTransactions
        .where((t) => !t.isDeleted && allowedIds.contains(t.orchidId))
        .toList();

    final summary = CostEngine.summarizeTransactions(
      filteredTxs,
      fromDate: _fromDate,
      toDate: _toDate,
    );

    final totalPotHook = summary.initialPotCost +
        summary.initialHookCost +
        summary.replacePotCost +
        summary.replaceHookCost;
    final totalCareCost = summary.electricityCost +
        summary.replacePotCost +
        summary.replaceHookCost +
        summary.fertilizerCost +
        summary.pesticideCost;
    final avgCarePerPlant = filteredOrchids.isNotEmpty ? totalCareCost / filteredOrchids.length : 0.0;

    final fertStockValue = provider.stockValueForCategory(AppConstants.categoryFertilizer);
    final pestStockValue = provider.stockValueForCategory(AppConstants.categoryPesticide);

    // Biểu đồ theo tháng hoặc theo năm
    final periodData = <String, double>{};
    if (_groupByYear) {
      for (final entry in summary.monthlyCosts.entries) {
        final y = entry.key.substring(0, 4);
        periodData[y] = (periodData[y] ?? 0) + entry.value;
      }
    } else {
      periodData.addAll(summary.monthlyCosts);
    }

    // Top 10 cây có giá vốn cao nhất
    final ranked = <MapEntry<Orchid, double>>[];
    for (final o in filteredOrchids) {
      final s = provider.costSummaryForOrchid(o.recordId, fromDate: _fromDate, toDate: _toDate);
      ranked.add(MapEntry(o, s.totalCost));
    }
    ranked.sort((a, b) => b.value.compareTo(a.value));
    final top10 = ranked.take(10).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Thống kê tài chính vườn lan'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          // Bộ lọc thời gian & trạng thái cây
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                children: [
                  DropdownButtonFormField<String>(
                    value: _filterStatus,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Lọc theo trạng thái cây',
                      contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    ),
                    items: ['Tất cả', ...AppConstants.orchidStatuses]
                        .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _filterStatus = v);
                    },
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _pickDate(isFrom: true),
                          icon: const Icon(Icons.date_range, size: 16),
                          label: Text(
                            _fromDate == null ? 'Từ ngày' : AppFormatters.formatDateDisplay(_fromDate),
                            style: const TextStyle(fontSize: 12.5),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _pickDate(isFrom: false),
                          icon: const Icon(Icons.date_range, size: 16),
                          label: Text(
                            _toDate == null ? 'Đến ngày' : AppFormatters.formatDateDisplay(_toDate),
                            style: const TextStyle(fontSize: 12.5),
                          ),
                        ),
                      ),
                      if (_fromDate != null || _toDate != null)
                        IconButton(
                          tooltip: 'Xóa lọc ngày',
                          icon: const Icon(Icons.clear, color: Colors.red),
                          onPressed: () => setState(() {
                            _fromDate = null;
                            _toDate = null;
                          }),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),

          // Tổng giá vốn toàn vườn nổi bật
          Card(
            color: AppTheme.primaryGreen,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'TỔNG GIÁ VỐN TOÀN BỘ VƯỜN',
                    style: TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    AppFormatters.formatVnd(summary.totalCost),
                    style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Số cây: ${filteredOrchids.length}  •  Chăm sóc bình quân: ${AppFormatters.formatVnd(avgCarePerPlant)}/cây',
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),

          // Lưới 8 chỉ số tài chính
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 8,
            mainAxisSpacing: 8,
            childAspectRatio: 2.05,
            children: [
              _FinanceMetric('Tiền mua cây', summary.purchaseOrParentCost, const Color(0xFF1B5E20)),
              _FinanceMetric('Chậu & móc treo', totalPotHook, const Color(0xFF00796B)),
              _FinanceMetric('Chi phí điện bơm', summary.electricityCost, const Color(0xFF1565C0)),
              _FinanceMetric('Phân bón đã dùng', summary.fertilizerCost, const Color(0xFFEF6C00)),
              _FinanceMetric('Thuốc BVTV đã dùng', summary.pesticideCost, const Color(0xFFC62828)),
              _FinanceMetric('Chăm sóc bình quân/cây', avgCarePerPlant, const Color(0xFF6A1B9A)),
              _FinanceMetric('Tồn kho phân bón', fertStockValue, const Color(0xFF2E7D32)),
              _FinanceMetric('Tồn kho thuốc BVTV', pestStockValue, const Color(0xFFAD1457)),
            ],
          ),
          const SizedBox(height: 14),

          // Biểu đồ cơ cấu chi phí
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Cơ cấu chi phí toàn vườn',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                  const SizedBox(height: 12),
                  CostDonutChart(
                    slices: [
                      ChartSlice(label: 'Mua cây', value: summary.purchaseOrParentCost, color: const Color(0xFF1B5E20)),
                      ChartSlice(label: 'Chậu & móc', value: totalPotHook, color: const Color(0xFF00897B)),
                      ChartSlice(label: 'Điện bơm', value: summary.electricityCost, color: const Color(0xFF1E88E5)),
                      ChartSlice(label: 'Phân bón', value: summary.fertilizerCost, color: const Color(0xFFFB8C00)),
                      ChartSlice(label: 'Thuốc BVTV', value: summary.pesticideCost, color: const Color(0xFFE53935)),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          // Biểu đồ chi phí theo tháng / theo năm
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          _groupByYear ? 'Chi phí theo năm' : 'Chi phí theo tháng',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                        ),
                      ),
                      SegmentedButton<bool>(
                        segments: const [
                          ButtonSegment(value: false, label: Text('Tháng', style: TextStyle(fontSize: 12))),
                          ButtonSegment(value: true, label: Text('Năm', style: TextStyle(fontSize: 12))),
                        ],
                        selected: {_groupByYear},
                        onSelectionChanged: (s) => setState(() => _groupByYear = s.first),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  CostBarChart(data: periodData),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          // Top 10 cây có giá vốn cao nhất
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Top 10 cây có giá vốn cao nhất',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                  const Divider(),
                  if (top10.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 12),
                      child: Text('Chưa có dữ liệu cây lan.', style: TextStyle(color: AppTheme.textMuted)),
                    )
                  else
                    ...top10.asMap().entries.map((entry) {
                      final rank = entry.key + 1;
                      final orchid = entry.value.key;
                      final cost = entry.value.value;
                      return ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: CircleAvatar(
                          radius: 15,
                          backgroundColor: rank <= 3 ? AppTheme.primaryGreen : AppTheme.lightGreenSurface,
                          child: Text(
                            '$rank',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: rank <= 3 ? Colors.white : AppTheme.primaryGreen,
                            ),
                          ),
                        ),
                        title: Text(
                          '${orchid.maCay} (${orchid.maChau})',
                          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
                        ),
                        subtitle: Text(orchid.tenCay, maxLines: 1, overflow: TextOverflow.ellipsis),
                        trailing: Text(
                          AppFormatters.formatVnd(cost),
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            color: AppTheme.primaryGreen,
                            fontSize: 13,
                          ),
                        ),
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => OrchidDetailScreen(recordId: orchid.recordId)),
                        ),
                      );
                    }),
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

class _FinanceMetric extends StatelessWidget {
  final String label;
  final double amount;
  final Color color;

  const _FinanceMetric(this.label, this.amount, this.color);

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11.5, color: AppTheme.textMuted),
            ),
            const SizedBox(height: 4),
            Text(
              AppFormatters.formatVnd(amount),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.bold, color: color),
            ),
          ],
        ),
      ),
    );
  }
}
