import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../providers/app_provider.dart';
import '../widgets/orchid_card.dart';
import 'orchid_detail_screen.dart';
import 'orchid_form_screen.dart';
import 'finance_dashboard_screen.dart';
import 'inventory_pump_screen.dart';

class DashboardScreen extends StatefulWidget {
  final ValueChanged<int> onNavigateTab;

  const DashboardScreen({super.key, required this.onNavigateTab});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final TextEditingController _quickSearchController = TextEditingController();
  String _quickQuery = '';

  @override
  void dispose() {
    _quickSearchController.dispose();
    super.dispose();
  }

  Future<void> _handleSync(BuildContext context, AppProvider provider) async {
    final result = await provider.syncWithGoogleDrive();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(result.message),
        backgroundColor: result.success ? AppTheme.primaryGreen : Colors.red.shade700,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final recentOrchids = provider.orchids.where((o) {
      if (_quickQuery.isEmpty) return true;
      final q = _quickQuery.toLowerCase();
      return o.maCay.toLowerCase().contains(q) ||
          o.tenCay.toLowerCase().contains(q) ||
          o.maChau.toLowerCase().contains(q);
    }).take(8).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(AppConstants.appName, style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
            Text('Quản lý bộ sưu tập hoa lan', style: TextStyle(fontSize: 11.5, color: Colors.white70)),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Đồng bộ Google Drive',
            onPressed: provider.isSyncing ? null : () => _handleSync(context, provider),
            icon: provider.isSyncing
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                  )
                : const Icon(Icons.cloud_sync),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          await provider.loadLocalData();
          if (provider.isSignedIn) {
            await provider.syncWithGoogleDrive();
          }
        },
        child: ListView(
          padding: const EdgeInsets.all(14),
          children: [
            // Trạng thái đồng bộ Drive
            Card(
              color: AppTheme.lightGreenSurface,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                child: Row(
                  children: [
                    Icon(
                      provider.isSignedIn ? Icons.cloud_done : Icons.cloud_off,
                      color: AppTheme.primaryGreen,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            provider.isSignedIn
                                ? 'Google Drive: ${provider.currentUser?.email ?? "Đã kết nối"}'
                                : 'Chế độ Offline (Chưa đăng nhập Google)',
                            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                          ),
                          Text(
                            'Đồng bộ gần nhất: ${AppFormatters.formatDateTimeDisplay(provider.lastSyncAt)}'
                            '${provider.pendingSyncCount > 0 ? " • Chờ gửi: ${provider.pendingSyncCount}" : ""}',
                            style: const TextStyle(fontSize: 11.5, color: AppTheme.textMuted),
                          ),
                        ],
                      ),
                    ),
                    TextButton(
                      onPressed: provider.isSyncing
                          ? null
                          : () {
                              if (!provider.isSignedIn) {
                                widget.onNavigateTab(4);
                              } else {
                                _handleSync(context, provider);
                              }
                            },
                      child: Text(provider.isSignedIn ? 'Đồng bộ' : 'Kết nối'),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),

            // Tìm kiếm nhanh
            TextField(
              controller: _quickSearchController,
              decoration: InputDecoration(
                hintText: 'Tìm nhanh theo mã cây, tên lan, mã chậu...',
                prefixIcon: const Icon(Icons.search, color: AppTheme.primaryGreen),
                suffixIcon: _quickQuery.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _quickSearchController.clear();
                          setState(() => _quickQuery = '');
                        },
                      )
                    : null,
              ),
              onChanged: (v) => setState(() => _quickQuery = v.trim()),
            ),
            const SizedBox(height: 14),

            // 6 chỉ số thống kê tổng quan
            GridView.count(
              crossAxisCount: 3,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisSpacing: 8,
              mainAxisSpacing: 8,
              childAspectRatio: 1.15,
              children: [
                _StatTile('Tổng số cây', '${provider.totalOrchids}', Icons.local_florist, AppTheme.primaryGreen),
                _StatTile('Tổng giống', '${provider.totalVarieties}', Icons.category_outlined, const Color(0xFF00796B)),
                _StatTile('Tổng số chậu', '${provider.totalPots}', Icons.yard_outlined, const Color(0xFF33691E)),
                _StatTile('Đang có hoa', '${provider.floweringCount}', Icons.filter_vintage, const Color(0xFFD81B60)),
                _StatTile('Đang phát triển', '${provider.growingCount}', Icons.eco_outlined, const Color(0xFF2E7D32)),
                _StatTile('Chưa có ảnh', '${provider.withoutImageCount}', Icons.no_photography_outlined, const Color(0xFFEF6C00)),
              ],
            ),
            const SizedBox(height: 14),

            // Các nút thao tác nhanh
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const OrchidFormScreen()),
                    ),
                    icon: const Icon(Icons.add),
                    label: const Text('Thêm cây lan'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppTheme.primaryGreen,
                      side: const BorderSide(color: AppTheme.primaryGreen),
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: () => widget.onNavigateTab(3),
                    icon: const Icon(Icons.qr_code_scanner),
                    label: const Text('Quét QR Code'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF00796B),
                      side: const BorderSide(color: Color(0xFF00796B)),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const FinanceDashboardScreen()),
                    ),
                    icon: const Icon(Icons.account_balance_wallet_outlined, size: 19),
                    label: const Text('Tài chính vườn'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFFEF6C00),
                      side: const BorderSide(color: Color(0xFFEF6C00)),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const InventoryPumpScreen()),
                    ),
                    icon: const Icon(Icons.inventory_2_outlined, size: 19),
                    label: const Text('Kho & Điện bơm'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),

            // Danh sách cây mới cập nhật
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Cây mới cập nhật',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppTheme.textDark),
                ),
                TextButton(
                  onPressed: () => widget.onNavigateTab(1),
                  child: const Text('Xem tất cả'),
                ),
              ],
            ),
            if (recentOrchids.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Column(
                    children: [
                      Icon(Icons.local_florist_outlined, size: 48, color: Colors.grey),
                      SizedBox(height: 8),
                      Text(
                        'Chưa có cây lan nào. Bấm "Thêm cây lan" để bắt đầu bộ sưu tập!',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppTheme.textMuted),
                      ),
                    ],
                  ),
                ),
              )
            else
              ...recentOrchids.map(
                (orchid) => OrchidCard(
                  orchid: orchid,
                  avatar: provider.avatarFor(orchid),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => OrchidDetailScreen(recordId: orchid.recordId)),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;

  const _StatTile(this.label, this.value, this.icon, this.color);

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: color, size: 22),
            const SizedBox(height: 4),
            Text(
              value,
              style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold, color: color),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11, color: AppTheme.textMuted),
            ),
          ],
        ),
      ),
    );
  }
}
