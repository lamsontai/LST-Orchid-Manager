class OrchidImage {
  final String imageId;
  final String orchidId;
  final String maCay;
  final String loaiAnh;
  final bool isAvatar;
  final String? localPath;
  final String? driveFileId;
  final String? driveWebLink;
  final String capturedAt;
  final String updatedAt;
  final bool isDeleted;

  const OrchidImage({
    required this.imageId,
    required this.orchidId,
    required this.maCay,
    this.loaiAnh = 'Ảnh hoa',
    this.isAvatar = false,
    this.localPath,
    this.driveFileId,
    this.driveWebLink,
    required this.capturedAt,
    required this.updatedAt,
    this.isDeleted = false,
  });

  OrchidImage copyWith({
    String? imageId,
    String? orchidId,
    String? maCay,
    String? loaiAnh,
    bool? isAvatar,
    String? localPath,
    String? driveFileId,
    String? driveWebLink,
    String? capturedAt,
    String? updatedAt,
    bool? isDeleted,
  }) {
    return OrchidImage(
      imageId: imageId ?? this.imageId,
      orchidId: orchidId ?? this.orchidId,
      maCay: maCay ?? this.maCay,
      loaiAnh: loaiAnh ?? this.loaiAnh,
      isAvatar: isAvatar ?? this.isAvatar,
      localPath: localPath ?? this.localPath,
      driveFileId: driveFileId ?? this.driveFileId,
      driveWebLink: driveWebLink ?? this.driveWebLink,
      capturedAt: capturedAt ?? this.capturedAt,
      updatedAt: updatedAt ?? this.updatedAt,
      isDeleted: isDeleted ?? this.isDeleted,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'image_id': imageId,
      'orchid_id': orchidId,
      'ma_cay': maCay,
      'loai_anh': loaiAnh,
      'is_avatar': isAvatar ? 1 : 0,
      'local_path': localPath,
      'drive_file_id': driveFileId,
      'drive_web_link': driveWebLink,
      'captured_at': capturedAt,
      'updated_at': updatedAt,
      'is_deleted': isDeleted ? 1 : 0,
    };
  }

  factory OrchidImage.fromMap(Map<String, dynamic> map) {
    final ma = (map['ma_cay'] ?? '').toString();
    final oid = (map['orchid_id'] ?? '').toString().trim();
    return OrchidImage(
      imageId: (map['image_id'] ?? '').toString(),
      orchidId: oid.isEmpty ? ma : oid,
      maCay: ma,
      loaiAnh: (map['loai_anh'] ?? 'Ảnh hoa').toString(),
      isAvatar: map['is_avatar'] == 1 ||
          map['is_avatar'] == true ||
          map['is_avatar']?.toString().toUpperCase() == 'TRUE',
      localPath: map['local_path']?.toString(),
      driveFileId: map['drive_file_id']?.toString(),
      driveWebLink: map['drive_web_link']?.toString(),
      capturedAt: (map['captured_at'] ?? '').toString(),
      updatedAt: (map['updated_at'] ?? '').toString(),
      isDeleted: map['is_deleted'] == 1 ||
          map['is_deleted'] == true ||
          map['is_deleted']?.toString().toUpperCase() == 'TRUE',
    );
  }

  static const List<String> sheetHeaders = [
    'image_id',
    'ma_cay',
    'loai_anh',
    'is_avatar',
    'drive_file_id',
    'drive_web_link',
    'captured_at',
    'updated_at',
    'is_deleted',
    'orchid_id',
  ];

  List<Object> toSheetRow() {
    return [
      imageId,
      maCay,
      loaiAnh,
      isAvatar ? 'TRUE' : 'FALSE',
      driveFileId ?? '',
      driveWebLink ?? '',
      capturedAt,
      updatedAt,
      isDeleted ? 'TRUE' : 'FALSE',
      orchidId,
    ];
  }

  factory OrchidImage.fromSheetRow(List<Object?> row) {
    String cell(int index) =>
        index < row.length && row[index] != null ? row[index].toString().trim() : '';
    final ma = cell(1);
    final oid = cell(9).isEmpty ? ma : cell(9);
    return OrchidImage(
      imageId: cell(0),
      orchidId: oid,
      maCay: ma,
      loaiAnh: cell(2).isEmpty ? 'Ảnh hoa' : cell(2),
      isAvatar: cell(3).toUpperCase() == 'TRUE',
      driveFileId: cell(4).isEmpty ? null : cell(4),
      driveWebLink: cell(5).isEmpty ? null : cell(5),
      capturedAt: cell(6),
      updatedAt: cell(7),
      isDeleted: cell(8).toUpperCase() == 'TRUE',
    );
  }
}
