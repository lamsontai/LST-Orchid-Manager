import 'package:flutter_test/flutter_test.dart';
import 'package:lst_orchid_manager/core/utils/code_generator.dart';

void main() {
  group('CodeGenerator V1.4', () {
    test('Tạo số thứ tự và định dạng mã cây 6 chữ số riêng cho từng tiền tố', () {
      final existing = ['HDP-000001', 'DRO-000001'];
      expect(CodeGenerator.generateNextOrchidNumber(existing, prefix: 'HDP'), 2);
      expect(CodeGenerator.generateNextOrchidCode(existing, prefix: 'HDP'), 'HDP-000002');
      expect(CodeGenerator.generateNextOrchidCode(existing, prefix: 'DRO'), 'DRO-000002');
      expect(CodeGenerator.generateNextOrchidCode(existing, prefix: 'CAT'), 'CAT-000001');
      expect(CodeGenerator.formatOrchidCode('hdp', '15'), 'HDP-000015');
    });

    test('Chuẩn hóa tiền tố 3 ký tự viết hoa', () {
      expect(CodeGenerator.normalizePrefix('hdp'), 'HDP');
      expect(CodeGenerator.normalizePrefix('dr-o12'), 'DRO');
    });

    test('Tạo số thứ tự và định dạng mã chậu CH- 6 chữ số', () {
      expect(CodeGenerator.generateNextPotNumber([]), 1);
      expect(CodeGenerator.generateNextPotCode([]), 'CH-000001');
      expect(CodeGenerator.generateNextPotCode(['CH-001', 'CH-000009']), 'CH-000010');
      expect(CodeGenerator.formatPotCode('7'), 'CH-000007');
      expect(CodeGenerator.extractPotSequence('CH-000012'), 12);
    });

    test('Tạo mã QR duy nhất theo cặp Mã cây / Mã chậu', () {
      expect(
        CodeGenerator.buildUniqueQrValue('HDP-000001', 'CH-000002'),
        'HDP-000001/CH-000002',
      );
    });
  });
}
