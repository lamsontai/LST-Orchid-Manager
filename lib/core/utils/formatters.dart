import 'package:intl/intl.dart';

class AppFormatters {
  static final NumberFormat _currencyFormat = NumberFormat('#,##0', 'vi_VN');
  static final DateFormat _dateDisplay = DateFormat('dd/MM/yyyy');
  static final DateFormat _dateIso = DateFormat('yyyy-MM-dd');
  static final DateFormat _dateTimeDisplay = DateFormat('dd/MM/yyyy HH:mm');

  static String formatCurrency(double? amount) {
    if (amount == null || amount <= 0) return 'Chưa cập nhật';
    return '${_currencyFormat.format(amount)} đ';
  }

  static String formatDateDisplay(String? isoDate) {
    if (isoDate == null || isoDate.trim().isEmpty) return 'Chưa cập nhật';
    try {
      final dt = DateTime.parse(isoDate);
      return _dateDisplay.format(dt);
    } catch (_) {
      return isoDate;
    }
  }

  static String formatDateIso(DateTime dt) => _dateIso.format(dt);

  static String formatDateTimeDisplay(String? isoDateTime) {
    if (isoDateTime == null || isoDateTime.trim().isEmpty) return 'Chưa đồng bộ';
    try {
      final dt = DateTime.parse(isoDateTime).toLocal();
      return _dateTimeDisplay.format(dt);
    } catch (_) {
      return isoDateTime;
    }
  }

  static String nowUtcIso() => DateTime.now().toUtc().toIso8601String();

  /// Chuyển tiếng Việt có dấu sang không dấu (dùng cho tên file hoặc fallback in PDF offline)
  static String removeDiacritics(String str) {
    const withDia =
        'àáạảãâầấậẩẫăằắặẳẵèéẹẻẽêềếệểễìíịỉĩòóọỏõôồốộổỗơờớợởỡùúụủũưừứựửữỳýỵỷỹđ'
        'ÀÁẠẢÃÂẦẤẬẨẪĂẰẮẶẲẴÈÉẸẺẼÊỀẾỆỂỄÌÍỊỈĨÒÓỌỎÕÔỒỐỘỔỖƠỜỚỢỞỠÙÚỤỦŨƯỪỨỰỬỮỲÝỴỶỸĐ';
    const withoutDia =
        'aaaaaaaaaaaaaaaaaeeeeeeeeeeeiiiiiooooooooooooooooouuuuuuuuuuuyyyyyd'
        'AAAAAAAAAAAAAAAAAEEEEEEEEEEEIIIIIOOOOOOOOOOOOOOOOOUUUUUUUUUUUYYYYYD';
    String result = str;
    for (int i = 0; i < withDia.length; i++) {
      result = result.replaceAll(withDia[i], withoutDia[i]);
    }
    return result;
  }
}
