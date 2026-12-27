import '../constants/app_constants.dart';

class CodeGenerator {
  static String generateNextOrchidCode(Iterable<String> existingCodes, {int minSequence = 0}) {
    int maxSeq = minSequence;
    for (final code in existingCodes) {
      final seq = extractOrchidSequence(code);
      if (seq > maxSeq) maxSeq = seq;
    }
    final nextSeq = maxSeq + 1;
    return '${AppConstants.orchidCodePrefix}${nextSeq.toString().padLeft(AppConstants.orchidCodeDigits, '0')}';
  }

  static int extractOrchidSequence(String code) {
    final normalized = code.trim().toUpperCase();
    if (!normalized.startsWith(AppConstants.orchidCodePrefix)) return 0;
    final numPart = normalized.substring(AppConstants.orchidCodePrefix.length);
    return int.tryParse(numPart) ?? 0;
  }

  static String generateNextPotCode(Iterable<String> existingPotCodes, {int minSequence = 0}) {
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
}
