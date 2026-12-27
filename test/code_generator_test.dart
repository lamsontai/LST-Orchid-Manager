import 'package:flutter_test/flutter_test.dart';
import 'package:lst_orchid_manager/core/utils/code_generator.dart';

void main() {
  group('CodeGenerator', () {
    test('Tạo mã cây đầu tiên khi danh sách rỗng', () {
      expect(CodeGenerator.generateNextOrchidCode([]), 'ORC-000001');
    });

    test('Tăng mã cây tiếp theo đúng định dạng 6 chữ số', () {
      final next = CodeGenerator.generateNextOrchidCode([
        'ORC-000001',
        'ORC-000005',
        'ORC-000003',
      ]);
      expect(next, 'ORC-000006');
    });

    test('Tạo mã chậu tự động độc lập', () {
      expect(CodeGenerator.generateNextPotCode([]), 'CH-001');
      expect(CodeGenerator.generateNextPotCode(['CH-001', 'CH-009']), 'CH-010');
    });
  });
}
