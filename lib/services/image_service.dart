import 'dart:io';
import 'dart:typed_data';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

class ImageService {
  final ImagePicker _picker = ImagePicker();

  Future<Directory> _getOrchidImageDir(String maCay) async {
    final appDir = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(appDir.path, 'orchid_images', maCay));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  /// Chụp ảnh từ camera và tự động nén tối ưu (giữ độ nét hoa lan, giảm dung lượng)
  Future<File?> captureFromCamera(String maCay) async {
    final picked = await _picker.pickImage(
      source: ImageSource.camera,
      imageQuality: 92,
    );
    if (picked == null) return null;
    return _compressAndSave(File(picked.path), maCay);
  }

  /// Chọn nhiều ảnh từ thư viện và nén tối ưu
  Future<List<File>> pickMultipleFromGallery(String maCay) async {
    final pickedList = await _picker.pickMultiImage(imageQuality: 92);
    final results = <File>[];
    for (final item in pickedList) {
      final compressed = await _compressAndSave(File(item.path), maCay);
      if (compressed != null) {
        results.add(compressed);
      }
    }
    return results;
  }

  Future<File?> _compressAndSave(File source, String maCay) async {
    final dir = await _getOrchidImageDir(maCay);
    final fileName = 'IMG_${DateTime.now().millisecondsSinceEpoch}.jpg';
    final targetPath = p.join(dir.path, fileName);

    try {
      final result = await FlutterImageCompress.compressAndGetFile(
        source.absolute.path,
        targetPath,
        quality: 85,
        minWidth: 1600,
        minHeight: 1600,
      );
      if (result != null) {
        return File(result.path);
      }
    } catch (_) {
      // Fallback: sao chép trực tiếp nếu thiết bị không hỗ trợ nén phần cứng
    }
    return source.copy(targetPath);
  }

  Future<File> saveDownloadedBytes(String maCay, String imageId, Uint8List bytes) async {
    final dir = await _getOrchidImageDir(maCay);
    final targetPath = p.join(dir.path, '$imageId.jpg');
    final file = File(targetPath);
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }
}
