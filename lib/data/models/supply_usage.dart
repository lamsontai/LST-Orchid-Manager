class SupplyUsage {
  final String usageId;
  final String usageGroupId;
  final String usageDate;
  final String itemId;
  final String batchId;
  final String orchidId;
  final String maCay;
  final double quantityUsed;
  final double unitCost;
  final double totalCost;
  final String note;
  final bool isReversed;
  final String createdAt;
  final String updatedAt;
  final int version;
  final bool isDeleted;

  const SupplyUsage({
    required this.usageId,
    required this.usageGroupId,
    required this.usageDate,
    required this.itemId,
    required this.batchId,
    required this.orchidId,
    required this.maCay,
    required this.quantityUsed,
    required this.unitCost,
    required this.totalCost,
    this.note = '',
    this.isReversed = false,
    required this.createdAt,
    required this.updatedAt,
    this.version = 1,
    this.isDeleted = false,
  });

  SupplyUsage copyWith({
    bool? isReversed,
    String? updatedAt,
    int? version,
    bool? isDeleted,
  }) {
    return SupplyUsage(
      usageId: usageId,
      usageGroupId: usageGroupId,
      usageDate: usageDate,
      itemId: itemId,
      batchId: batchId,
      orchidId: orchidId,
      maCay: maCay,
      quantityUsed: quantityUsed,
      unitCost: unitCost,
      totalCost: totalCost,
      note: note,
      isReversed: isReversed ?? this.isReversed,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      version: version ?? this.version,
      isDeleted: isDeleted ?? this.isDeleted,
    );
  }

  Map<String, dynamic> toMap() => {
        'usage_id': usageId,
        'usage_group_id': usageGroupId,
        'usage_date': usageDate,
        'item_id': itemId,
        'batch_id': batchId,
        'orchid_id': orchidId,
        'ma_cay': maCay,
        'quantity_used': quantityUsed,
        'unit_cost': unitCost,
        'total_cost': totalCost,
        'note': note,
        'is_reversed': isReversed ? 1 : 0,
        'created_at': createdAt,
        'updated_at': updatedAt,
        'version': version,
        'is_deleted': isDeleted ? 1 : 0,
      };

  static double _d(dynamic v) => v is num ? v.toDouble() : double.tryParse((v ?? '0').toString()) ?? 0;

  factory SupplyUsage.fromMap(Map<String, dynamic> m) => SupplyUsage(
        usageId: (m['usage_id'] ?? '').toString(),
        usageGroupId: (m['usage_group_id'] ?? '').toString(),
        usageDate: (m['usage_date'] ?? '').toString(),
        itemId: (m['item_id'] ?? '').toString(),
        batchId: (m['batch_id'] ?? '').toString(),
        orchidId: (m['orchid_id'] ?? '').toString(),
        maCay: (m['ma_cay'] ?? '').toString(),
        quantityUsed: _d(m['quantity_used']),
        unitCost: _d(m['unit_cost']),
        totalCost: _d(m['total_cost']),
        note: (m['note'] ?? '').toString(),
        isReversed: m['is_reversed'] == 1 ||
            m['is_reversed'] == true ||
            m['is_reversed']?.toString().toUpperCase() == 'TRUE',
        createdAt: (m['created_at'] ?? '').toString(),
        updatedAt: (m['updated_at'] ?? '').toString(),
        version: (m['version'] is int)
            ? m['version'] as int
            : int.tryParse((m['version'] ?? '1').toString()) ?? 1,
        isDeleted: m['is_deleted'] == 1 ||
            m['is_deleted'] == true ||
            m['is_deleted']?.toString().toUpperCase() == 'TRUE',
      );

  static const List<String> sheetHeaders = [
    'usage_id',
    'usage_group_id',
    'usage_date',
    'item_id',
    'batch_id',
    'orchid_id',
    'ma_cay',
    'quantity_used',
    'unit_cost',
    'total_cost',
    'note',
    'is_reversed',
    'created_at',
    'updated_at',
    'version',
    'is_deleted',
  ];

  List<Object> toSheetRow() => [
        usageId,
        usageGroupId,
        usageDate,
        itemId,
        batchId,
        orchidId,
        maCay,
        quantityUsed,
        unitCost,
        totalCost,
        note,
        isReversed ? 'TRUE' : 'FALSE',
        createdAt,
        updatedAt,
        version,
        isDeleted ? 'TRUE' : 'FALSE',
      ];

  factory SupplyUsage.fromSheetRow(List<Object?> row) {
    String c(int i) => i < row.length && row[i] != null ? row[i].toString().trim() : '';
    return SupplyUsage(
      usageId: c(0),
      usageGroupId: c(1),
      usageDate: c(2),
      itemId: c(3),
      batchId: c(4),
      orchidId: c(5),
      maCay: c(6),
      quantityUsed: double.tryParse(c(7)) ?? 0,
      unitCost: double.tryParse(c(8)) ?? 0,
      totalCost: double.tryParse(c(9)) ?? 0,
      note: c(10),
      isReversed: c(11).toUpperCase() == 'TRUE',
      createdAt: c(12),
      updatedAt: c(13),
      version: int.tryParse(c(14)) ?? 1,
      isDeleted: c(15).toUpperCase() == 'TRUE',
    );
  }
}
