import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_theme.dart';
import '../../data/models/orchid.dart';
import '../../providers/app_provider.dart';
import 'orchid_detail_screen.dart';

class QrScannerScreen extends StatefulWidget {
  const QrScannerScreen({super.key});

  @override
  State<QrScannerScreen> createState() => _QrScannerScreenState();
}

class _QrScannerScreenState extends State<QrScannerScreen> {
  final MobileScannerController _controller = MobileScannerController(
    detectionSpeed: DetectionSpeed.noDuplicates,
  );
  bool _isProcessing = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (_isProcessing) return;
    if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;

    final raw = capture.barcodes.isNotEmpty ? capture.barcodes.first.rawValue : null;
    if (raw == null || raw.trim().isEmpty) return;

    setState(() => _isProcessing = true);
    try {
      await _controller.stop();

      final provider = context.read<AppProvider>();
      final matches = await provider.lookupByQrCode(raw);
      if (!mounted) return;

      if (matches.length == 1) {
        await Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => OrchidDetailScreen(recordId: matches.first.recordId)),
        );
      } else if (matches.length > 1) {
        // Nếu quét mã cũ chỉ có Mã cây và trùng nhiều chậu -> cho người dùng chọn đúng chậu
        final chosen = await showDialog<Orchid>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text('Chọn chậu thuộc mã $raw'),
            content: SizedBox(
              width: double.maxFinite,
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: matches.length,
                itemBuilder: (_, idx) {
                  final item = matches[idx];
                  return ListTile(
                    leading: const Icon(Icons.yard_outlined, color: AppTheme.primaryGreen),
                    title: Text('Chậu ${item.maChau} — ${item.tenCay}'),
                    subtitle: Text(item.viTri.isEmpty ? item.tinhTrang : '${item.tinhTrang} • ${item.viTri}'),
                    onTap: () => Navigator.pop(ctx, item),
                  );
                },
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Đóng')),
            ],
          ),
        );
        if (chosen != null && mounted) {
          await Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => OrchidDetailScreen(recordId: chosen.recordId)),
          );
        }
      } else {
        final hasNet = await provider.syncService.hasInternet();
        if (!mounted) return;
        final msg = !hasNet
            ? 'Chưa có dữ liệu mã "$raw" trên máy. Hãy kết nối Internet để truy xuất từ Google Drive.'
            : 'Không tìm thấy cây lan nào có mã "$raw".';
        await showDialog(
          context: context,
          builder: (_) => AlertDialog(
            title: const Text('Kết quả quét mã'),
            content: Text(msg),
            actions: [
              ElevatedButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Đóng'),
              ),
            ],
          ),
        );
      }
    } finally {
      await Future.delayed(const Duration(milliseconds: 500));
      if (mounted) {
        setState(() => _isProcessing = false);
        if (ModalRoute.of(context)?.isCurrent == true) {
          await _controller.start();
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Quét QR Code / Mã vạch'),
        actions: [
          IconButton(
            tooltip: 'Bật/Tắt đèn flash',
            icon: const Icon(Icons.flash_on),
            onPressed: () => _controller.toggleTorch(),
          ),
        ],
      ),
      body: Stack(
        children: [
          MobileScanner(
            controller: _controller,
            onDetect: _onDetect,
          ),
          Center(
            child: Container(
              width: 240,
              height: 240,
              decoration: BoxDecoration(
                border: Border.all(color: AppTheme.secondaryGreen, width: 3),
                borderRadius: BorderRadius.circular(18),
              ),
            ),
          ),
          Positioned(
            bottom: 32,
            left: 24,
            right: 24,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: Colors.black87,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                _isProcessing
                    ? 'Đang tra cứu hồ sơ cây lan...'
                    : 'Đưa mã QR hoặc mã vạch vào giữa khung để xem hồ sơ cây.',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white, fontSize: 13),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
