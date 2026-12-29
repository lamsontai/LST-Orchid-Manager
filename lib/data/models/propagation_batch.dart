class PropagationBatch {
  final String batchId;
  final String parentOrchidId;
  final String propagationDate;
  final int childCount;
  final double parentCostBefore;
  final double allocatedPerPlant;
  final String note;
  final String createdAt;
  final String updatedAt;
  final int version;
  final bool isDeleted;

  const PropagationBatch({
    required this.batchId,
    required this.parentOrchidId,
    required this.propagationDate,
    required this.childCount,
    required this.parentCostBefore,
    required this.allocatedPerPlant,
    this.note = '',
    required this.createdAt,
    required this.updatedAt,
    this.version = 1,
    this.isDeleted = false,
  });


  PropagationBatch copyWith({
    String? parentOrchidId,
    String? propagationDate,
    int? childCount,
    double? parentCostBefore,
    double? allocatedPerPlant,
    String? note,
    String? updatedAt,
    int? version,
    bool? isDeleted,
  }) {
    return PropagationBatch(
      batchId: batchId,
      parentOrchidId: parentOrchidId ?? this.parentOrchidId,
      propagationDate: propagationDate ?? this.propagationDate,
      childCount: childCount ?? this.childCount,
      parentCostBefore: parentCostBefore ?? this.parentCostBefore,
      allocatedPerPlant: allocatedPerPlant ?? this.allocatedPerPlant,
      note: note ?? this.note,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      version: version ?? this.version,
      isDeleted: isDeleted ?? this.isDeleted,
    );
  }

  Map<String, dynamic> toMap() => {
        'batch_id': batchId,
        'parent_orchid_id': parentOrchidId,
        'propagation_date': propagationDate,
        'child_count': childCount,
        'parent_cost_before': parentCostBefore,
        'allocated_per_plant': allocatedPerPlant,
        'note': note,
        'created_at': createdAt,
        'updated_at': updatedAt,
        'version': version,
        'is_deleted': isDeleted ? 1 : 0,
      };

  factory PropagationBatch.fromMap(Map<String, dynamic> m) => PropagationBatch(
        batchId: (m['batch_id'] ?? '').toString(),
        parentOrchidId: (m['parent_orchid_id'] ?? '').toString(),
        propagationDate: (m['propagation_date'] ?? '').toString(),
        childCount: (m['child_count'] is int)
            ? m['child_count'] as int
            : int.tryParse((m['child_count'] ?? '1').toString()) ?? 1,
        parentCostBefore: (m['parent_cost_before'] is num)
            ? (m['parent_cost_before'] as num).toDouble()
            : double.tryParse((m['parent_cost_before'] ?? '0').toString()) ?? 0,
        allocatedPerPlant: (m['allocated_per_plant'] is num)
            ? (m['allocated_per_plant'] as num).toDouble()
            : double.tryParse((m['allocated_per_plant'] ?? '0').toString()) ?? 0,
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
    'batch_id',
    'parent_orchid_id',
    'propagation_date',
    'child_count',
    'parent_cost_before',
    'allocated_per_plant',
    'note',
    'created_at',
    'updated_at',
    'version',
    'is_deleted',
  ];

  List<Object> toSheetRow() => [
        batchId,
        parentOrchidId,
        propagationDate,
        childCount,
        parentCostBefore,
        allocatedPerPlant,
        note,
        createdAt,
        updatedAt,
        version,
        isDeleted ? 'TRUE' : 'FALSE',
      ];

  factory PropagationBatch.fromSheetRow(List<Object?> row) {
    String c(int i) => i < row.length && row[i] != null ? row[i].toString().trim() : '';
    return PropagationBatch(
      batchId: c(0),
      parentOrchidId: c(1),
      propagationDate: c(2),
      childCount: int.tryParse(c(3)) ?? 1,
      parentCostBefore: double.tryParse(c(4)) ?? 0,
      allocatedPerPlant: double.tryParse(c(5)) ?? 0,
      note: c(6),
      createdAt: c(7),
      updatedAt: c(8),
      version: int.tryParse(c(9)) ?? 1,
      isDeleted: c(10).toUpperCase() == 'TRUE',
    );
  }
}
