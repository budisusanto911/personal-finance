import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/services/report_export_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/payday_cycle.dart';
import '../../core/utils/rupiah_formatter.dart';
import '../../domain/models/finance_models.dart';
import '../providers/app_providers.dart';
import '../widgets/edit_transaction_sheet.dart';
import '../widgets/money_wrapped_sheet.dart';
import '../widgets/premium_paywall_sheet.dart';

enum _TxFilter { all, expense, income }

class ReportsScreen extends ConsumerStatefulWidget {
  const ReportsScreen({super.key});

  @override
  ConsumerState<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends ConsumerState<ReportsScreen> {
  int _cycleOffset = 0;
  _TxFilter _filter = _TxFilter.all;
  bool _exporting = false;

  Future<void> _openExportSheet(
    AppState state,
    PaydayPeriod period,
    MonthlySummaryModel summary,
    List<TransactionModel> periodTransactions,
  ) async {
    if (!state.profile.isPremium) {
      await PremiumPaywallSheet.show(
        context,
        triggerReason:
            'Export laporan PDF & CSV/Excel tersedia di SakuChat Premium!',
      );
      return;
    }

    final format = await showModalBottomSheet<String>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Export Laporan (${period.label})',
                style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
              const SizedBox(height: 12),
              ListTile(
                leading: const CircleAvatar(
                  child: Icon(Icons.picture_as_pdf_rounded),
                ),
                title: const Text('Laporan PDF Rapi'),
                subtitle: const Text(
                  'Ringkasan cashflow, tabel kategori, & daftar transaksi siap kirim',
                ),
                onTap: () => Navigator.pop(ctx, 'pdf'),
              ),
              ListTile(
                leading: const CircleAvatar(
                  child: Icon(Icons.table_chart_rounded),
                ),
                title: const Text('Spreadsheet CSV / Excel'),
                subtitle: const Text(
                  'Cocok untuk olah ulang di Excel / Google Sheets atau reimburse',
                ),
                onTap: () => Navigator.pop(ctx, 'csv'),
              ),
            ],
          ),
        ),
      ),
    );

    if (format == null) return;
    setState(() => _exporting = true);
    try {
      if (format == 'pdf') {
        await ReportExportService.exportAndSharePdf(
          profile: state.profile,
          period: period,
          summary: summary,
          transactions: periodTransactions,
        );
      } else {
        await ReportExportService.exportAndShareCsv(
          period: period,
          transactions: periodTransactions,
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal export laporan: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(appStateProvider);
    final period = state.paydayPeriod(cycleOffset: _cycleOffset);
    final periodTransactions = state.transactionsForPeriod(period);
    final summary = state.summaryForPeriod(period);
    final usedRatio = summary.budgetUsedRatio.clamp(0.0, 1.0);
    final usedPct = (summary.budgetUsedRatio * 100).round();

    final filteredTransactions = periodTransactions.where((tx) {
      return switch (_filter) {
        _TxFilter.all => true,
        _TxFilter.expense => tx.type == TransactionType.expense,
        _TxFilter.income => tx.type == TransactionType.income,
      };
    }).toList();

    final progressColor = summary.budgetUsedRatio >= 0.9
        ? AppColors.danger
        : (summary.budgetUsedRatio >= 0.7
            ? AppColors.warning
            : AppColors.primary);

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Laporan & Insight',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: TextButton.icon(
              onPressed: state.isLoading || _exporting
                  ? null
                  : () => _openExportSheet(
                        state,
                        period,
                        summary,
                        periodTransactions,
                      ),
              icon: _exporting
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.ios_share_rounded, size: 18),
              label: Text(state.profile.isPremium ? 'Export' : 'Export PRO'),
            ),
          ),
        ],
      ),
      body: state.isLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
              children: [
                // Payday Cycle Switcher
                Card(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 6,
                    ),
                    child: Row(
                      children: [
                        IconButton(
                          tooltip: 'Siklus sebelumnya',
                          onPressed: () => setState(() => _cycleOffset--),
                          icon: const Icon(Icons.chevron_left_rounded),
                        ),
                        Expanded(
                          child: InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: _cycleOffset == 0
                                ? null
                                : () => setState(() => _cycleOffset = 0),
                            child: Column(
                              children: [
                                Text(
                                  period.label,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14.5,
                                  ),
                                ),
                                Text(
                                  _cycleOffset == 0
                                      ? 'Siklus gajian saat ini (Tgl ${state.profile.paydayDate})'
                                      : 'Tap untuk kembali ke siklus saat ini',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Siklus berikutnya',
                          onPressed: _cycleOffset >= 0
                              ? null
                              : () => setState(() => _cycleOffset++),
                          icon: const Icon(Icons.chevron_right_rounded),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),

                // Weekly Money Check-in Story Card
                _WeeklyCheckInCard(
                  profile: state.profile,
                  summary: summary,
                  onShareWrapped: () => MoneyWrappedSheet.show(
                    context,
                    profile: state.profile,
                    summary: summary,
                  ),
                ),
                const SizedBox(height: 16),

                // Cashflow & Budget Progress Card
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Budget Siklus Ini',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                              ),
                            ),
                            Text(
                              '$usedPct% terpakai',
                              style: TextStyle(
                                color: progressColor,
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: LinearProgressIndicator(
                            value: usedRatio,
                            minHeight: 10,
                            backgroundColor:
                                progressColor.withValues(alpha: 0.14),
                            valueColor: AlwaysStoppedAnimation(progressColor),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: _StatMini(
                                label: 'Pengeluaran',
                                value: RupiahFormatter.format(summary.totalExpense),
                                color: AppColors.danger,
                              ),
                            ),
                            Expanded(
                              child: _StatMini(
                                label: 'Pemasukan',
                                value: RupiahFormatter.format(summary.totalIncome),
                                color: AppColors.primary,
                              ),
                            ),
                          ],
                        ),
                        const Divider(height: 22),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Sisa Budget Aman',
                              style: TextStyle(color: AppColors.textSecondary),
                            ),
                            Text(
                              RupiahFormatter.format(summary.remainingBudget),
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 15,
                                color: summary.remainingBudget < 0
                                    ? AppColors.danger
                                    : AppColors.primary,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // Category Breakdown Donut Chart
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Pengeluaran per Kategori',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                          ),
                        ),
                        const SizedBox(height: 16),
                        if (summary.breakdown.isEmpty)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 24),
                            child: Center(
                              child: Text(
                                'Belum ada pengeluaran pada siklus ini. Mulai catat lewat tab Chat!',
                                textAlign: TextAlign.center,
                                style: TextStyle(color: AppColors.textSecondary),
                              ),
                            ),
                          )
                        else ...[
                          SizedBox(
                            height: 185,
                            child: PieChart(
                              PieChartData(
                                sectionsSpace: 2,
                                centerSpaceRadius: 46,
                                sections: summary.breakdown.map((item) {
                                  return PieChartSectionData(
                                    color: item.color,
                                    value: item.totalAmount,
                                    title: '${item.sharePercent.round()}%',
                                    radius: 44,
                                    titleStyle: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  );
                                }).toList(),
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          ...summary.breakdown.map(
                            (item) => Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: Row(
                                children: [
                                  Container(
                                    width: 34,
                                    height: 34,
                                    decoration: BoxDecoration(
                                      color: item.color.withValues(alpha: 0.14),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    alignment: Alignment.center,
                                    child: Text(
                                      item.icon,
                                      style: const TextStyle(fontSize: 16),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          item.name,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        Text(
                                          '${item.txCount} transaksi • ${item.sharePercent.toStringAsFixed(1)}%',
                                          style: const TextStyle(
                                            fontSize: 12,
                                            color: AppColors.textSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Text(
                                    RupiahFormatter.format(item.totalAmount),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // Filter chips + Transaction list
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Transaksi (${filteredTransactions.length})',
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: AppColors.textSecondary,
                          ),
                    ),
                    Wrap(
                      spacing: 6,
                      children: [
                        ChoiceChip(
                          label: const Text('Semua', style: TextStyle(fontSize: 11.5)),
                          selected: _filter == _TxFilter.all,
                          onSelected: (_) => setState(() => _filter = _TxFilter.all),
                        ),
                        ChoiceChip(
                          label: const Text('Keluar', style: TextStyle(fontSize: 11.5)),
                          selected: _filter == _TxFilter.expense,
                          onSelected: (_) =>
                              setState(() => _filter = _TxFilter.expense),
                        ),
                        ChoiceChip(
                          label: const Text('Masuk', style: TextStyle(fontSize: 11.5)),
                          selected: _filter == _TxFilter.income,
                          onSelected: (_) =>
                              setState(() => _filter = _TxFilter.income),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (filteredTransactions.isEmpty)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(20),
                      child: Center(
                        child: Text(
                          'Belum ada transaksi untuk filter ini.',
                          style: TextStyle(color: AppColors.textSecondary),
                        ),
                      ),
                    ),
                  )
                else
                  ...filteredTransactions.map((tx) {
                    final isIncome = tx.type == TransactionType.income;
                    return Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        onTap: () => EditTransactionSheet.show(context, tx),
                        leading: CircleAvatar(
                          backgroundColor:
                              tx.categoryColor.withValues(alpha: 0.14),
                          child: Text(tx.categoryIcon),
                        ),
                        title: Text(
                          tx.merchant,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(
                          '${tx.categoryName} • ${tx.walletName} • ${RupiahFormatter.shortDate(tx.occurredAt)}',
                          style: const TextStyle(fontSize: 12),
                        ),
                        trailing: Text(
                          '${isIncome ? '+' : '-'}${RupiahFormatter.format(tx.amount)}',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color:
                                isIncome ? AppColors.primary : AppColors.danger,
                          ),
                        ),
                      ),
                    );
                  }),
              ],
            ),
    );
  }
}

class _WeeklyCheckInCard extends StatelessWidget {
  const _WeeklyCheckInCard({
    required this.profile,
    required this.summary,
    required this.onShareWrapped,
  });

  final UserProfileModel profile;
  final MonthlySummaryModel summary;
  final VoidCallback onShareWrapped;

  String _narrative() {
    final top = summary.breakdown.isNotEmpty ? summary.breakdown.first : null;
    if (top == null) {
      return 'Belum ada transaksi di siklus ini. Yuk mulai curhat pengeluaran pertamamu di tab Chat!';
    }
    final pct = (summary.budgetUsedRatio * 100).round();
    return switch (profile.persona) {
      AiPersona.roasting =>
        'Pos paling bocor siklus ini: ${top.icon} ${top.name} (${RupiahFormatter.format(top.totalAmount)}). Baru kepake $pct% budget sih, tapi jangan lengah!',
      AiPersona.coach =>
        'Pengeluaran terbesar ada di ${top.icon} ${top.name} (${top.sharePercent.round()}% dari total). Budget terpakai $pct%, sisa aman ${RupiahFormatter.compact(summary.remainingBudget)}.',
      AiPersona.bestie =>
        'Sejauh ini paling banyak kepake buat ${top.icon} ${top.name} (${RupiahFormatter.format(top.totalAmount)}). Budget masih sisa ${RupiahFormatter.compact(summary.remainingBudget)}, mantap!',
    };
  }

  @override
  Widget build(BuildContext context) {
    final persona = profile.persona;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF059669), Color(0xFF4F46E5)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(persona.emoji, style: const TextStyle(fontSize: 18)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Money Check-in • ${persona.label}',
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              TextButton.icon(
                style: TextButton.styleFrom(
                  foregroundColor: Colors.white,
                  backgroundColor: Colors.white.withValues(alpha: 0.16),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: onShareWrapped,
                icon: const Icon(Icons.auto_awesome_rounded, size: 14),
                label: const Text(
                  'Wrapped',
                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            _narrative(),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 14.5,
              height: 1.45,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatMini extends StatelessWidget {
  const _StatMini({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 15,
            color: color,
          ),
        ),
      ],
    );
  }
}
