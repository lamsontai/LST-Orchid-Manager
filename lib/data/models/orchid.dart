class Orchid {
  final String recordId;
  final String maCay;
  final String tenCay;
  final String maChau;
  final String? avatarImageId;
  final String? ngaySoHuu;
  final String nguonGoc;
  final double giaMua;
  final String mauHoa;
  final String? ngayNoHoa;
  final String viTri;
  final String tinhTrang;
  final String ghiChu;
  final String qrCodeValue;
  final String? parentId;
  final double initialPotCost;
  final double initialHookCost;
  final double allocatedParentCost;
  final String? propagationDate;
  final String? propagationBatchId;
  final String createdAt;
  final String updatedAt;
  final int version;
  final bool isDeleted;

  const Orchid({
    required this.recordId,
    required this.maCay,
    required this.tenCay,
    required this.maChau,
    this.avatarImageId,
    this.ngaySoHuu,
    this.nguonGoc = '',
    this.giaMua = 0,
    this.mauHoa = '',
    this.ngayNoHoa,
    this.viTri = '',
    this.tinhTrang = 'Đang phát triển',
    this.ghiChu = '',
    required this.qrCodeValue,
    this.parentId,
    this.initialPotCost = 0,
    this.initialHookCost = 0,
    this.allocatedParentCost = 0,
    this.propagationDate,
    this.propagationBatchId,
    required this.createdAt,
    required this.updatedAt,
    this.version = 1,
    this.isDeleted = false,
  });

  String get displayCodeAndPot => '$maCay • $maChau';

  bool get isActiveForElectricity => !isDeleted && tinhTrang != 'Đã chia sẻ / Chết';

  Orchid copyWith({
    String? recordId,
    String? maCay,
    String? tenCay,
    String? maChau,
    String? avatarImageId,
    bool clearAvatar = false,
    String? ngaySoHuu,
    String? nguonGoc,
    double? giaMua,
    String? mauHoa,
    String? ngayNoHoa,
    String? viTri,
    String? tinhTrang,
    String? ghiChu,
    String? qrCodeValue,
    String? parentId,
    bool clearParent = false,
    double? initialPotCost,
    double? initialHookCost,
    double? allocatedParentCost,
    String? propagationDate,
    bool clearPropagationDate = false,
    String? propagationBatchId,
    bool clearPropagationBatch = false,
    String? createdAt,
    String? updatedAt,
    int? version,
    bool? isDeleted,
  }) {
    return Orchid(
      recordId: recordId ?? this.recordId,
      maCay: maCay ?? this.maCay,
      tenCay: tenCay ?? this.tenCay,
      maChau: maChau ?? this.maChau,
      avatarImageId: clearAvatar ? null : (avatarImageId ?? this.avatarImageId),
      ngaySoHuu: ngaySoHuu ?? this.ngaySoHuu,
      nguonGoc: nguonGoc ?? this.nguonGoc,
      giaMua: giaMua ?? this.giaMua,
      mauHoa: mauHoa ?? this.mauHoa,
      ngayNoHoa: ngayNoHoa ?? this.ngayNoHoa,
      viTri: viTri ?? this.viTri,
      tinhTrang: tinhTrang ?? this.tinhTrang,
      ghiChu: ghiChu ?? this.ghiChu,
      qrCodeValue: qrCodeValue ?? this.qrCodeValue,
      parentId: clearParent ? null : (parentId ?? this.parentId),
      initialPotCost: initialPotCost ?? this.initialPotCost,
      initialHookCost: initialHookCost ?? this.initialHookCost,
      allocatedParentCost: allocatedParentCost ?? this.allocatedParentCost,
      propagationDate: clearPropagationDate ? null : (propagationDate ?? this.propagationDate),
      propagationBatchId: clearPropagationBatch ? null : (propagationBatchId ?? this.propagationBatchId),
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      version: version ?? this.version,
      isDeleted: isDeleted ?? this.isDeleted,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'record_id': recordId,
      'ma_cay': maCay,
      'ten_cay': tenCay,
      'ma_chau': maChau,
      'avatar_image_id': avatarImageId,
      'ngay_so_huu': ngaySoHuu,
      'nguon_goc': nguonGoc,
      'gia_mua': giaMua,
      'mau_hoa': mauHoa,
      'ngay_no_hoa': ngayNoHoa,
      'vi_tri': viTri,
      'tinh_trang': tinhTrang,
      'ghi_chu': ghiChu,
      'qr_code_value': qrCodeValue,
      'parent_id': parentId,
      'initial_pot_cost': initialPotCost,
      'initial_hook_cost': initialHookCost,
      'allocated_parent_cost': allocatedParentCost,
      'propagation_date': propagationDate,
      'propagation_batch_id': propagationBatchId,
      'created_at': createdAt,
      'updated_at': updatedAt,
      'version': version,
      'is_deleted': isDeleted ? 1 : 0,
    };
  }

  static double _toDouble(dynamic val) {
    if (val == null) return 0;
    if (val is num) return val.toDouble();
    return double.tryParse(val.toString()) ?? 0;
  }

  factory Orchid.fromMap(Map<String, dynamic> map) {
    final ma = (map['ma_cay'] ?? '').toString();
    final recId = (map['record_id'] ?? '').toString().trim();
    final parent = map['parent_id']?.toString().trim();
    final propDate = map['propagation_date']?.toString().trim();
    final propBatch = map['propagation_batch_id']?.toString().trim();
    return Orchid(
      recordId: recId.isEmpty ? ma : recId,
      maCay: ma,
      tenCay: (map['ten_cay'] ?? '').toString(),
      maChau: (map['ma_chau'] ?? '').toString(),
      avatarImageId: map['avatar_image_id']?.toString(),
      ngaySoHuu: map['ngay_so_huu']?.toString(),
      nguonGoc: (map['nguon_goc'] ?? '').toString(),
      giaMua: _toDouble(map['gia_mua']),
      mauHoa: (map['mau_hoa'] ?? '').toString(),
      ngayNoHoa: map['ngay_no_hoa']?.toString(),
      viTri: (map['vi_tri'] ?? '').toString(),
      tinhTrang: (map['tinh_trang'] ?? 'Đang phát triển').toString(),
      ghiChu: (map['ghi_chu'] ?? '').toString(),
      qrCodeValue: (map['qr_code_value'] ?? ma).toString(),
      parentId: (parent == null || parent.isEmpty) ? null : parent,
      initialPotCost: _toDouble(map['initial_pot_cost']),
      initialHookCost: _toDouble(map['initial_hook_cost']),
      allocatedParentCost: _toDouble(map['allocated_parent_cost']),
      propagationDate: (propDate == null || propDate.isEmpty) ? null : propDate,
      propagationBatchId: (propBatch == null || propBatch.isEmpty) ? null : propBatch,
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

  // 24 cột (giữ nguyên 19 cột V1.4 ở đầu để tương thích ngược tuyệt đối với Google Sheets cũ)
  static const List<String> sheetHeaders = [
    'ma_cay',
    'ten_cay',
    'ma_chau',
    'avatar_image_id',
    'ngay_so_huu',
    'nguon_goc',
    'gia_mua',
    'mau_hoa',
    'ngay_no_hoa',
    'vi_tri',
    'tinh_trang',
    'ghi_chu',
    'qr_code_value',
    'created_at',
    'updated_at',
    'version',
    'is_deleted',
    'record_id',
    'parent_id',
    'initial_pot_cost',
    'initial_hook_cost',
    'allocated_parent_cost',
    'propagation_date',
    'propagation_batch_id',
  ];

  List<Object> toSheetRow() {
    return [
      maCay,
      tenCay,
      maChau,
      avatarImageId ?? '',
      ngaySoHuu ?? '',
      nguonGoc,
      giaMua,
      mauHoa,
      ngayNoHoa ?? '',
      viTri,
      tinhTrang,
      ghiChu,
      qrCodeValue,
      createdAt,
      updatedAt,
      version,
      isDeleted ? 'TRUE' : 'FALSE',
      recordId,
      parentId ?? '',
      initialPotCost,
      initialHookCost,
      allocatedParentCost,
      propagationDate ?? '',
      propagationBatchId ?? '',
    ];
  }

  factory Orchid.fromSheetRow(List<Object?> row) {
    String cell(int index) =>
        index < row.length && row[index] != null ? row[index].toString().trim() : '';
    final ma = cell(0);
    final recId = cell(17).isEmpty ? ma : cell(17);
    final parent = cell(18);
    return Orchid(
      recordId: recId,
      maCay: ma,
      tenCay: cell(1),
      maChau: cell(2),
      avatarImageId: cell(3).isEmpty ? null : cell(3),
      ngaySoHuu: cell(4).isEmpty ? null : cell(4),
      nguonGoc: cell(5),
      giaMua: double.tryParse(cell(6)) ?? 0,
      mauHoa: cell(7),
      ngayNoHoa: cell(8).isEmpty ? null : cell(8),
      viTri: cell(9),
      tinhTrang: cell(10).isEmpty ? 'Đang phát triển' : cell(10),
      ghiChu: cell(11),
      qrCodeValue: cell(12).isEmpty ? ma : cell(12),
      createdAt: cell(13),
      updatedAt: cell(14),
      version: int.tryParse(cell(15)) ?? 1,
      isDeleted: cell(16).toUpperCase() == 'TRUE',
      parentId: parent.isEmpty ? null : parent,
      initialPotCost: double.tryParse(cell(19)) ?? 0,
      initialHookCost: double.tryParse(cell(20)) ?? 0,
      allocatedParentCost: double.tryParse(cell(21)) ?? 0,
      propagationDate: cell(22).isEmpty ? null : cell(22),
      propagationBatchId: cell(23).isEmpty ? null : cell(23),
    );
  }
}
