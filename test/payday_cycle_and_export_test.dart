import 'package:flutter_test/flutter_test.dart';
import 'package:sakuchat/core/services/report_export_service.dart';
import 'package:sakuchat/core/utils/payday_cycle.dart';
import 'package:sakuchat/domain/models/finance_models.dart';

void main() {
  group('PaydayCycleCalculator', () {
    test('returns current cycle when reference day is on or after payday', () {
      final period = PaydayCycleCalculator.periodFor(
        reference: DateTime(2026, 12, 30),
        paydayDate: 25,
      );

      expect(period.start, DateTime(2026, 12, 25));
      expect(period.endExclusive, DateTime(2027, 1, 25));
      expect(period.endInclusive, DateTime(2027, 1, 24));
      expect(period.contains(DateTime(2026, 12, 30)), isTrue);
      expect(period.contains(DateTime(2026, 12, 24)), isFalse);
    });

    test('returns cycle starting previous month when before payday', () {
      final period = PaydayCycleCalculator.periodFor(
        reference: DateTime(2026, 12, 10),
        paydayDate: 25,
      );

      expect(period.start, DateTime(2026, 11, 25));
      expect(period.endExclusive, DateTime(2026, 12, 25));
      expect(period.contains(DateTime(2026, 12, 10)), isTrue);
    });

    test('shifts accurately to previous cycle with negative offset', () {
      final prev = PaydayCycleCalculator.periodFor(
        reference: DateTime(2026, 1, 15),
        paydayDate: 25,
        cycleOffset: -1,
      );

      expect(prev.start, DateTime(2025, 11, 25));
      expect(prev.endExclusive, DateTime(2025, 12, 25));
    });
  });

  group('ReportExportService', () {
    test('generates escaped RFC-4180 CSV content', () {
      final txs = [
        TransactionModel(
          id: 't1',
          type: TransactionType.expense,
          amount: 28000,
          merchant: 'Kopi Kenangan, Mall',
          note: 'Beli "es kopi"',
          categoryId: 'c1',
          categoryName: 'Ngopi & Jajan',
          categoryIcon: '☕',
          categoryColorHex: '#A855F7',
          walletId: 'w1',
          walletName: 'QRIS / E-Wallet',
          occurredAt: DateTime(2026, 12, 30, 10, 0),
        ),
      ];

      final csv = ReportExportService.buildCsvContent(transactions: txs);
      final lines = csv.trim().split('\n');

      expect(lines.length, 2);
      expect(
        lines[0],
        'Tanggal,Tipe,Merchant,Kategori,Dompet,Nominal,Catatan',
      );
      expect(
        lines[1],
        '2026-12-30,Pengeluaran,"Kopi Kenangan, Mall",Ngopi & Jajan,QRIS / E-Wallet,28000,"Beli ""es kopi"""',
      );
    });
  });
}
