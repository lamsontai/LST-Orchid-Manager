import 'dart:io';
import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../data/models/orchid.dart';
import '../../data/models/orchid_image.dart';

class OrchidCard extends StatelessWidget {
  final Orchid orchid;
  final OrchidImage? avatar;
  final bool isGrid;
  final VoidCallback onTap;

  const OrchidCard({
    super.key,
    required this.orchid,
    required this.avatar,
    required this.onTap,
    this.isGrid = false,
  });

  Color _statusColor(String status) {
    switch (status) {
      case 'Đang có hoa':
        return const Color(0xFFD81B60);
      case 'Đang phát triển':
        return const Color(0xFF2E7D32);
      case 'Nghỉ hoa':
        return const Color(0xFFEF6C00);
      case 'Đang chăm đặc biệt':
        return const Color(0xFF6A1B9A);
      default:
        return Colors.grey.shade600;
    }
  }

  Widget _buildImage({double? width, double? height}) {
    if (avatar?.localPath != null && File(avatar!.localPath!).existsSync()) {
      return Image.file(
        File(avatar!.localPath!),
        width: width,
        height: height,
        fit: BoxFit.cover,
      );
    }
    return Container(
      width: width,
      height: height,
      color: AppTheme.lightGreenSurface,
      child: const Icon(Icons.local_florist, color: AppTheme.primaryGreen, size: 36),
    );
  }

  @override
  Widget build(BuildContext context) {
    final badgeColor = _statusColor(orchid.tinhTrang);

    if (isGrid) {
      return Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    _buildImage(),
                    Positioned(
                      top: 6,
                      left: 6,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                        decoration: BoxDecoration(
                          color: Colors.black54,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          orchid.maCay,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(8.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      orchid.tenCay,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Chậu: ${orchid.maChau} • ${orchid.viTri.isEmpty ? "Chưa rõ vị trí" : orchid.viTri}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 11.5, color: AppTheme.textMuted),
                    ),
                    const SizedBox(height: 5),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: badgeColor.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        orchid.tinhTrang,
                        style: TextStyle(color: badgeColor, fontSize: 10.5, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: _buildImage(width: 78, height: 78),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          orchid.maCay,
                          style: const TextStyle(
                            color: AppTheme.primaryGreen,
                            fontWeight: FontWeight.w700,
                            fontSize: 12.5,
                          ),
                        ),
                        const Spacer(),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: badgeColor.withOpacity(0.12),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            orchid.tinhTrang,
                            style: TextStyle(color: badgeColor, fontSize: 11, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      orchid.tenCay,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const Icon(Icons.yard_outlined, size: 14, color: AppTheme.textMuted),
                        const SizedBox(width: 4),
                        Text('Chậu: ${orchid.maChau}', style: const TextStyle(fontSize: 12.5, color: AppTheme.textMuted)),
                        if (orchid.viTri.isNotEmpty) ...[
                          const SizedBox(width: 10),
                          const Icon(Icons.place_outlined, size: 14, color: AppTheme.textMuted),
                          const SizedBox(width: 2),
                          Expanded(
                            child: Text(
                              orchid.viTri,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 12.5, color: AppTheme.textMuted),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
