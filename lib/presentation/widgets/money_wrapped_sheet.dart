import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import '../../core/utils/rupiah_formatter.dart';
import '../../domain/models/finance_models.dart';

class MoneyWrappedSheet extends StatelessWidget {
  const MoneyWrappedSheet({
    super.key,
    required this.profile,
    required this.summary,
  });

  final UserProfileModel profile;
  final MonthlySummaryModel summary;

  static Future<void> show(
    BuildContext context, {
    required UserProfileModel profile,
    required MonthlySummaryModel summary,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => MoneyWrappedSheet(profile: profile, summary: summary),
    );
  }

  int get _antiBoncosScore {
    final used = (summary.budgetUsedRatio * 100).round();
    return (100 - used).clamp(10, 100);
  }

  String _headlineQuote() {
    final top = summary.breakdown.isNotEmpty ? summary.breakdown.first : null;
    if (top == null) {
      return 'Dompet masih suci, belum ada pengeluaran tercatat bulan ini!';
    }
    return switch (profile.persona) {
      AiPersona.roasting =>
        'Juara bocor bulan ini: ${top.icon} ${top.name} (${RupiahFormatter.format(top.totalAmount)}). Dompet masih kuat kan?!',
      AiPersona.coach =>
        'Pengeluaran terbesar: ${top.icon} ${top.name} (${top.sharePercent.round()}%). Skor anti-boncos kamu $_antiBoncosScore/100.',
      AiPersona.bestie =>
        'Paling banyak buat ${top.icon} ${top.name} (${RupiahFormatter.format(top.totalAmount)}), tapi sisa budget masih aman di ${RupiahFormatter.compact(summary.remainingBudget)}!',
    };
  }

  Future<void> _shareText() async {
    final top = summary.breakdown.isNotEmpty ? summary.breakdown.first : null;
    final topLine = top != null
        ? 'Pos Terbesar: ${top.icon} ${top.name} (${RupiahFormatter.format(top.totalAmount)})'
        : 'Belum ada pengeluaran';

    final shareBody = '''
${profile.persona.emoji} SakuChat Money Wrapped — ${profile.displayName}
Skor Anti-Boncos: $_antiBoncosScore/100
Total Keluar: ${RupiahFormatter.format(summary.totalExpense)}
Sisa Budget: ${RupiahFormatter.format(summary.remainingBudget)}
$topLine

"${_headlineQuote()}"

Dicatat sambil ngobrol di SakuChat 💬
''';

    await Share.share(shareBody.trim());
  }

  @override
  Widget build(BuildContext context) {
    final top = summary.breakdown.isNotEmpty ? summary.breakdown.first : null;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.grey.shade400,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 18),
          // Shareable Story Preview Card
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [
                  Color(0xFF064E3B),
                  Color(0xFF059669),
                  Color(0xFF4338CA),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(24),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.18),
                  blurRadius: 20,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        '${profile.persona.emoji} ${profile.persona.label}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const Text(
                      'SakuChat Wrapped',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                const Text(
                  'SKOR ANTI-BONCOS',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 11,
                    letterSpacing: 1.2,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  '$_antiBoncosScore / 100',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 36,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  '"${_headlineQuote()}"',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    height: 1.45,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 18),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Total Keluar',
                            style: TextStyle(color: Colors.white70, fontSize: 11),
                          ),
                          Text(
                            RupiahFormatter.compact(summary.totalExpense),
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                            ),
                          ),
                        ],
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          const Text(
                            'Top Kategori',
                            style: TextStyle(color: Colors.white70, fontSize: 11),
                          ),
                          Text(
                            top != null ? '${top.icon} ${top.name}' : '-',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onPressed: _shareText,
              icon: const Icon(Icons.share_rounded, size: 18),
              label: const Text('Bagikan ke Story / WhatsApp'),
            ),
          ),
        ],
      ),
    );
  }
}
