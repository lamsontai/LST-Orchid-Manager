import '../core/constants/app_constants.dart';
import '../data/models/cost_transaction.dart';
import '../data/models/supply_batch.dart';

class PropagationAllocation {
  final double parentRemainingBefore;
  final double allocatedPerChild;
  final double parentRemainingAfter;
  final double totalTransferredOut;

  const PropagationAllocation({
    required this.parentRemainingBefore,
    required this.allocatedPerChild,
    required this.parentRemainingAfter,
    required this.totalTransferredOut,
  });
}

class FifoSlice {
  final String batchId;
  final double quantity;
  final double unitCost;
  final double totalCost;

  const FifoSlice({
    required this.batchId,
    required this.quantity,
    required this.unitCost,
    required this.totalCost,
  });
}

class OrchidCostSummary {
  final double purchaseOrParentCost;
  final double initialPotCost;
  final double initialHookCost;
  final double electricityCost;
  final double replacePotCost;
  final double replaceHookCost;
  final double fertilizerCost;
  final double pesticideCost;
  final Map<String, double> monthlyCosts; // yyyy-MM -> amount
  final Map<String, double> monthlyElectricity; // yyyy-MM -> amount

  const OrchidCostSummary({
    required this.purchaseOrParentCost,
    required this.initialPotCost,
    required this.initialHookCost,
    required this.electricityCost,
    required this.replacePotCost,
    required this.replaceHookCost,
    required this.fertilizerCost,
    required this.pesticideCost,
    required this.monthlyCosts,
    required this.monthlyElectricity,
  });

  double get initialTotal => purchaseOrParentCost + initialPotCost + initialHookCost;
  double get incurredTotal => replacePotCost + replaceHookCost + fertilizerCost + pesticideCost;
  double get totalCost => initialTotal + electricityCost + incurredTotal;
}

class CostEngine {
  /// Quy tắc V2.1: Cây con tách từ cây mẹ có giá vốn ban đầu = 0 đồng (không phân bổ/khấu trừ từ cây mẹ).
  /// Cây mẹ giữ nguyên 100% giá vốn hiện có.
  static PropagationAllocation calculatePropagationAllocation({
    required double parentRemainingBefore,
    required int childCount,
  }) {
    final safeBefore = parentRemainingBefore < 0 ? 0.0 : parentRemainingBefore;
    return PropagationAllocation(
      parentRemainingBefore: safeBefore,
      allocatedPerChild: 0,
      parentRemainingAfter: safeBefore,
      totalTransferredOut: 0,
    );
  }

  /// Tính giá vốn mua gốc của 1 cây từ sổ cái giao dịch (V2.1+: không trừ phân bổ sang cây con).
  static double calculateRemainingBaseCost(Iterable<CostTransaction> orchidTransactions) {
    final typeByTxId = <String, String>{};
    for (final tx in orchidTransactions) {
      if (!tx.isDeleted) typeByTxId[tx.txId] = tx.txType;
    }

    double sum = 0;
    for (final tx in orchidTransactions) {
      if (tx.isDeleted) continue;
      final effectiveType = (tx.txType == AppConstants.txReversal && tx.refId != null)
          ? (typeByTxId[tx.refId!] ?? tx.txType)
          : tx.txType;
      if (effectiveType == AppConstants.txInitialPurchase) {
        sum += tx.amount;
      }
    }
    return sum < 0 ? 0 : sum;
  }

  /// Điện năng tiêu thụ (kWh) = Công suất (W) * Số phút / 60 / 1000
  static double calculateDailyKwh({
    required double powerWatts,
    required double minutesPerDay,
  }) {
    if (powerWatts <= 0 || minutesPerDay <= 0) return 0;
    return (powerWatts * minutesPerDay) / 60.0 / 1000.0;
  }

  /// Chi phí điện 1 ngày (VNĐ) = kWh * Đơn giá điện
  static double calculateDailyElectricityCost({
    required double powerWatts,
    required double minutesPerDay,
    required double unitPriceKwh,
  }) {
    if (unitPriceKwh <= 0) return 0;
    return calculateDailyKwh(powerWatts: powerWatts, minutesPerDay: minutesPerDay) * unitPriceKwh;
  }

  /// Chi phí điện phân bổ đều cho mỗi cây
  static double calculateElectricityPerPlant({
    required double dailyTotalCost,
    required int activePlantCount,
  }) {
    if (dailyTotalCost <= 0 || activePlantCount <= 0) return 0;
    return dailyTotalCost / activePlantCount;
  }

  /// Phân bổ xuất kho theo FIFO (ưu tiên lô nhập cũ nhất còn tồn kho, chưa hủy).
  /// Ném Exception nếu tổng tồn kho không đủ.
  static List<FifoSlice> allocateFifo({
    required List<SupplyBatch> itemBatches,
    required double quantityNeeded,
  }) {
    if (quantityNeeded <= 0) {
      throw Exception('Khối lượng sử dụng phải lớn hơn 0.');
    }

    final available = itemBatches
        .where((b) => !b.isDeleted && !b.isVoided && b.quantityRemaining > 1e-9)
        .toList()
      ..sort((a, b) {
        final cmp = a.importDate.compareTo(b.importDate);
        if (cmp != 0) return cmp;
        return a.createdAt.compareTo(b.createdAt);
      });

    final totalStock = available.fold<double>(0, (acc, b) => acc + b.quantityRemaining);
    if (totalStock + 1e-9 < quantityNeeded) {
      throw Exception(
        'Không đủ tồn kho! Hiện còn ${totalStock.toStringAsFixed(2)}, cần xuất ${quantityNeeded.toStringAsFixed(2)}.',
      );
    }

    double remainingNeed = quantityNeeded;
    final slices = <FifoSlice>[];

    for (final batch in available) {
      if (remainingNeed <= 1e-9) break;
      final take = remainingNeed <= batch.quantityRemaining
          ? remainingNeed
          : batch.quantityRemaining;
      slices.add(
        FifoSlice(
          batchId: batch.batchId,
          quantity: take,
          unitCost: batch.unitCost,
          totalCost: take * batch.unitCost,
        ),
      );
      remainingNeed -= take;
    }

    return slices;
  }

  /// Tổng hợp cơ cấu chi phí & giá vốn của 1 cây (hoặc cả vườn) từ danh sách giao dịch
  static OrchidCostSummary summarizeTransactions(
    Iterable<CostTransaction> transactions, {
    String? fromDate,
    String? toDate,
  }) {
    double purchaseOrParent = 0;
    double initialPot = 0;
    double initialHook = 0;
    double electricity = 0;
    double replacePot = 0;
    double replaceHook = 0;
    double fertilizer = 0;
    double pesticide = 0;
    final monthly = <String, double>{};
    final monthlyElec = <String, double>{};

    // Map tra cứu loại giao dịch gốc cho các giao dịch đảo (REVERSAL)
    final typeByTxId = <String, String>{};
    for (final tx in transactions) {
      if (!tx.isDeleted) {
        typeByTxId[tx.txId] = tx.txType;
      }
    }

    for (final tx in transactions) {
      if (tx.isDeleted) continue;
      if (fromDate != null && fromDate.isNotEmpty && tx.txDate.compareTo(fromDate) < 0) continue;
      if (toDate != null && toDate.isNotEmpty && tx.txDate.compareTo(toDate) > 0) continue;

      final effectiveType = (tx.txType == AppConstants.txReversal && tx.refId != null)
          ? (typeByTxId[tx.refId!] ?? tx.txType)
          : tx.txType;

      // Bỏ qua các giao dịch phân bổ vốn mẹ-con cũ (V2.0) theo quy tắc V2.1+: cây con tách từ mẹ = 0đ, không trừ vốn mẹ
      if (effectiveType == AppConstants.txParentAllocIn ||
          effectiveType == AppConstants.txParentAllocOut) {
        continue;
      }

      switch (effectiveType) {
        case AppConstants.txInitialPurchase:
          purchaseOrParent += tx.amount;
          break;
        case AppConstants.txInitialPot:
          initialPot += tx.amount;
          break;
        case AppConstants.txInitialHook:
          initialHook += tx.amount;
          break;
        case AppConstants.txElectricity:
          electricity += tx.amount;
          if (tx.txDate.length >= 7) {
            final ym = tx.txDate.substring(0, 7);
            monthlyElec[ym] = (monthlyElec[ym] ?? 0) + tx.amount;
          }
          break;
        case AppConstants.txReplacePot:
          replacePot += tx.amount;
          break;
        case AppConstants.txReplaceHook:
          replaceHook += tx.amount;
          break;
        case AppConstants.txFertilizer:
          fertilizer += tx.amount;
          break;
        case AppConstants.txPesticide:
          pesticide += tx.amount;
          break;
      }

      if (tx.txDate.length >= 7) {
        final ym = tx.txDate.substring(0, 7);
        monthly[ym] = (monthly[ym] ?? 0) + tx.amount;
      }
    }

    return OrchidCostSummary(
      purchaseOrParentCost: purchaseOrParent,
      initialPotCost: initialPot,
      initialHookCost: initialHook,
      electricityCost: electricity,
      replacePotCost: replacePot,
      replaceHookCost: replaceHook,
      fertilizerCost: fertilizer,
      pesticideCost: pesticide,
      monthlyCosts: monthly,
      monthlyElectricity: monthlyElec,
    );
  }
}
