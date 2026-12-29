import 'package:googleapis/sheets/v4.dart' as sheets;
import '../../core/constants/app_constants.dart';
import '../models/orchid.dart';
import '../models/orchid_image.dart';
import '../models/care_log.dart';
import '../models/cost_transaction.dart';
import '../models/propagation_batch.dart';
import '../models/pump_config.dart';
import '../models/electricity_daily_log.dart';
import '../models/supply_item.dart';
import '../models/supply_batch.dart';
import '../models/supply_usage.dart';
import 'google_auth_service.dart';

class GoogleSheetsService {
  final GoogleAuthService _authService;

  GoogleSheetsService(this._authService);

  Future<sheets.SheetsApi> _getSheetsApi() async {
    final client = await _authService.getAuthenticatedClient();
    if (client == null) {
      throw Exception('Chưa đăng nhập Google hoặc phiên đăng nhập đã hết hạn.');
    }
    return sheets.SheetsApi(client);
  }

  Future<void> ensureSchema(String spreadsheetId) async {
    final api = await _getSheetsApi();
    final spreadsheet = await api.spreadsheets.get(spreadsheetId);
    final existingTitles = (spreadsheet.sheets ?? [])
        .map((s) => s.properties?.title ?? '')
        .toSet();

    final requiredSheets = [
      AppConstants.sheetOrchids,
      AppConstants.sheetImages,
      AppConstants.sheetCareLogs,
      AppConstants.sheetMetadata,
      AppConstants.sheetCostTransactions,
      AppConstants.sheetPropagationBatches,
      AppConstants.sheetPumpConfigs,
      AppConstants.sheetElectricityLogs,
      AppConstants.sheetSupplyItems,
      AppConstants.sheetSupplyBatches,
      AppConstants.sheetSupplyUsages,
    ];

    final requests = <sheets.Request>[];
    for (final title in requiredSheets) {
      if (!existingTitles.contains(title)) {
        requests.add(
          sheets.Request(
            addSheet: sheets.AddSheetRequest(
              properties: sheets.SheetProperties(title: title),
            ),
          ),
        );
      }
    }

    if (requests.isNotEmpty) {
      await api.spreadsheets.batchUpdate(
        sheets.BatchUpdateSpreadsheetRequest(requests: requests),
        spreadsheetId,
      );
    }

    await _ensureHeader(api, spreadsheetId, AppConstants.sheetOrchids, Orchid.sheetHeaders);
    await _ensureHeader(api, spreadsheetId, AppConstants.sheetImages, OrchidImage.sheetHeaders);
    await _ensureHeader(api, spreadsheetId, AppConstants.sheetCareLogs, CareLog.sheetHeaders);
    await _ensureHeader(api, spreadsheetId, AppConstants.sheetMetadata, ['meta_key', 'meta_value']);
    await _ensureHeader(api, spreadsheetId, AppConstants.sheetCostTransactions, CostTransaction.sheetHeaders);
    await _ensureHeader(api, spreadsheetId, AppConstants.sheetPropagationBatches, PropagationBatch.sheetHeaders);
    await _ensureHeader(api, spreadsheetId, AppConstants.sheetPumpConfigs, PumpConfig.sheetHeaders);
    await _ensureHeader(api, spreadsheetId, AppConstants.sheetElectricityLogs, ElectricityDailyLog.sheetHeaders);
    await _ensureHeader(api, spreadsheetId, AppConstants.sheetSupplyItems, SupplyItem.sheetHeaders);
    await _ensureHeader(api, spreadsheetId, AppConstants.sheetSupplyBatches, SupplyBatch.sheetHeaders);
    await _ensureHeader(api, spreadsheetId, AppConstants.sheetSupplyUsages, SupplyUsage.sheetHeaders);
  }

  Future<void> _ensureHeader(
    sheets.SheetsApi api,
    String spreadsheetId,
    String sheetName,
    List<String> headers,
  ) async {
    final range = '$sheetName!A1:Z1';
    final res = await api.spreadsheets.values.get(spreadsheetId, range);
    final existingRow = (res.values != null && res.values!.isNotEmpty) ? res.values!.first : [];
    if (existingRow.length < headers.length) {
      await api.spreadsheets.values.update(
        sheets.ValueRange(values: [headers]),
        spreadsheetId,
        '$sheetName!A1',
        valueInputOption: 'RAW',
      );
    }
  }

  Future<Map<String, IndexedSheetRow<T>>> _fetchGeneric<T>({
    required String spreadsheetId,
    required String sheetName,
    required String endCol,
    required T Function(List<Object?> row) fromRow,
    required String Function(T item) getId,
  }) async {
    final api = await _getSheetsApi();
    final res = await api.spreadsheets.values.get(spreadsheetId, '$sheetName!A2:$endCol');
    final map = <String, IndexedSheetRow<T>>{};
    final rows = res.values ?? [];
    for (int i = 0; i < rows.length; i++) {
      final row = rows[i];
      if (row.isEmpty || row[0].toString().trim().isEmpty) continue;
      final item = fromRow(row);
      final id = getId(item);
      final rowNum = i + 2;
      final existing = map[id];
      if (existing == null) {
        map[id] = IndexedSheetRow(rowNumber: rowNum, allRowNumbers: [rowNum], data: item);
      } else {
        map[id] = IndexedSheetRow(
          rowNumber: rowNum,
          allRowNumbers: [...existing.allRowNumbers, rowNum],
          data: item,
        );
      }
    }
    return map;
  }

  Future<Map<String, IndexedSheetRow<Orchid>>> fetchOrchids(String id) => _fetchGeneric(
        spreadsheetId: id,
        sheetName: AppConstants.sheetOrchids,
        endCol: 'X',
        fromRow: Orchid.fromSheetRow,
        getId: (o) => o.recordId,
      );

  Future<Map<String, IndexedSheetRow<OrchidImage>>> fetchImages(String id) => _fetchGeneric(
        spreadsheetId: id,
        sheetName: AppConstants.sheetImages,
        endCol: 'J',
        fromRow: OrchidImage.fromSheetRow,
        getId: (i) => i.imageId,
      );

  Future<Map<String, IndexedSheetRow<CareLog>>> fetchCareLogs(String id) => _fetchGeneric(
        spreadsheetId: id,
        sheetName: AppConstants.sheetCareLogs,
        endCol: 'J',
        fromRow: CareLog.fromSheetRow,
        getId: (l) => l.logId,
      );

  Future<Map<String, IndexedSheetRow<CostTransaction>>> fetchCostTransactions(String id) => _fetchGeneric(
        spreadsheetId: id,
        sheetName: AppConstants.sheetCostTransactions,
        endCol: 'N',
        fromRow: CostTransaction.fromSheetRow,
        getId: (t) => t.txId,
      );

  Future<Map<String, IndexedSheetRow<PropagationBatch>>> fetchPropagationBatches(String id) => _fetchGeneric(
        spreadsheetId: id,
        sheetName: AppConstants.sheetPropagationBatches,
        endCol: 'K',
        fromRow: PropagationBatch.fromSheetRow,
        getId: (b) => b.batchId,
      );

  Future<Map<String, IndexedSheetRow<PumpConfig>>> fetchPumpConfigs(String id) => _fetchGeneric(
        spreadsheetId: id,
        sheetName: AppConstants.sheetPumpConfigs,
        endCol: 'K',
        fromRow: PumpConfig.fromSheetRow,
        getId: (c) => c.configId,
      );

  Future<Map<String, IndexedSheetRow<ElectricityDailyLog>>> fetchElectricityLogs(String id) => _fetchGeneric(
        spreadsheetId: id,
        sheetName: AppConstants.sheetElectricityLogs,
        endCol: 'L',
        fromRow: ElectricityDailyLog.fromSheetRow,
        getId: (l) => l.logId,
      );

  Future<Map<String, IndexedSheetRow<SupplyItem>>> fetchSupplyItems(String id) => _fetchGeneric(
        spreadsheetId: id,
        sheetName: AppConstants.sheetSupplyItems,
        endCol: 'L',
        fromRow: SupplyItem.fromSheetRow,
        getId: (s) => s.itemId,
      );

  Future<Map<String, IndexedSheetRow<SupplyBatch>>> fetchSupplyBatches(String id) => _fetchGeneric(
        spreadsheetId: id,
        sheetName: AppConstants.sheetSupplyBatches,
        endCol: 'O',
        fromRow: SupplyBatch.fromSheetRow,
        getId: (b) => b.batchId,
      );

  Future<Map<String, IndexedSheetRow<SupplyUsage>>> fetchSupplyUsages(String id) => _fetchGeneric(
        spreadsheetId: id,
        sheetName: AppConstants.sheetSupplyUsages,
        endCol: 'P',
        fromRow: SupplyUsage.fromSheetRow,
        getId: (u) => u.usageId,
      );

  Future<void> upsertRow({
    required String spreadsheetId,
    required String sheetName,
    required List<Object> rowValues,
    int? existingRowNumber,
    List<int>? allRowNumbers,
  }) async {
    final api = await _getSheetsApi();
    final targetRows = (allRowNumbers != null && allRowNumbers.isNotEmpty)
        ? allRowNumbers
        : (existingRowNumber != null ? [existingRowNumber] : <int>[]);

    if (targetRows.isNotEmpty) {
      for (final rowNum in targetRows) {
        await api.spreadsheets.values.update(
          sheets.ValueRange(values: [rowValues]),
          spreadsheetId,
          '$sheetName!A$rowNum',
          valueInputOption: 'RAW',
        );
      }
    } else {
      await api.spreadsheets.values.append(
        sheets.ValueRange(values: [rowValues]),
        spreadsheetId,
        '$sheetName!A:A',
        valueInputOption: 'RAW',
        insertDataOption: 'INSERT_ROWS',
      );
    }
  }
}

class IndexedSheetRow<T> {
  final int rowNumber;
  final List<int> allRowNumbers;
  final T data;

  const IndexedSheetRow({
    required this.rowNumber,
    this.allRowNumbers = const [],
    required this.data,
  });
}
