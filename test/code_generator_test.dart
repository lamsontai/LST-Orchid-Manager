import 'package:flutter_test/flutter_test.dart';
import 'package:lst_orchid_manager/core/utils/code_generator.dart';

void main() {
  group('CodeGenerator V1.3', () {
    test('Tạo mã cây riêng biệt cho từng tiền tố 3 ký tự', () {
      final existing = ['HDP-000001', 'DRO-000001'];
      expect(CodeGenerator.generateNextOrchidCode(existing, prefix: 'HDP'), 'HDP-000002');
      expect(CodeGenerator.generateNextOrchidCode(existing, prefix: 'DRO'), 'DRO-000002');
      expect(CodeGenerator.generateNextOrchidCode(existing, prefix: 'CAT'), 'CAT-000001');
    });

    test('Chuẩn hóa tiền tố 3 ký tự viết hoa', () {
      expect(CodeGenerator.normalizePrefix('hdp'), 'HDP');
      expect(CodeGenerator.normalizePrefix('dr-o12'), 'DRO');
    });

    test('Tạo mã chậu tự động độc lập', () {
      expect(CodeGenerator.generateNextPotCode([]), 'CH-001');
      expect(CodeGenerator.generateNextPotCode(['CH-001', 'CH-009']), 'CH-010');
    });

    test('Tạo mã QR duy nhất theo cặp Mã cây / Mã chậu', () {
      expect(CodeGenerator.buildUniqueQrValue('HDP-000001', 'CH-002'), 'HDP-000001/CH-002');
    });
  });
}
