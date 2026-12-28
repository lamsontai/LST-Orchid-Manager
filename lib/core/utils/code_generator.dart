import '../constants/app_constants.dart';

class CodeGenerator {
  /// Chuẩn hóa tiền tố 3 ký tự (chỉ chữ cái/số, viết hoa)
  static String normalizePrefix(String rawPrefix) {
    final cleaned = rawPrefix.trim().toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');
    if (cleaned.isEmpty) return AppConstants.defaultOrchidPrefix;
    return cleaned.length > 3 ? cleaned.substring(0, 3) : cleaned;
  }

  /// Tách tiền tố từ mã cây (VD: HDP-000001 -> HDP)
  static String extractPrefix(String maCay) {
    final normalized = maCay.trim().toUpperCase();
    final idx = normalized.indexOf('-');
    if (idx > 0) {
      return normalizePrefix(normalized.substring(0, idx));
    }
    return AppConstants.defaultOrchidPrefix;
  }

  /// Lấy số thứ tự (int, bỏ số 0 đầu) của mã cây theo đúng tiền tố
  static int extractOrchidSequence(String code, {String? prefix}) {
    final normalized = code.trim().toUpperCase();
    final idx = normalized.indexOf('-');
    if (idx > 0 && idx < normalized.length - 1) {
      final codePrefix = normalized.substring(0, idx);
      if (prefix != null && codePrefix != normalizePrefix(prefix)) {
        return 0;
      }
      final numPart = normalized.substring(idx + 1).replaceAll(RegExp(r'[^0-9]'), '');
      return int.tryParse(numPart) ?? 0;
    }
    if (prefix == null) {
      final digits = normalized.replaceAll(RegExp(r'[^0-9]'), '');
      return int.tryParse(digits) ?? 0;
    }
    return 0;
  }

  /// Định dạng chuẩn Mã cây khi lưu: 3 tiền tố - số thứ tự 6 chữ số (VD: HDP-000001)
  static String formatOrchidCode(String rawPrefix, String rawNumber) {
    final normPrefix = normalizePrefix(rawPrefix);
    final digitsOnly = rawNumber.trim().replaceAll(RegExp(r'[^0-9]'), '');
    final seq = int.tryParse(digitsOnly) ?? 1;
    final safeSeq = seq <= 0 ? 1 : seq;
    return '$normPrefix-${safeSeq.toString().padLeft(AppConstants.orchidCodeDigits, '0')}';
  }

  /// Sinh số thứ tự mã cây tiếp theo (trả về số nguyên, không có số 0 đầu)
  static int generateNextOrchidNumber(
    Iterable<String> existingCodes, {
    String prefix = AppConstants.defaultOrchidPrefix,
    int minSequence = 0,
  }) {
    final normPrefix = normalizePrefix(prefix);
    int maxSeq = minSequence;
    for (final code in existingCodes) {
      final seq = extractOrchidSequence(code, prefix: normPrefix);
      if (seq > maxSeq) maxSeq = seq;
    }
    return maxSeq + 1;
  }

  /// Sinh mã cây đầy đủ tiếp theo riêng cho từng tiền tố (VD: HDP-000001 -> HDP-000002)
  static String generateNextOrchidCode(
    Iterable<String> existingCodes, {
    String prefix = AppConstants.defaultOrchidPrefix,
    int minSequence = 0,
  }) {
    final nextNum = generateNextOrchidNumber(
      existingCodes,
      prefix: prefix,
      minSequence: minSequence,
    );
    return formatOrchidCode(prefix, nextNum.toString());
  }

  /// Trích xuất danh sách tiền tố đã từng dùng trong dữ liệu
  static List<String> extractAllPrefixes(Iterable<String> existingCodes) {
    final set = <String>{};
    for (final code in existingCodes) {
      final idx = code.trim().indexOf('-');
      if (idx > 0) {
        final p = normalizePrefix(code.substring(0, idx));
        if (p.isNotEmpty) set.add(p);
      }
    }
    final list = set.toList()..sort();
    return list;
  }

  /// Lấy số thứ tự (int, bỏ chữ CH- và số 0 đầu) từ mã chậu (VD: CH-000005 hoặc CH-005 -> 5)
  static int extractPotSequence(String potCode) {
    final normalized = potCode.trim().toUpperCase();
    final digits = normalized.replaceAll(RegExp(r'[^0-9]'), '');
    return int.tryParse(digits) ?? 0;
  }

  /// Định dạng chuẩn Mã chậu khi lưu: CH- + số thứ tự 6 chữ số (VD: CH-000001)
  static String formatPotCode(String rawNumber) {
    final digitsOnly = rawNumber.trim().replaceAll(RegExp(r'[^0-9]'), '');
    final seq = int.tryParse(digitsOnly) ?? 1;
    final safeSeq = seq <= 0 ? 1 : seq;
    return '${AppConstants.potCodePrefix}${safeSeq.toString().padLeft(AppConstants.potCodeDigits, '0')}';
  }

  /// Sinh số thứ tự mã chậu tiếp theo (trả về số nguyên, không có số 0 đầu)
  static int generateNextPotNumber(
    Iterable<String> existingPotCodes, {
    int minSequence = 0,
  }) {
    int maxSeq = minSequence;
    for (final code in existingPotCodes) {
      final seq = extractPotSequence(code);
      if (seq > maxSeq) maxSeq = seq;
    }
    return maxSeq + 1;
  }

  /// Sinh mã chậu đầy đủ tiếp theo định dạng CH-000001 (6 chữ số)
  static String generateNextPotCode(
    Iterable<String> existingPotCodes, {
    int minSequence = 0,
  }) {
    final nextNum = generateNextPotNumber(existingPotCodes, minSequence: minSequence);
    return formatPotCode(nextNum.toString());
  }

  /// Tạo chuỗi QR/Barcode duy nhất cho từng cặp (Mã cây, Mã chậu)
  static String buildUniqueQrValue(String maCay, String maChau) {
    final c = maCay.trim().toUpperCase();
    final p = maChau.trim().toUpperCase();
    return p.isEmpty ? c : '$c/$p';
  }

  /// Tên file an toàn không chứa ký tự đặc biệt
  static String safeFileName(String raw) {
    return raw.trim().replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
  }
}
