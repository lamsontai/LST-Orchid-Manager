class PumpConfig {
  final String configId;
  final String pumpName;
  final double powerWatts;
  final double minutesPerDay;
  final double unitPriceKwh;
  final String effectiveFrom;
  final String note;
  final String createdAt;
  final String updatedAt;
  final int version;
  final bool isDeleted;

  const PumpConfig({
    required this.configId,
    this.pumpName = 'Máy bơm chính',
    required this.powerWatts,
    required this.minutesPerDay,
    required this.unitPriceKwh,
    required this.effectiveFrom,
    this.note = '',
    required this.createdAt,
    required this.updatedAt,
    this.version = 1,
    this.isDeleted = false,
  });

  double get dailyKwh => (powerWatts * minutesPerDay) / 60.0 / 1000.0;
  double get dailyCost => dailyKwh * unitPriceKwh;

  Map<String, dynamic> toMap() => {
        'config_id': configId,
        'pump_name': pumpName,
        'power_watts': powerWatts,
        'minutes_per_day': minutesPerDay,
        'unit_price_kwh': unitPriceKwh,
        'effective_from': effectiveFrom,
        'note': note,
        'created_at': createdAt,
        'updated_at': updatedAt,
        'version': version,
        'is_deleted': isDeleted ? 1 : 0,
      };

  factory PumpConfig.fromMap(Map<String, dynamic> m) => PumpConfig(
        configId: (m['config_id'] ?? '').toString(),
        pumpName: (m['pump_name'] ?? 'Máy bơm chính').toString(),
        powerWatts: (m['power_watts'] is num)
            ? (m['power_watts'] as num).toDouble()
            : double.tryParse((m['power_watts'] ?? '0').toString()) ?? 0,
        minutesPerDay: (m['minutes_per_day'] is num)
            ? (m['minutes_per_day'] as num).toDouble()
            : double.tryParse((m['minutes_per_day'] ?? '0').toString()) ?? 0,
        unitPriceKwh: (m['unit_price_kwh'] is num)
            ? (m['unit_price_kwh'] as num).toDouble()
            : double.tryParse((m['unit_price_kwh'] ?? '0').toString()) ?? 0,
        effectiveFrom: (m['effective_from'] ?? '').toString(),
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
    'config_id',
    'pump_name',
    'power_watts',
    'minutes_per_day',
    'unit_price_kwh',
    'effective_from',
    'note',
    'created_at',
    'updated_at',
    'version',
    'is_deleted',
  ];

  List<Object> toSheetRow() => [
        configId,
        pumpName,
        powerWatts,
        minutesPerDay,
        unitPriceKwh,
        effectiveFrom,
        note,
        createdAt,
        updatedAt,
        version,
        isDeleted ? 'TRUE' : 'FALSE',
      ];

  factory PumpConfig.fromSheetRow(List<Object?> row) {
    String c(int i) => i < row.length && row[i] != null ? row[i].toString().trim() : '';
    return PumpConfig(
      configId: c(0),
      pumpName: c(1).isEmpty ? 'Máy bơm chính' : c(1),
      powerWatts: double.tryParse(c(2)) ?? 0,
      minutesPerDay: double.tryParse(c(3)) ?? 0,
      unitPriceKwh: double.tryParse(c(4)) ?? 0,
      effectiveFrom: c(5),
      note: c(6),
      createdAt: c(7),
      updatedAt: c(8),
      version: int.tryParse(c(9)) ?? 1,
      isDeleted: c(10).toUpperCase() == 'TRUE',
    );
  }
}
