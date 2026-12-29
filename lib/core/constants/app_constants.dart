class AppConstants {
  static const String appName = 'LST ORCHID MANAGER';
  static const String appVersion = 'V2.1.2';
  static const String galleryAlbumName = 'LST_Orchid_Manager';

  // Google Drive Structure: 1 thư mục gốc của App chứa đúng 2 thư mục con (Database & Images)
  static const String driveRootFolder = 'LST_ORCHID_MANAGER';
  static const String driveDatabaseFolder = 'Database';
  static const String driveImagesFolder = 'Images';
  static const String spreadsheetName = 'LST_Orchid_Database';

  // Sheet Names (4 cũ + 7 mới V2.0)
  static const String sheetOrchids = 'Orchids';
  static const String sheetImages = 'Orchid_Images';
  static const String sheetCareLogs = 'Care_Logs';
  static const String sheetMetadata = 'App_Metadata';
  static const String sheetCostTransactions = 'Cost_Transactions';
  static const String sheetPropagationBatches = 'Propagation_Batches';
  static const String sheetPumpConfigs = 'Pump_Configs';
  static const String sheetElectricityLogs = 'Electricity_Daily_Logs';
  static const String sheetSupplyItems = 'Supply_Items';
  static const String sheetSupplyBatches = 'Supply_Batches';
  static const String sheetSupplyUsages = 'Supply_Usages';

  // Code defaults (Mã cây: 3 ký tự + '-' + 6 chữ số; Mã chậu: CH- + 6 chữ số)
  static const String defaultOrchidPrefix = 'HDP';
  static const int orchidCodeDigits = 6;
  static const String potCodePrefix = 'CH-';
  static const int potCodeDigits = 6;

  // Gợi ý tiền tố mặc định (3 ký tự)
  static const Map<String, String> defaultPrefixHints = {
    'HDP': 'Lan Hồ Điệp',
    'DRO': 'Lan Dendro',
    'CAT': 'Lan Cattleya',
    'VND': 'Lan Vanda',
    'PHT': 'Lan Phi Điệp / Giả Hạc',
    'ORC': 'Lan Khác',
  };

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

  // Supply Categories & Units (không tự động quy đổi giữa gram và ml)
  static const String categoryFertilizer = 'FERTILIZER';
  static const String categoryPesticide = 'PESTICIDE';

  static const List<String> fertilizerUnits = ['gram', 'kg', 'ml', 'lít', 'gói', 'viên'];
  static const List<String> pesticideUnits = ['gram', 'ml', 'lít'];

  // Cost Transaction Types
  static const String txInitialPurchase = 'INITIAL_PURCHASE';
  static const String txInitialPot = 'INITIAL_POT';
  static const String txInitialHook = 'INITIAL_HOOK';
  static const String txParentAllocIn = 'PARENT_ALLOCATION_IN';
  static const String txParentAllocOut = 'PARENT_ALLOCATION_OUT';
  static const String txElectricity = 'ELECTRICITY';
  static const String txReplacePot = 'REPLACE_POT';
  static const String txReplaceHook = 'REPLACE_HOOK';
  static const String txFertilizer = 'FERTILIZER';
  static const String txPesticide = 'PESTICIDE';
  static const String txReversal = 'REVERSAL';

  static String txTypeLabel(String type) {
    switch (type) {
      case txInitialPurchase:
        return 'Tiền mua cây';
      case txInitialPot:
        return 'Tiền chậu ban đầu';
      case txInitialHook:
        return 'Tiền móc ban đầu';
      case txParentAllocIn:
        return 'Phân bổ vốn từ cây mẹ';
      case txParentAllocOut:
        return 'Chuyển vốn sang cây con';
      case txElectricity:
        return 'Chi phí điện máy bơm';
      case txReplacePot:
        return 'Thay chậu mới';
      case txReplaceHook:
        return 'Thay móc treo mới';
      case txFertilizer:
        return 'Phân bón (FIFO)';
      case txPesticide:
        return 'Thuốc BVTV (FIFO)';
      case txReversal:
        return 'Giao dịch đảo (Hủy)';
      default:
        return type;
    }
  }
}
