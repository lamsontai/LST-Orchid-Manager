import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_theme.dart';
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
    // Bỏ qua nếu màn hình Quét QR không còn đang hiển thị trên cùng
    if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;

    final raw = capture.barcodes.isNotEmpty ? capture.barcodes.first.rawValue : null;
    if (raw == null || raw.trim().isEmpty) return;

    setState(() => _isProcessing = true);
    try {
      // Tạm dừng camera ngay lập tức để không quét lặp khi chuyển trang
      await _controller.stop();

      final provider = context.read<AppProvider>();
      final found = await provider.lookupByQrCode(raw);
      if (!mounted) return;

      if (found != null) {
        await Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => OrchidDetailScreen(maCay: found.maCay)),
        );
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
        // Chỉ khởi động lại camera nếu vẫn đang ở tab Quét QR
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
                    : 'Đưa mã QR hoặc mã vạch (VD: ORC-000001) vào giữa khung để xem hồ sơ cây.',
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
