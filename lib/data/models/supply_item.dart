class SupplyItem {
  final String itemId;
  final String itemCode;
  final String itemName;
  final String category; // FERTILIZER | PESTICIDE
  final String activeIngredient;
  final String specification;
  final String unit;
  final String note;
  final String createdAt;
  final String updatedAt;
  final int version;
  final bool isDeleted;

  const SupplyItem({
    required this.itemId,
    required this.itemCode,
    required this.itemName,
    required this.category,
    this.activeIngredient = '',
    this.specification = '',
    required this.unit,
    this.note = '',
    required this.createdAt,
    required this.updatedAt,
    this.version = 1,
    this.isDeleted = false,
  });

  SupplyItem copyWith({
    String? itemCode,
    String? itemName,
    String? activeIngredient,
    String? specification,
    String? unit,
    String? note,
    String? updatedAt,
    int? version,
    bool? isDeleted,
  }) {
    return SupplyItem(
      itemId: itemId,
      itemCode: itemCode ?? this.itemCode,
      itemName: itemName ?? this.itemName,
      category: category,
      activeIngredient: activeIngredient ?? this.activeIngredient,
      specification: specification ?? this.specification,
      unit: unit ?? this.unit,
      note: note ?? this.note,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      version: version ?? this.version,
      isDeleted: isDeleted ?? this.isDeleted,
    );
  }

  Map<String, dynamic> toMap() => {
        'item_id': itemId,
        'item_code': itemCode,
        'item_name': itemName,
        'category': category,
        'active_ingredient': activeIngredient,
        'specification': specification,
        'unit': unit,
        'note': note,
        'created_at': createdAt,
        'updated_at': updatedAt,
        'version': version,
        'is_deleted': isDeleted ? 1 : 0,
      };

  factory SupplyItem.fromMap(Map<String, dynamic> m) => SupplyItem(
        itemId: (m['item_id'] ?? '').toString(),
        itemCode: (m['item_code'] ?? '').toString(),
        itemName: (m['item_name'] ?? '').toString(),
        category: (m['category'] ?? 'FERTILIZER').toString(),
        activeIngredient: (m['active_ingredient'] ?? '').toString(),
        specification: (m['specification'] ?? '').toString(),
        unit: (m['unit'] ?? 'gram').toString(),
        note: (m['note'] ?? '').toString(),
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
    'item_id',
    'item_code',
    'item_name',
    'category',
    'active_ingredient',
    'specification',
    'unit',
    'note',
    'created_at',
    'updated_at',
    'version',
    'is_deleted',
  ];

  List<Object> toSheetRow() => [
        itemId,
        itemCode,
        itemName,
        category,
        activeIngredient,
        specification,
        unit,
        note,
        createdAt,
        updatedAt,
        version,
        isDeleted ? 'TRUE' : 'FALSE',
      ];

  factory SupplyItem.fromSheetRow(List<Object?> row) {
    String c(int i) => i < row.length && row[i] != null ? row[i].toString().trim() : '';
    return SupplyItem(
      itemId: c(0),
      itemCode: c(1),
      itemName: c(2),
      category: c(3).isEmpty ? 'FERTILIZER' : c(3),
      activeIngredient: c(4),
      specification: c(5),
      unit: c(6).isEmpty ? 'gram' : c(6),
      note: c(7),
      createdAt: c(8),
      updatedAt: c(9),
      version: int.tryParse(c(10)) ?? 1,
      isDeleted: c(11).toUpperCase() == 'TRUE',
    );
  }
}
