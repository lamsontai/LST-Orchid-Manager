class AppConstants {
  static const String appName = 'LST ORCHID MANAGER';
  static const String appVersion = 'V1.1.0';

  // Google Drive Structure
  static const String driveRootFolder = 'LST_ORCHID_MANAGER';
  static const String driveDatabaseFolder = 'Database';
  static const String driveImagesFolder = 'Images';
  static const String driveQrFolder = 'QR_Codes';
  static const String driveBarcodeFolder = 'Barcode';
  static const String driveBackupFolder = 'Backup';
  static const String spreadsheetName = 'LST_Orchid_Database';

  // Sheet Names
  static const String sheetOrchids = 'Orchids';
  static const String sheetImages = 'Orchid_Images';
  static const String sheetCareLogs = 'Care_Logs';
  static const String sheetMetadata = 'App_Metadata';

  // Code prefixes
  static const String orchidCodePrefix = 'ORC-';
  static const int orchidCodeDigits = 6;
  static const String potCodePrefix = 'CH-';
  static const int potCodeDigits = 3;

  // Orchid Statuses
  static const List<String> orchidStatuses = [
    'Đang phát triển',
    'Đang có hoa',
    'Nghỉ hoa',
    'Đang chăm đặc biệt',
    'Đã chia sẻ / Chết',
  ];

  // Image Categories
  static const List<String> imageCategories = [
    'Ảnh hoa',
    'Ảnh tổng thể cây',
    'Ảnh chi tiết hoa',
    'Ảnh thân và lá',
    'Ảnh bổ sung',
  ];

  // Care Log Event Types
  static const List<String> careEventTypes = [
    'Tưới nước',
    'Bón phân',
    'Thay chậu',
    'Xử lý sâu bệnh',
    'Ra hoa',
    'Đổi vị trí',
    'Ghi chú phát triển',
  ];
}
