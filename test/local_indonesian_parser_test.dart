import 'package:flutter_test/flutter_test.dart';
import 'package:sakuchat/data/local_indonesian_parser.dart';
import 'package:sakuchat/domain/models/finance_models.dart';

void main() {
  const wallets = [
    WalletModel(id: 'w1', name: 'BCA', type: 'bank', initialBalance: 1000000, isDefault: true),
    WalletModel(id: 'w2', name: 'QRIS / E-Wallet', type: 'ewallet', initialBalance: 500000),
    WalletModel(id: 'w3', name: 'Cash', type: 'cash', initialBalance: 200000),
  ];

  const categories = [
    CategoryModel(id: 'c1', name: 'Makan & Minum', icon: '🍜', type: TransactionType.expense, colorHex: '#F97316'),
    CategoryModel(id: 'c2', name: 'Ngopi & Jajan', icon: '☕', type: TransactionType.expense, colorHex: '#A855F7'),
    CategoryModel(id: 'c3', name: 'Transportasi', icon: '🛵', type: TransactionType.expense, colorHex: '#3B82F6'),
    CategoryModel(id: 'c4', name: 'Lainnya', icon: '📦', type: TransactionType.expense, colorHex: '#64748B'),
    CategoryModel(id: 'c5', name: 'Gaji', icon: '💼', type: TransactionType.income, colorHex: '#10B981'),
  ];

  const emptySummary = MonthlySummaryModel(
    totalExpense: 500000,
    totalIncome: 6500000,
    monthlyBudgetTarget: 3000000,
    transactionCount: 5,
    breakdown: [],
  );

  group('LocalIndonesianParser', () {
    test('parses Indonesian slang amounts accurately', () {
      expect(LocalIndonesianParser.parseAmount('parkir goceng'), 5000);
      expect(LocalIndonesianParser.parseAmount('bensin ceban'), 10000);
      expect(LocalIndonesianParser.parseAmount('kopi 28rb'), 28000);
      expect(LocalIndonesianParser.parseAmount('makan 45k'), 45000);
      expect(LocalIndonesianParser.parseAmount('gaji 6,5jt'), 6500000);
    });

    test('splits multi-item chat into categorized transactions', () {
      final res = LocalIndonesianParser.process(
        input: 'barusan beli kopi kenangan 28rb, parkir 3rb, sama makan siang 45k qris',
        persona: AiPersona.bestie,
        categories: categories,
        wallets: wallets,
        summary: emptySummary,
      );

      expect(res.intent, 'LOG_TRANSACTION');
      expect(res.createdTransactions.length, 3);
      expect(res.createdTransactions[0].amount, 28000);
      expect(res.createdTransactions[0].categoryName, 'Ngopi & Jajan');
      expect(res.createdTransactions[1].amount, 3000);
      expect(res.createdTransactions[1].categoryName, 'Transportasi');
      expect(res.createdTransactions[2].amount, 45000);
      expect(res.createdTransactions[2].categoryName, 'Makan & Minum');
      expect(res.createdTransactions[2].walletName, 'QRIS / E-Wallet');
    });

    test('handles What-If insight question deterministically', () {
      final res = LocalIndonesianParser.process(
        input: 'Aman nggak weekend ini beli sepatu 600rb?',
        persona: AiPersona.coach,
        categories: categories,
        wallets: wallets,
        summary: emptySummary,
      );

      expect(res.intent, 'ASK_INSIGHT');
      expect(res.createdTransactions, isEmpty);
      expect(res.reply, contains('Rp 600.000'));
      expect(res.reply, contains('Rp 1.900.000'));
    });

    test('asks for clarification when amount is missing', () {
      final res = LocalIndonesianParser.process(
        input: 'tadi habis makan enak banget',
        persona: AiPersona.bestie,
        categories: categories,
        wallets: wallets,
        summary: emptySummary,
      );

      expect(res.intent, 'CLARIFY');
      expect(res.createdTransactions, isEmpty);
    });
  });
}
