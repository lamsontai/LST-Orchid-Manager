class ElectricityDailyLog {
  final String logId;
  final String logDate;
  final String pumpName;
  final String configId;
  final double kwhConsumed;
  final double totalCost;
  final int activePlantCount;
  final double costPerPlant;
  final String createdAt;
  final String updatedAt;
  final int version;
  final bool isDeleted;

  const ElectricityDailyLog({
    required this.logId,
    required this.logDate,
    required this.pumpName,
    required this.configId,
    required this.kwhConsumed,
    required this.totalCost,
    required this.activePlantCount,
    required this.costPerPlant,
    required this.createdAt,
    required this.updatedAt,
    this.version = 1,
    this.isDeleted = false,
  });

  Map<String, dynamic> toMap() => {
        'log_id': logId,
        'log_date': logDate,
        'pump_name': pumpName,
        'config_id': configId,
        'kwh_consumed': kwhConsumed,
        'total_cost': totalCost,
        'active_plant_count': activePlantCount,
        'cost_per_plant': costPerPlant,
        'created_at': createdAt,
        'updated_at': updatedAt,
        'version': version,
        'is_deleted': isDeleted ? 1 : 0,
      };

  factory ElectricityDailyLog.fromMap(Map<String, dynamic> m) => ElectricityDailyLog(
        logId: (m['log_id'] ?? '').toString(),
        logDate: (m['log_date'] ?? '').toString(),
        pumpName: (m['pump_name'] ?? 'Máy bơm chính').toString(),
        configId: (m['config_id'] ?? '').toString(),
        kwhConsumed: (m['kwh_consumed'] is num)
            ? (m['kwh_consumed'] as num).toDouble()
            : double.tryParse((m['kwh_consumed'] ?? '0').toString()) ?? 0,
        totalCost: (m['total_cost'] is num)
            ? (m['total_cost'] as num).toDouble()
            : double.tryParse((m['total_cost'] ?? '0').toString()) ?? 0,
        activePlantCount: (m['active_plant_count'] is int)
            ? m['active_plant_count'] as int
            : int.tryParse((m['active_plant_count'] ?? '0').toString()) ?? 0,
        costPerPlant: (m['cost_per_plant'] is num)
            ? (m['cost_per_plant'] as num).toDouble()
            : double.tryParse((m['cost_per_plant'] ?? '0').toString()) ?? 0,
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
    'log_id',
    'log_date',
    'pump_name',
    'config_id',
    'kwh_consumed',
    'total_cost',
    'active_plant_count',
    'cost_per_plant',
    'created_at',
    'updated_at',
    'version',
    'is_deleted',
  ];

  List<Object> toSheetRow() => [
        logId,
        logDate,
        pumpName,
        configId,
        kwhConsumed,
        totalCost,
        activePlantCount,
        costPerPlant,
        createdAt,
        updatedAt,
        version,
        isDeleted ? 'TRUE' : 'FALSE',
      ];

  factory ElectricityDailyLog.fromSheetRow(List<Object?> row) {
    String c(int i) => i < row.length && row[i] != null ? row[i].toString().trim() : '';
    return ElectricityDailyLog(
      logId: c(0),
      logDate: c(1),
      pumpName: c(2).isEmpty ? 'Máy bơm chính' : c(2),
      configId: c(3),
      kwhConsumed: double.tryParse(c(4)) ?? 0,
      totalCost: double.tryParse(c(5)) ?? 0,
      activePlantCount: int.tryParse(c(6)) ?? 0,
      costPerPlant: double.tryParse(c(7)) ?? 0,
      createdAt: c(8),
      updatedAt: c(9),
      version: int.tryParse(c(10)) ?? 1,
      isDeleted: c(11).toUpperCase() == 'TRUE',
    );
  }
}
