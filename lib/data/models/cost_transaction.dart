class CostTransaction {
  final String txId;
  final String txDate;
  final String orchidId;
  final String maCay;
  final String txType;
  final double amount;
  final String description;
  final String? refId;
  final bool isReversed;
  final String? reversedByTxId;
  final String createdAt;
  final String updatedAt;
  final int version;
  final bool isDeleted;

  const CostTransaction({
    required this.txId,
    required this.txDate,
    required this.orchidId,
    required this.maCay,
    required this.txType,
    required this.amount,
    this.description = '',
    this.refId,
    this.isReversed = false,
    this.reversedByTxId,
    required this.createdAt,
    required this.updatedAt,
    this.version = 1,
    this.isDeleted = false,
  });

  CostTransaction copyWith({
    String? txId,
    String? txDate,
    String? orchidId,
    String? maCay,
    String? txType,
    double? amount,
    String? description,
    String? refId,
    bool? isReversed,
    String? reversedByTxId,
    String? createdAt,
    String? updatedAt,
    int? version,
    bool? isDeleted,
  }) {
    return CostTransaction(
      txId: txId ?? this.txId,
      txDate: txDate ?? this.txDate,
      orchidId: orchidId ?? this.orchidId,
      maCay: maCay ?? this.maCay,
      txType: txType ?? this.txType,
      amount: amount ?? this.amount,
      description: description ?? this.description,
      refId: refId ?? this.refId,
      isReversed: isReversed ?? this.isReversed,
      reversedByTxId: reversedByTxId ?? this.reversedByTxId,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      version: version ?? this.version,
      isDeleted: isDeleted ?? this.isDeleted,
    );
  }

  Map<String, dynamic> toMap() => {
        'tx_id': txId,
        'tx_date': txDate,
        'orchid_id': orchidId,
        'ma_cay': maCay,
        'tx_type': txType,
        'amount': amount,
        'description': description,
        'ref_id': refId,
        'is_reversed': isReversed ? 1 : 0,
        'reversed_by_tx_id': reversedByTxId,
        'created_at': createdAt,
        'updated_at': updatedAt,
        'version': version,
        'is_deleted': isDeleted ? 1 : 0,
      };

  factory CostTransaction.fromMap(Map<String, dynamic> m) => CostTransaction(
        txId: (m['tx_id'] ?? '').toString(),
        txDate: (m['tx_date'] ?? '').toString(),
        orchidId: (m['orchid_id'] ?? '').toString(),
        maCay: (m['ma_cay'] ?? '').toString(),
        txType: (m['tx_type'] ?? '').toString(),
        amount: (m['amount'] is num)
            ? (m['amount'] as num).toDouble()
            : double.tryParse((m['amount'] ?? '0').toString()) ?? 0,
        description: (m['description'] ?? '').toString(),
        refId: m['ref_id']?.toString(),
        isReversed: m['is_reversed'] == 1 ||
            m['is_reversed'] == true ||
            m['is_reversed']?.toString().toUpperCase() == 'TRUE',
        reversedByTxId: m['reversed_by_tx_id']?.toString(),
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
    'tx_id',
    'tx_date',
    'orchid_id',
    'ma_cay',
    'tx_type',
    'amount',
    'description',
    'ref_id',
    'is_reversed',
    'reversed_by_tx_id',
    'created_at',
    'updated_at',
    'version',
    'is_deleted',
  ];

  List<Object> toSheetRow() => [
        txId,
        txDate,
        orchidId,
        maCay,
        txType,
        amount,
        description,
        refId ?? '',
        isReversed ? 'TRUE' : 'FALSE',
        reversedByTxId ?? '',
        createdAt,
        updatedAt,
        version,
        isDeleted ? 'TRUE' : 'FALSE',
      ];

  factory CostTransaction.fromSheetRow(List<Object?> row) {
    String c(int i) => i < row.length && row[i] != null ? row[i].toString().trim() : '';
    return CostTransaction(
      txId: c(0),
      txDate: c(1),
      orchidId: c(2),
      maCay: c(3),
      txType: c(4),
      amount: double.tryParse(c(5)) ?? 0,
      description: c(6),
      refId: c(7).isEmpty ? null : c(7),
      isReversed: c(8).toUpperCase() == 'TRUE',
      reversedByTxId: c(9).isEmpty ? null : c(9),
      createdAt: c(10),
      updatedAt: c(11),
      version: int.tryParse(c(12)) ?? 1,
      isDeleted: c(13).toUpperCase() == 'TRUE',
    );
  }
}
