class SupplyBatch {
  final String batchId;
  final String itemId;
  final String importDate;
  final double quantityIn;
  final double quantityRemaining;
  final double totalPurchasePrice;
  final double unitCost;
  final String? expiryDate;
  final String supplier;
  final String note;
  final bool isVoided;
  final String createdAt;
  final String updatedAt;
  final int version;
  final bool isDeleted;

  const SupplyBatch({
    required this.batchId,
    required this.itemId,
    required this.importDate,
    required this.quantityIn,
    required this.quantityRemaining,
    required this.totalPurchasePrice,
    required this.unitCost,
    this.expiryDate,
    this.supplier = '',
    this.note = '',
    this.isVoided = false,
    required this.createdAt,
    required this.updatedAt,
    this.version = 1,
    this.isDeleted = false,
  });

  double get remainingValue => quantityRemaining * unitCost;

  bool get isExpired {
    if (expiryDate == null || expiryDate!.trim().isEmpty) return false;
    final dt = DateTime.tryParse(expiryDate!);
    if (dt == null) return false;
    final today = DateTime.now();
    return dt.isBefore(DateTime(today.year, today.month, today.day));
  }

  bool get isExpiringSoon {
    if (expiryDate == null || expiryDate!.trim().isEmpty || isExpired) return false;
    final dt = DateTime.tryParse(expiryDate!);
    if (dt == null) return false;
    final today = DateTime.now();
    final diff = dt.difference(DateTime(today.year, today.month, today.day)).inDays;
    return diff >= 0 && diff <= 30;
  }

  SupplyBatch copyWith({
    String? importDate,
    double? quantityIn,
    double? quantityRemaining,
    double? totalPurchasePrice,
    double? unitCost,
    String? expiryDate,
    bool clearExpiryDate = false,
    String? supplier,
    String? note,
    bool? isVoided,
    String? updatedAt,
    int? version,
    bool? isDeleted,
  }) {
    return SupplyBatch(
      batchId: batchId,
      itemId: itemId,
      importDate: importDate ?? this.importDate,
      quantityIn: quantityIn ?? this.quantityIn,
      quantityRemaining: quantityRemaining ?? this.quantityRemaining,
      totalPurchasePrice: totalPurchasePrice ?? this.totalPurchasePrice,
      unitCost: unitCost ?? this.unitCost,
      expiryDate: clearExpiryDate ? null : (expiryDate ?? this.expiryDate),
      supplier: supplier ?? this.supplier,
      note: note ?? this.note,
      isVoided: isVoided ?? this.isVoided,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      version: version ?? this.version,
      isDeleted: isDeleted ?? this.isDeleted,
    );
  }

  Map<String, dynamic> toMap() => {
        'batch_id': batchId,
        'item_id': itemId,
        'import_date': importDate,
        'quantity_in': quantityIn,
        'quantity_remaining': quantityRemaining,
        'total_purchase_price': totalPurchasePrice,
        'unit_cost': unitCost,
        'expiry_date': expiryDate,
        'supplier': supplier,
        'note': note,
        'is_voided': isVoided ? 1 : 0,
        'created_at': createdAt,
        'updated_at': updatedAt,
        'version': version,
        'is_deleted': isDeleted ? 1 : 0,
      };

  static double _d(dynamic v) => v is num ? v.toDouble() : double.tryParse((v ?? '0').toString()) ?? 0;

  factory SupplyBatch.fromMap(Map<String, dynamic> m) => SupplyBatch(
        batchId: (m['batch_id'] ?? '').toString(),
        itemId: (m['item_id'] ?? '').toString(),
        importDate: (m['import_date'] ?? '').toString(),
        quantityIn: _d(m['quantity_in']),
        quantityRemaining: _d(m['quantity_remaining']),
        totalPurchasePrice: _d(m['total_purchase_price']),
        unitCost: _d(m['unit_cost']),
        expiryDate: m['expiry_date']?.toString(),
        supplier: (m['supplier'] ?? '').toString(),
        note: (m['note'] ?? '').toString(),
        isVoided: m['is_voided'] == 1 ||
            m['is_voided'] == true ||
            m['is_voided']?.toString().toUpperCase() == 'TRUE',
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
    'batch_id',
    'item_id',
    'import_date',
    'quantity_in',
    'quantity_remaining',
    'total_purchase_price',
    'unit_cost',
    'expiry_date',
    'supplier',
    'note',
    'is_voided',
    'created_at',
    'updated_at',
    'version',
    'is_deleted',
  ];

  List<Object> toSheetRow() => [
        batchId,
        itemId,
        importDate,
        quantityIn,
        quantityRemaining,
        totalPurchasePrice,
        unitCost,
        expiryDate ?? '',
        supplier,
        note,
        isVoided ? 'TRUE' : 'FALSE',
        createdAt,
        updatedAt,
        version,
        isDeleted ? 'TRUE' : 'FALSE',
      ];

  factory SupplyBatch.fromSheetRow(List<Object?> row) {
    String c(int i) => i < row.length && row[i] != null ? row[i].toString().trim() : '';
    return SupplyBatch(
      batchId: c(0),
      itemId: c(1),
      importDate: c(2),
      quantityIn: double.tryParse(c(3)) ?? 0,
      quantityRemaining: double.tryParse(c(4)) ?? 0,
      totalPurchasePrice: double.tryParse(c(5)) ?? 0,
      unitCost: double.tryParse(c(6)) ?? 0,
      expiryDate: c(7).isEmpty ? null : c(7),
      supplier: c(8),
      note: c(9),
      isVoided: c(10).toUpperCase() == 'TRUE',
      createdAt: c(11),
      updatedAt: c(12),
      version: int.tryParse(c(13)) ?? 1,
      isDeleted: c(14).toUpperCase() == 'TRUE',
    );
  }
}
