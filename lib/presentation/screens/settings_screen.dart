import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../providers/app_provider.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _isExporting = false;

  Future<void> _handleExportExcel({required bool uploadToDrive}) async {
    setState(() => _isExporting = true);
    try {
      final provider = context.read<AppProvider>();
      final file = await provider.exportExcelBackup(uploadToDrive: uploadToDrive);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            uploadToDrive
                ? 'Đã xuất Excel và sao lưu lên Google Drive (Database/)!'
                : 'Đã xuất file Excel thành công!',
          ),
          backgroundColor: AppTheme.primaryGreen,
        ),
      );
      await Share.shareXFiles([XFile(file.path)], text: 'Sao lưu dữ liệu LST ORCHID MANAGER');
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Lỗi xuất Excel: $e'), backgroundColor: Colors.red.shade700),
      );
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();

    return Scaffold(
      appBar: AppBar(title: const Text('Cài đặt & Đồng bộ')),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          // Tài khoản Google
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Tài khoản Google Drive',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15.5)),
                  const SizedBox(height: 10),
                  if (provider.isSignedIn) ...[
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: CircleAvatar(
                        backgroundColor: AppTheme.primaryGreen,
                        child: Text(
                          (provider.currentUser?.displayName ?? 'G')[0].toUpperCase(),
                          style: const TextStyle(color: Colors.white),
                        ),
                      ),
                      title: Text(provider.currentUser?.displayName ?? 'Tài khoản Google'),
                      subtitle: Text(provider.currentUser?.email ?? ''),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: provider.isSyncing
                                ? null
                                : () async {
                                    final res = await provider.syncWithGoogleDrive();
                                    if (!mounted) return;
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(res.message),
                                        backgroundColor:
                                            res.success ? AppTheme.primaryGreen : Colors.red.shade700,
                                      ),
                                    );
                                  },
                            icon: const Icon(Icons.cloud_sync),
                            label: Text(provider.isSyncing ? 'Đang đồng bộ...' : 'Đồng bộ ngay'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        OutlinedButton(
                          onPressed: () => provider.signOutGoogle(),
                          child: const Text('Đăng xuất'),
                        ),
                      ],
                    ),
                  ] else ...[
                    const Text(
                      'Đăng nhập bằng Google cá nhân để tự động tạo thư mục LST_ORCHID_MANAGER trên Google Drive và đồng bộ bảng tính Google Sheets cùng hình ảnh.',
                      style: TextStyle(color: AppTheme.textMuted, fontSize: 13),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: () async {
                          final ok = await provider.signInGoogle();
                          if (!mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                ok
                                    ? 'Đăng nhập Google thành công!'
                                    : 'Đăng nhập bị hủy hoặc chưa cấu hình OAuth SHA-1 trên Google Cloud.',
                              ),
                              backgroundColor: ok ? AppTheme.primaryGreen : Colors.orange.shade800,
                            ),
                          );
                        },
                        icon: const Icon(Icons.login),
                        label: const Text('Đăng nhập Google'),
                      ),
                    ),
                  ],
                  const Divider(height: 24),
                  Text(
                    'Đồng bộ gần nhất: ${AppFormatters.formatDateTimeDisplay(provider.lastSyncAt)}',
                    style: const TextStyle(fontSize: 12.5, color: AppTheme.textMuted),
                  ),
                  Text(
                    'Tác vụ đang chờ đồng bộ: ${provider.pendingSyncCount}',
                    style: const TextStyle(fontSize: 12.5, color: AppTheme.textMuted),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          // Sao lưu & Xuất Excel
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Sao lưu & Xuất dữ liệu Excel',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15.5)),
                  const SizedBox(height: 8),
                  const Text(
                    'Xuất toàn bộ danh sách cây lan và lịch sử chăm sóc thành file .xlsx để theo dõi trên máy tính.',
                    style: TextStyle(fontSize: 13, color: AppTheme.textMuted),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: _isExporting ? null : () => _handleExportExcel(uploadToDrive: false),
                      icon: const Icon(Icons.table_view),
                      label: const Text('Xuất file Excel (.xlsx) về máy'),
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: (_isExporting || !provider.isSignedIn)
                          ? null
                          : () => _handleExportExcel(uploadToDrive: true),
                      icon: const Icon(Icons.cloud_upload),
                      label: const Text('Xuất Excel & Sao lưu lên Google Drive'),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          // Nhật ký đồng bộ Google Drive
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Nhật ký đồng bộ gần đây',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                  const Divider(),
                  if (provider.syncHistory.isEmpty)
                    const Text('Chưa có lịch sử đồng bộ.', style: TextStyle(color: AppTheme.textMuted, fontSize: 12.5))
                  else
                    ...provider.syncHistory.take(8).map((entry) {
                      final ok = entry['ok'] == true;
                      return ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(
                          ok ? Icons.check_circle_outline : Icons.error_outline,
                          color: ok ? AppTheme.primaryGreen : Colors.red.shade700,
                          size: 20,
                        ),
                        title: Text(
                          AppFormatters.formatDateTimeDisplay(entry['time']?.toString()),
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(
                          (entry['msg'] ?? '').toString(),
                          style: const TextStyle(fontSize: 11.5),
                        ),
                      );
                    }),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          // Thông tin ứng dụng
          const Card(
            child: ListTile(
              leading: Icon(Icons.info_outline, color: AppTheme.primaryGreen),
              title: Text(AppConstants.appName),
              subtitle: Text(
                'Phiên bản ${AppConstants.appVersion}\n'
                'Quyền Google Drive tối thiểu: drive.file\n'
                'Dữ liệu lưu cục bộ (SQLite) & đồng bộ Google Sheets',
              ),
            ),
          ),
        ],
      ),
    );
  }
}
