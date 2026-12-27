import 'package:googleapis/sheets/v4.dart' as sheets;
import '../../core/constants/app_constants.dart';
import '../models/orchid.dart';
import '../models/orchid_image.dart';
import '../models/care_log.dart';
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

  /// Đảm bảo 4 trang tính chuẩn và dòng tiêu đề luôn đầy đủ cột (tự động mở rộng cột mới khi nâng cấp)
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

  Future<Map<String, IndexedSheetRow<Orchid>>> fetchOrchids(String spreadsheetId) async {
    final api = await _getSheetsApi();
    final res = await api.spreadsheets.values.get(spreadsheetId, '${AppConstants.sheetOrchids}!A2:S');
    final map = <String, IndexedSheetRow<Orchid>>{};
    final rows = res.values ?? [];
    for (int i = 0; i < rows.length; i++) {
      final row = rows[i];
      if (row.isEmpty || row[0].toString().trim().isEmpty) continue;
      final orchid = Orchid.fromSheetRow(row);
      map[orchid.recordId] = IndexedSheetRow(rowNumber: i + 2, data: orchid);
    }
    return map;
  }

  Future<Map<String, IndexedSheetRow<OrchidImage>>> fetchImages(String spreadsheetId) async {
    final api = await _getSheetsApi();
    final res = await api.spreadsheets.values.get(spreadsheetId, '${AppConstants.sheetImages}!A2:J');
    final map = <String, IndexedSheetRow<OrchidImage>>{};
    final rows = res.values ?? [];
    for (int i = 0; i < rows.length; i++) {
      final row = rows[i];
      if (row.isEmpty || row[0].toString().trim().isEmpty) continue;
      final img = OrchidImage.fromSheetRow(row);
      map[img.imageId] = IndexedSheetRow(rowNumber: i + 2, data: img);
    }
    return map;
  }

  Future<Map<String, IndexedSheetRow<CareLog>>> fetchCareLogs(String spreadsheetId) async {
    final api = await _getSheetsApi();
    final res = await api.spreadsheets.values.get(spreadsheetId, '${AppConstants.sheetCareLogs}!A2:J');
    final map = <String, IndexedSheetRow<CareLog>>{};
    final rows = res.values ?? [];
    for (int i = 0; i < rows.length; i++) {
      final row = rows[i];
      if (row.isEmpty || row[0].toString().trim().isEmpty) continue;
      final log = CareLog.fromSheetRow(row);
      map[log.logId] = IndexedSheetRow(rowNumber: i + 2, data: log);
    }
    return map;
  }

  Future<void> upsertRow({
    required String spreadsheetId,
    required String sheetName,
    required List<Object> rowValues,
    int? existingRowNumber,
  }) async {
    final api = await _getSheetsApi();
    if (existingRowNumber != null) {
      await api.spreadsheets.values.update(
        sheets.ValueRange(values: [rowValues]),
        spreadsheetId,
        '$sheetName!A$existingRowNumber',
        valueInputOption: 'RAW',
      );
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
  final T data;

  const IndexedSheetRow({required this.rowNumber, required this.data});
}
