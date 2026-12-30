import 'package:uuid/uuid.dart';
import '../core/utils/rupiah_formatter.dart';
import '../domain/models/finance_models.dart';

class LocalChatResult {
  const LocalChatResult({
    required this.intent,
    required this.reply,
    this.createdTransactions = const [],
  });

  final String intent;
  final String reply;
  final List<TransactionModel> createdTransactions;
}

/// Smart local Indonesian slang & multi-item parser used for Interactive Demo Mode
/// and unit testing (mirrors the NVIDIA NIM Edge Function behavior offline).
class LocalIndonesianParser {
  static const _uuid = Uuid();

  static final RegExp _amountRegex = RegExp(
    r'(\d+(?:[.,]\d{1,3})?)\s*(jt|juta|rb|ribu|k)?\b|\b(ceban|goceng|noban|seceng|gopek)\b',
    caseSensitive: false,
  );

  static LocalChatResult process({
    required String input,
    required AiPersona persona,
    required List<CategoryModel> categories,
    required List<WalletModel> wallets,
    required MonthlySummaryModel summary,
  }) {
    final lower = input.toLowerCase().trim();

    // 1. Check ASK_INSIGHT / WHAT_IF intent
    final isQuestion = lower.contains('?') ||
        lower.contains('boros') ||
        lower.contains('sisa budget') ||
        lower.contains('rekap') ||
        lower.contains('ringkasan') ||
        lower.contains('laporan') ||
        lower.contains('aman nggak') ||
        lower.contains('aman gak') ||
        lower.contains('aman ga') ||
        lower.contains('boleh beli') ||
        lower.contains('berapa total');

    if (isQuestion) {
      return LocalChatResult(
        intent: 'ASK_INSIGHT',
        reply: _buildInsightReply(
          input: input,
          persona: persona,
          summary: summary,
        ),
      );
    }

    // 2. Try parsing single or multi-item transactions
    final globalWallet = _detectWallet(lower, wallets);
    final chunks = input
        .split(RegExp(r',|\bsama\b|\bterus\b|\btrus\b|\bdan\b|\+', caseSensitive: false))
        .map((c) => c.trim())
        .where((c) => c.isNotEmpty)
        .toList();

    final created = <TransactionModel>[];
    for (final chunk in chunks) {
      final parsedAmount = parseAmount(chunk);
      if (parsedAmount == null || parsedAmount <= 0) continue;

      final isIncome = _looksLikeIncome(chunk.toLowerCase());
      final type = isIncome ? TransactionType.income : TransactionType.expense;
      final category = _matchCategory(chunk.toLowerCase(), type, categories);
      final wallet = _detectWallet(chunk.toLowerCase(), wallets) ?? globalWallet ?? wallets.first;
      final merchant = _cleanMerchant(chunk, category.name);

      created.add(
        TransactionModel(
          id: _uuid.v4(),
          type: type,
          amount: parsedAmount,
          merchant: merchant,
          note: chunk,
          categoryId: category.id,
          categoryName: category.name,
          categoryIcon: category.icon,
          categoryColorHex: category.colorHex,
          walletId: wallet.id,
          walletName: wallet.name,
          occurredAt: DateTime.now(),
        ),
      );
    }

    if (created.isNotEmpty) {
      final totalAdded = created.fold<double>(0, (sum, t) => sum + t.amount);
      final newRemaining = summary.remainingBudget -
          created
              .where((t) => t.type == TransactionType.expense)
              .fold<double>(0, (sum, t) => sum + t.amount);

      return LocalChatResult(
        intent: 'LOG_TRANSACTION',
        createdTransactions: created,
        reply: _buildLogReply(
          persona: persona,
          count: created.length,
          totalAdded: totalAdded,
          isIncomeOnly: created.every((t) => t.type == TransactionType.income),
          newRemainingBudget: newRemaining,
        ),
      );
    }

    // 3. Check if user mentioned buying something without an amount
    if (RegExp(r'\b(beli|bayar|jajan|makan|ngopi|isi|topup|transfer|gajian)\b')
        .hasMatch(lower)) {
      return LocalChatResult(
        intent: 'CLARIFY',
        reply: switch (persona) {
          AiPersona.roasting =>
            'Eh, jajan apa tuh kok nominalnya disembunyiin? Sebutin angkanya dong biar gue catet!',
          AiPersona.coach =>
            'Nominalnya belum disebut nih. Tulis angkanya ya (misal "kopi 28rb") biar langsung masuk catatan.',
          AiPersona.bestie =>
            'Mantap! Habis berapa tuh biar sekalian gue catetin? Tulis aja misal "28rb" ya.',
        },
      );
    }

    // 4. Small talk fallback
    return LocalChatResult(
      intent: 'SMALL_TALK',
      reply: switch (persona) {
        AiPersona.roasting =>
          'Siap mantau dompet kamu nih! Kirim aja pengeluaran hari ini, jangan ada yang ditutup-tutupin ya.',
        AiPersona.coach =>
          'Halo! Kamu bisa langsung ketik pengeluaran (misal "makan 35rb, parkir 3rb") atau tanya kondisi budget bulan ini.',
        AiPersona.bestie =>
          'Hai! Cerita aja hari ini habis jajan apa atau mau nanya sisa budget bulan ini, gue siap bantuin.',
      },
    );
  }

  static double? parseAmount(String text) {
    final matches = _amountRegex.allMatches(text);
    for (final m in matches) {
      final slang = m.group(3)?.toLowerCase();
      if (slang != null) {
        return switch (slang) {
          'gopek' => 500,
          'seceng' => 1000,
          'goceng' => 5000,
          'ceban' => 10000,
          'noban' => 20000,
          _ => null,
        };
      }

      final numStr = m.group(1);
      final unit = m.group(2)?.toLowerCase();
      if (numStr == null) continue;

      if (unit == 'jt' || unit == 'juta') {
        final normalized = numStr.replaceAll(',', '.');
        final val = double.tryParse(normalized);
        if (val != null) return val * 1000000;
      } else if (unit == 'rb' || unit == 'ribu' || unit == 'k') {
        final normalized = numStr.replaceAll(',', '.');
        final val = double.tryParse(normalized);
        if (val != null) return val * 1000;
      } else {
        final digitsOnly = numStr.replaceAll('.', '').replaceAll(',', '');
        final val = double.tryParse(digitsOnly);
        if (val != null && val >= 500) return val;
      }
    }
    return null;
  }

  static bool _looksLikeIncome(String text) {
    return RegExp(
      r'\b(gaji|gajian|bonus|freelance|projek|project|dikasih|pemasukan|masuk|thr|transferan masuk)\b',
    ).hasMatch(text);
  }

  static WalletModel? _detectWallet(String text, List<WalletModel> wallets) {
    if (RegExp(r'\b(qris|gopay|ovo|dana|shopeepay|e-?wallet)\b').hasMatch(text)) {
      return wallets.firstWhere(
        (w) => w.type == 'ewallet',
        orElse: () => wallets.first,
      );
    }
    if (RegExp(r'\b(cash|tunai|uang tunai)\b').hasMatch(text)) {
      return wallets.firstWhere(
        (w) => w.type == 'cash',
        orElse: () => wallets.first,
      );
    }
    for (final w in wallets) {
      if (text.contains(w.name.toLowerCase())) return w;
    }
    return null;
  }

  static CategoryModel _matchCategory(
    String text,
    TransactionType type,
    List<CategoryModel> categories,
  ) {
    String targetName = type == TransactionType.income ? 'Gaji' : 'Lainnya';

    if (type == TransactionType.income) {
      if (RegExp(r'\b(freelance|bonus|projek|project|tip)\b').hasMatch(text)) {
        targetName = 'Freelance / Bonus';
      }
    } else {
      if (RegExp(r'\b(kopi|coffee|kenangan|fore|starbucks|boba|mixue|es krim|snack|jajan|martabak|cemilan)\b')
          .hasMatch(text)) {
        targetName = 'Ngopi & Jajan';
      } else if (RegExp(r'\b(makan|nasi|ayam|bakso|mie|warteg|padang|sate|sarapan|dinner|lunch|gofood|grabfood)\b')
          .hasMatch(text)) {
        targetName = 'Makan & Minum';
      } else if (RegExp(r'\b(bensin|pertamax|pertalite|parkir|gojek|grab|ojol|mrt|krl|tj|tol|transjakarta)\b')
          .hasMatch(text)) {
        targetName = 'Transportasi';
      } else if (RegExp(r'\b(beli|sepatu|baju|shopee|tokped|tokopedia|skincare|indomaret|alfamart|uniqlo)\b')
          .hasMatch(text)) {
        targetName = 'Belanja';
      } else if (RegExp(r'\b(listrik|wifi|indihome|spotify|netflix|icloud|pulsa|kuota|kos|kost|tagihan)\b')
          .hasMatch(text)) {
        targetName = 'Tagihan & Langganan';
      } else if (RegExp(r'\b(bioskop|nonton|nongkrong|game|steam|mlbb|konser|karaoke)\b')
          .hasMatch(text)) {
        targetName = 'Hiburan & Nongkrong';
      } else if (RegExp(r'\b(obat|apotek|dokter|vitamin|gym|rs|klinik)\b')
          .hasMatch(text)) {
        targetName = 'Kesehatan';
      }
    }

    return categories.firstWhere(
      (c) => c.name.toLowerCase() == targetName.toLowerCase() && c.type == type,
      orElse: () => categories.firstWhere(
        (c) => c.type == type,
        orElse: () => categories.first,
      ),
    );
  }

  static String _cleanMerchant(String chunk, String fallback) {
    var cleaned = chunk
        .replaceAll(_amountRegex, '')
        .replaceAll(
          RegExp(
            r'\b(barusan|tadi|habis|beli|bayar|buat|pake|pakai|via|lewat|qris|bca|gopay|ovo|dana|cash|tunai|sama|terus)\b',
            caseSensitive: false,
          ),
          '',
        )
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();

    if (cleaned.isEmpty) return fallback;
    return cleaned[0].toUpperCase() + cleaned.substring(1);
  }

  static String _buildLogReply({
    required AiPersona persona,
    required int count,
    required double totalAdded,
    required bool isIncomeOnly,
    required double newRemainingBudget,
  }) {
    final totalStr = RupiahFormatter.format(totalAdded);
    final remStr = RupiahFormatter.format(newRemainingBudget);

    if (isIncomeOnly) {
      return switch (persona) {
        AiPersona.roasting =>
          'Cieee pemasukan $totalStr masuk! Jangan langsung kalap checkout keranjang oren ya!',
        AiPersona.coach =>
          'Pemasukan $totalStr tercatat. Bagus! Pertimbangkan sisihkan minimal 20% ke tabungan hari ini.',
        AiPersona.bestie =>
          'Yeay! Pemasukan $totalStr udah gue catet. Semoga makin lancar rezekinya ya!',
      };
    }

    final itemLabel = count > 1 ? '$count transaksi ($totalStr)' : totalStr;

    return switch (persona) {
      AiPersona.roasting => newRemainingBudget < 500000
          ? 'Dicatet $itemLabel. Sisa budget tinggal $remStr nih, udah waktunya masak mie atau bawa bekal!'
          : 'Oke $itemLabel masuk catatan. Sisa budget masih $remStr — jangan dijadiin alasan buat jajan terus ya!',
      AiPersona.coach =>
        'Tercatat $itemLabel. Sisa budget bulanan kamu sekarang $remStr. Tap kartu di bawah kalau mau koreksi kategori.',
      AiPersona.bestie =>
        'Beres! $itemLabel udah langsung gue rapiin ke catatan. Sisa budget bulan ini masih $remStr ya.',
    };
  }

  static String _buildInsightReply({
    required String input,
    required AiPersona persona,
    required MonthlySummaryModel summary,
  }) {
    final simulatedAmount = parseAmount(input);
    final usedPct = (summary.budgetUsedRatio * 100).toStringAsFixed(0);
    final topCat = summary.breakdown.isNotEmpty ? summary.breakdown.first : null;

    // What-if simulator when user asks "aman nggak beli X 600rb?"
    if (simulatedAmount != null && simulatedAmount > 0) {
      final afterPurchase = summary.remainingBudget - simulatedAmount;
      final simStr = RupiahFormatter.format(simulatedAmount);
      final afterStr = RupiahFormatter.format(afterPurchase);

      if (afterPurchase < 0) {
        return switch (persona) {
          AiPersona.roasting =>
            'Waduh, kalau beli $simStr budget kamu langsung minus $afterStr! Tahan dulu deh, tunggu gajian berikutnya biar nggak nangis di akhir bulan.',
          AiPersona.coach =>
            'Tidak disarankan sekarang. Transaksi $simStr akan membuat budget defisit $afterStr. Tunda dulu atau alokasikan dari pos dana khusus.',
          AiPersona.bestie =>
            'Hmm agak mepet nih, kalau ambil $simStr sisa budget jadi minus $afterStr. Mending di-wishlist dulu sampai gajian ya!',
        };
      }
      return switch (persona) {
        AiPersona.roasting =>
          'Secara hitungan masih cukup sih buat $simStr (sisa $afterStr), tapi yakin itu butuh bukan cuma laper mata?',
        AiPersona.coach =>
          'Masih masuk budget. Setelah pengeluaran $simStr, sisa budget kamu $afterStr. Pastikan tidak mengganggu kebutuhan wajib sisa bulan ini.',
        AiPersona.bestie =>
          'Masih aman kok! Kalau beli $simStr, sisa budget bulan ini masih $afterStr. Gas kalau emang lagi butuh ya!',
      };
    }

    // General spending breakdown insight
    final expStr = RupiahFormatter.format(summary.totalExpense);
    final remStr = RupiahFormatter.format(summary.remainingBudget);
    final topStr = topCat != null
        ? '${topCat.icon} ${topCat.name} (${RupiahFormatter.format(topCat.totalAmount)} / ${topCat.sharePercent.toStringAsFixed(0)}%)'
        : 'belum ada pengeluaran';

    return switch (persona) {
      AiPersona.roasting =>
        'Bulan ini kamu udah keluar $expStr ($usedPct% budget) dan juaranya ada di $topStr. Sisa budget $remStr — yuk mulai ngerem tipis-tipis!',
      AiPersona.coach =>
        'Total pengeluaran bulan ini $expStr ($usedPct% dari target), sisa budget $remStr. Pos terbesar: $topStr. Fokus kontrol kategori terbesar untuk hasil paling cepat.',
      AiPersona.bestie =>
        'Bulan ini pengeluaranmu $expStr ($usedPct% budget), sisa aman $remStr. Paling banyak kepake di $topStr nih!',
    };
  }
}
