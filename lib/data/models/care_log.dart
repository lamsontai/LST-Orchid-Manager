class CareLog {
  final String logId;
  final String orchidId;
  final String maCay;
  final String ngayThucHien;
  final String loaiSuKien;
  final String noiDung;
  final String createdAt;
  final String updatedAt;
  final int version;
  final bool isDeleted;

  const CareLog({
    required this.logId,
    required this.orchidId,
    required this.maCay,
    required this.ngayThucHien,
    required this.loaiSuKien,
    required this.noiDung,
    required this.createdAt,
    required this.updatedAt,
    this.version = 1,
    this.isDeleted = false,
  });

  CareLog copyWith({
    String? logId,
    String? orchidId,
    String? maCay,
    String? ngayThucHien,
    String? loaiSuKien,
    String? noiDung,
    String? createdAt,
    String? updatedAt,
    int? version,
    bool? isDeleted,
  }) {
    return CareLog(
      logId: logId ?? this.logId,
      orchidId: orchidId ?? this.orchidId,
      maCay: maCay ?? this.maCay,
      ngayThucHien: ngayThucHien ?? this.ngayThucHien,
      loaiSuKien: loaiSuKien ?? this.loaiSuKien,
      noiDung: noiDung ?? this.noiDung,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      version: version ?? this.version,
      isDeleted: isDeleted ?? this.isDeleted,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'log_id': logId,
      'orchid_id': orchidId,
      'ma_cay': maCay,
      'ngay_thuc_hien': ngayThucHien,
      'loai_su_kien': loaiSuKien,
      'noi_dung': noiDung,
      'created_at': createdAt,
      'updated_at': updatedAt,
      'version': version,
      'is_deleted': isDeleted ? 1 : 0,
    };
  }

  factory CareLog.fromMap(Map<String, dynamic> map) {
    final ma = (map['ma_cay'] ?? '').toString();
    final oid = (map['orchid_id'] ?? '').toString().trim();
    return CareLog(
      logId: (map['log_id'] ?? '').toString(),
      orchidId: oid.isEmpty ? ma : oid,
      maCay: ma,
      ngayThucHien: (map['ngay_thuc_hien'] ?? '').toString(),
      loaiSuKien: (map['loai_su_kien'] ?? 'Tưới nước').toString(),
      noiDung: (map['noi_dung'] ?? '').toString(),
      createdAt: (map['created_at'] ?? '').toString(),
      updatedAt: (map['updated_at'] ?? '').toString(),
      version: (map['version'] is int)
          ? map['version'] as int
          : int.tryParse((map['version'] ?? '1').toString()) ?? 1,
      isDeleted: map['is_deleted'] == 1 ||
          map['is_deleted'] == true ||
          map['is_deleted']?.toString().toUpperCase() == 'TRUE',
    );
  }

  static const List<String> sheetHeaders = [
    'log_id',
    'ma_cay',
    'ngay_thuc_hien',
    'loai_su_kien',
    'noi_dung',
    'created_at',
    'updated_at',
    'version',
    'is_deleted',
    'orchid_id',
  ];

  List<Object> toSheetRow() {
    return [
      logId,
      maCay,
      ngayThucHien,
      loaiSuKien,
      noiDung,
      createdAt,
      updatedAt,
      version,
      isDeleted ? 'TRUE' : 'FALSE',
      orchidId,
    ];
  }

  factory CareLog.fromSheetRow(List<Object?> row) {
    String cell(int index) =>
        index < row.length && row[index] != null ? row[index].toString().trim() : '';
    final ma = cell(1);
    final oid = cell(9).isEmpty ? ma : cell(9);
    return CareLog(
      logId: cell(0),
      orchidId: oid,
      maCay: ma,
      ngayThucHien: cell(2),
      loaiSuKien: cell(3).isEmpty ? 'Tưới nước' : cell(3),
      noiDung: cell(4),
      createdAt: cell(5),
      updatedAt: cell(6),
      version: int.tryParse(cell(7)) ?? 1,
      isDeleted: cell(8).toUpperCase() == 'TRUE',
    );
  }
}
