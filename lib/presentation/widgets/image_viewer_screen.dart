import 'dart:io';
import 'package:flutter/material.dart';
import 'package:photo_view/photo_view.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/orchid_image.dart';

class ImageViewerScreen extends StatelessWidget {
  final OrchidImage image;

  const ImageViewerScreen({super.key, required this.image});

  @override
  Widget build(BuildContext context) {
    final hasLocalFile = image.localPath != null && File(image.localPath!).existsSync();

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black87,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(image.loaiAnh, style: const TextStyle(fontSize: 16)),
            Text(
              'Chụp: ${AppFormatters.formatDateTimeDisplay(image.capturedAt)}',
              style: const TextStyle(fontSize: 11.5, color: Colors.white70),
            ),
          ],
        ),
      ),
      body: hasLocalFile
          ? PhotoView(
              imageProvider: FileImage(File(image.localPath!)),
              minScale: PhotoViewComputedScale.contained,
              maxScale: PhotoViewComputedScale.covered * 3.5,
            )
          : const Center(
              child: Text(
                'Ảnh chưa được tải về máy. Hãy đồng bộ Google Drive để xem.',
                style: TextStyle(color: Colors.white70),
              ),
            ),
    );
  }
}
