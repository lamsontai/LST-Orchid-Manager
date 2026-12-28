import 'package:flutter_test/flutter_test.dart';
import 'package:lst_orchid_manager/core/constants/app_constants.dart';
import 'package:lst_orchid_manager/data/models/cost_transaction.dart';
import 'package:lst_orchid_manager/data/models/supply_batch.dart';
import 'package:lst_orchid_manager/services/cost_engine.dart';

void main() {
  group('CostEngine V2.0 - Phân bổ nhân giống cây mẹ/cây con', () {
    test('Cây mẹ 1.000.000đ tách 2 cây con -> chia 3 và bảo toàn tuyệt đối tổng giá vốn', () {
      final alloc = CostEngine.calculatePropagationAllocation(
        parentRemainingBefore: 1000000,
        childCount: 2,
      );
      expect(alloc.allocatedPerChild, 333333);
      expect(alloc.parentRemainingAfter, 333334);
      expect(alloc.parentRemainingAfter + alloc.allocatedPerChild * 2, 1000000);
    });

    test('Tách tiếp lần 2 trên phần giá vốn còn lại của cây mẹ', () {
      final first = CostEngine.calculatePropagationAllocation(
        parentRemainingBefore: 1000000,
        childCount: 2,
      );
      final second = CostEngine.calculatePropagationAllocation(
        parentRemainingBefore: first.parentRemainingAfter,
        childCount: 1,
      );
      expect(second.parentRemainingAfter + second.allocatedPerChild, first.parentRemainingAfter);
      // Tổng giá vốn của mẹ + 2 con đợt 1 + 1 con đợt 2 = 1.000.000đ
      final totalOrigin = second.parentRemainingAfter +
          first.allocatedPerChild * 2 +
          second.allocatedPerChild;
      expect(totalOrigin, 1000000);
    });
  });

  group('CostEngine V2.0 - Điện máy bơm', () {
    test('Tính điện năng kWh và chi phí phân bổ đều cho 100 cây', () {
      final kwh = CostEngine.calculateDailyKwh(powerWatts: 1500, minutesPerDay: 30);
      expect(kwh, closeTo(0.75, 1e-6));

      final dailyCost = CostEngine.calculateDailyElectricityCost(
        powerWatts: 1500,
        minutesPerDay: 30,
        unitPriceKwh: 3000,
      );
      expect(dailyCost, closeTo(2250.0, 1e-6));

      final perPlant = CostEngine.calculateElectricityPerPlant(
        dailyTotalCost: dailyCost,
        activePlantCount: 100,
      );
      expect(perPlant, closeTo(22.5, 1e-6));
    });
  });

  group('CostEngine V2.0 - Xuất kho FIFO', () {
    SupplyBatch makeBatch(String id, String date, double qtyRem, double unitCost) {
      return SupplyBatch(
        batchId: id,
        itemId: 'ITEM1',
        importDate: date,
        quantityIn: qtyRem,
        quantityRemaining: qtyRem,
        totalPurchasePrice: qtyRem * unitCost,
        unitCost: unitCost,
        createdAt: '${date}T00:00:00Z',
        updatedAt: '${date}T00:00:00Z',
      );
    }

    test('Trừ lô cũ nhất trước và tách đúng đơn giá khi vượt sang lô thứ 2', () {
      final batches = [
        makeBatch('B2', '2026-02-01', 100, 500),
        makeBatch('B1', '2026-01-01', 40, 300),
      ];
      final slices = CostEngine.allocateFifo(itemBatches: batches, quantityNeeded: 60);
      expect(slices.length, 2);
      expect(slices[0].batchId, 'B1');
      expect(slices[0].quantity, 40);
      expect(slices[0].totalCost, 12000);
      expect(slices[1].batchId, 'B2');
      expect(slices[1].quantity, 20);
      expect(slices[1].totalCost, 10000);
    });

    test('Chặn xuất kho nếu vượt tổng số lượng tồn', () {
      final batches = [makeBatch('B1', '2026-01-01', 10, 300)];
      expect(
        () => CostEngine.allocateFifo(itemBatches: batches, quantityNeeded: 15),
        throwsException,
      );
    });
  });

  group('CostEngine V2.0 - Sổ cái & Giao dịch đảo', () {
    test('Tổng giá vốn triệt tiêu hoàn toàn khi có giao dịch đảo', () {
      const t1 = CostTransaction(
        txId: 'TX1',
        txDate: '2026-05-01',
        orchidId: 'O1',
        maCay: 'HDP-000001',
        txType: AppConstants.txReplacePot,
        amount: 50000,
        isReversed: true,
        reversedByTxId: 'TX2',
        createdAt: '2026-05-01T00:00:00Z',
        updatedAt: '2026-05-01T00:00:00Z',
      );
      const t2 = CostTransaction(
        txId: 'TX2',
        txDate: '2026-05-02',
        orchidId: 'O1',
        maCay: 'HDP-000001',
        txType: AppConstants.txReversal,
        amount: -50000,
        refId: 'TX1',
        createdAt: '2026-05-02T00:00:00Z',
        updatedAt: '2026-05-02T00:00:00Z',
      );
      final summary = CostEngine.summarizeTransactions([t1, t2]);
      expect(summary.replacePotCost, 0);
      expect(summary.totalCost, 0);
    });
  });
}
