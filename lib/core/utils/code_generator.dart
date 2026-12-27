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

  /// Lấy số thứ tự của mã cây theo đúng tiền tố
  static int extractOrchidSequence(String code, {String? prefix}) {
    final normalized = code.trim().toUpperCase();
    final idx = normalized.indexOf('-');
    if (idx <= 0 || idx >= normalized.length - 1) return 0;

    final codePrefix = normalized.substring(0, idx);
    if (prefix != null && codePrefix != normalizePrefix(prefix)) {
      return 0;
    }
    final numPart = normalized.substring(idx + 1);
    return int.tryParse(numPart) ?? 0;
  }

  /// Sinh mã cây tiếp theo riêng cho từng tiền tố (VD: HDP-000001 -> HDP-000002; DRO-000001 -> DRO-000002)
  static String generateNextOrchidCode(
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
    final nextSeq = maxSeq + 1;
    return '$normPrefix-${nextSeq.toString().padLeft(AppConstants.orchidCodeDigits, '0')}';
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

  /// Sinh mã chậu tiếp theo (VD: CH-001 -> CH-002)
  static String generateNextPotCode(
    Iterable<String> existingPotCodes, {
    int minSequence = 0,
  }) {
    int maxSeq = minSequence;
    for (final code in existingPotCodes) {
      final normalized = code.trim().toUpperCase();
      if (normalized.startsWith(AppConstants.potCodePrefix)) {
        final numPart = normalized.substring(AppConstants.potCodePrefix.length);
        final seq = int.tryParse(numPart) ?? 0;
        if (seq > maxSeq) maxSeq = seq;
      }
    }
    final nextSeq = maxSeq + 1;
    return '${AppConstants.potCodePrefix}${nextSeq.toString().padLeft(AppConstants.potCodeDigits, '0')}';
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
