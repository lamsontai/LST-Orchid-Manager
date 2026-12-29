import 'package:flutter_test/flutter_test.dart';
import 'package:lst_orchid_manager/core/constants/app_constants.dart';
import 'package:lst_orchid_manager/data/models/cost_transaction.dart';
import 'package:lst_orchid_manager/data/models/supply_batch.dart';
import 'package:lst_orchid_manager/services/cost_engine.dart';

void main() {
  group('CostEngine V2.1 - Giá vốn cây con tách từ cây mẹ = 0đ', () {
    test('Tách cây con không phân bổ/khấu trừ vốn cây mẹ, cây con có giá vốn gốc = 0đ', () {
      final alloc = CostEngine.calculatePropagationAllocation(
        parentRemainingBefore: 1000000,
        childCount: 2,
      );
      expect(alloc.allocatedPerChild, 0);
      expect(alloc.parentRemainingAfter, 1000000);
      expect(alloc.totalTransferredOut, 0);
    });
    test('Bỏ qua giao dịch PARENT_ALLOCATION_OUT cũ (V2.0) để giữ nguyên 100% giá mua ban đầu của cây mẹ', () {
      const initTx = CostTransaction(
        txId: 'INIT_O1',
        txDate: '2026-12-27',
        orchidId: 'O1',
        maCay: 'ORC-000001',
        txType: AppConstants.txInitialPurchase,
        amount: 5000,
        createdAt: '2026-12-27T00:00:00Z',
        updatedAt: '2026-12-27T00:00:00Z',
      );
      const legacyOut = CostTransaction(
        txId: 'LEGACY_OUT',
        txDate: '2026-12-27',
        orchidId: 'O1',
        maCay: 'ORC-000001',
        txType: AppConstants.txParentAllocOut,
        amount: -2500,
        createdAt: '2026-12-27T01:00:00Z',
        updatedAt: '2026-12-27T01:00:00Z',
      );
      final summary = CostEngine.summarizeTransactions([initTx, legacyOut]);
      expect(summary.purchaseOrParentCost, 5000);
      expect(summary.totalCost, 5000);
      expect(CostEngine.calculateRemainingBaseCost([initTx, legacyOut]), 5000);
    });
  });

  group('CostEngine V2.1 - Điện máy bơm', () {
    test('Tính điện năng kWh và chi phí phân bổ đều cho 100 cây tại cuối ngày', () {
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

  group('CostEngine V2.1 - Xuất kho FIFO & Phân bổ cả vườn', () {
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

    test('Trừ lô cũ nhất trước, tính tổng giá trị xuất kho và chia đều cho tổng số cây trong vườn', () {
      final batches = [
        makeBatch('B2', '2026-02-01', 100, 500),
        makeBatch('B1', '2026-01-01', 40, 300),
      ];
      final slices = CostEngine.allocateFifo(itemBatches: batches, quantityNeeded: 60);
      expect(slices.length, 2);
      final totalOutValue = slices.fold<double>(0, (s, sl) => s + sl.totalCost);
      expect(totalOutValue, 22000); // 40*300 + 20*500
      const activePlants = 50;
      expect(totalOutValue / activePlants, closeTo(440.0, 1e-6));
    });

    test('Chặn xuất kho nếu vượt tổng số lượng tồn', () {
      final batches = [makeBatch('B1', '2026-01-01', 10, 300)];
      expect(
        () => CostEngine.allocateFifo(itemBatches: batches, quantityNeeded: 15),
        throwsException,
      );
    });
  });

  group('CostEngine V2.1 - Sổ cái & Giao dịch đảo', () {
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
