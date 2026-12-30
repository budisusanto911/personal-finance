import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/rupiah_formatter.dart';
import '../../domain/models/finance_models.dart';
import '../providers/app_providers.dart';
import '../widgets/premium_paywall_sheet.dart';

class WalletsProfileScreen extends ConsumerWidget {
  const WalletsProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(appStateProvider);
    final profile = state.profile;
    final totalBalance = state.wallets.fold<double>(
      0,
      (sum, w) => sum + state.walletBalance(w),
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Dompet & Persona AI',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: state.isLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
              children: [
                // Connection Status Banner
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: (state.isLiveMode
                            ? AppColors.primary
                            : AppColors.accent)
                        .withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: (state.isLiveMode
                              ? AppColors.primary
                              : AppColors.accent)
                          .withValues(alpha: 0.3),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        state.isLiveMode
                            ? Icons.cloud_done_rounded
                            : Icons.science_rounded,
                        color: state.isLiveMode
                            ? AppColors.primary
                            : AppColors.accent,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          state.isLiveMode
                              ? 'Terhubung ke Supabase + NVIDIA NIM API.'
                              : 'Interactive Demo Mode aktif. Isi SUPABASE_URL & SUPABASE_ANON_KEY di .env untuk sync cloud & NVIDIA NIM live.',
                          style: const TextStyle(fontSize: 12.5, height: 1.35),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // Total Balance & Wallets
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Total Saldo Dompet',
                          style: TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                        Text(
                          RupiahFormatter.format(totalBalance),
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        if (state.wallets.length >= 2)
                          TextButton.icon(
                            onPressed: () =>
                                _showTransferDialog(context, ref, state.wallets),
                            icon: const Icon(Icons.swap_horiz_rounded, size: 18),
                            label: const Text('Transfer'),
                          ),
                        TextButton.icon(
                          onPressed: () => _showAddWalletDialog(context, ref),
                          icon: const Icon(Icons.add_rounded, size: 18),
                          label: const Text('Dompet'),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ...state.wallets.map((w) {
                  final balance = state.walletBalance(w);
                  return Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor:
                            AppColors.primary.withValues(alpha: 0.12),
                        child: Icon(
                          _walletIcon(w.type),
                          color: AppColors.primary,
                          size: 20,
                        ),
                      ),
                      title: Text(
                        w.name,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(w.type.toUpperCase()),
                      trailing: Text(
                        RupiahFormatter.format(balance),
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                    ),
                  );
                }),
                const SizedBox(height: 20),

                // Budget Target & Payday Cycle
                Card(
                  child: Column(
                    children: [
                      ListTile(
                        leading: const CircleAvatar(
                          child: Icon(Icons.flag_rounded),
                        ),
                        title: const Text(
                          'Target Budget Bulanan',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(
                          RupiahFormatter.format(profile.monthlyBudgetTarget),
                        ),
                        trailing: TextButton(
                          onPressed: () => _showBudgetDialog(
                            context,
                            ref,
                            profile.monthlyBudgetTarget,
                          ),
                          child: const Text('Ubah'),
                        ),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: const CircleAvatar(
                          child: Icon(Icons.calendar_month_rounded),
                        ),
                        title: const Text(
                          'Tanggal Gajian (Payday Cycle)',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text('Setiap tanggal ${profile.paydayDate}'),
                        trailing: TextButton(
                          onPressed: () => _showPaydayDialog(
                            context,
                            ref,
                            profile.paydayDate,
                          ),
                          child: const Text('Ubah'),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                // AI Persona Picker
                const Text(
                  'Pilih Gaya Ngobrol AI (Persona)',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                ),
                const SizedBox(height: 8),
                ...AiPersona.values.map((persona) {
                  final selected = profile.persona == persona;
                  return Card(
                    margin: const EdgeInsets.only(bottom: 10),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: BorderSide(
                        color: selected
                            ? AppColors.primary
                            : Theme.of(context).dividerColor,
                        width: selected ? 1.8 : 1,
                      ),
                    ),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () {
                        if (state.isLiveMode &&
                            persona.isPremium &&
                            !profile.isPremium) {
                          PremiumPaywallSheet.show(
                            context,
                            triggerReason:
                                'Aktifkan Premium untuk membuka persona ${persona.label}!',
                          );
                          return;
                        }
                        ref
                            .read(appStateProvider.notifier)
                            .changePersona(persona);
                      },
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(
                                  persona.emoji,
                                  style: const TextStyle(fontSize: 20),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    persona.label,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14.5,
                                    ),
                                  ),
                                ),
                                if (persona.isPremium)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.warning
                                          .withValues(alpha: 0.16),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: const Text(
                                      'PRO',
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                        color: AppColors.warning,
                                      ),
                                    ),
                                  ),
                                if (selected) ...[
                                  const SizedBox(width: 6),
                                  const Icon(
                                    Icons.check_circle_rounded,
                                    color: AppColors.primary,
                                    size: 20,
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              persona.tagline,
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              '"${persona.sampleQuote}"',
                              style: const TextStyle(
                                fontSize: 12,
                                fontStyle: FontStyle.italic,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }),
                const SizedBox(height: 12),

                // SakuChat Premium Teaser Card
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF1E293B), Color(0xFF312E81)],
                    ),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.auto_awesome_rounded,
                            color: Colors.amber,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            profile.isPremium
                                ? 'SakuChat Premium Aktif'
                                : 'SakuChat Premium',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        profile.isPremium
                            ? 'Semua fitur aktif: Scan Struk/QRIS Unlimited, Tanya AI Unlimited, & semua Persona terbuka!'
                            : 'Kuota bulan ini — Scan Struk: ${profile.monthlyScanUsed}/${UserProfileModel.freeScanLimit} • Tanya AI: ${profile.monthlyInsightUsed}/${UserProfileModel.freeInsightLimit}',
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 12.5,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 12),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: Colors.amber,
                          foregroundColor: Colors.black,
                        ),
                        onPressed: () => PremiumPaywallSheet.show(context),
                        child: Text(
                          profile.isPremium
                              ? 'Kelola Paket Premium'
                              : 'Lihat Paket Premium',
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => context.push('/onboarding'),
                        icon: const Icon(Icons.tune_rounded, size: 16),
                        label: const Text('Onboarding'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => context.push('/auth'),
                        icon: const Icon(Icons.login_rounded, size: 16),
                        label: Text(state.isLiveMode ? 'Akun Cloud' : 'Login Cloud'),
                      ),
                    ),
                  ],
                ),
                if (!state.isLiveMode) ...[
                  const SizedBox(height: 8),
                  TextButton.icon(
                    onPressed: () async {
                      await ref.read(appStateProvider.notifier).resetDemoData();
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Data Demo berhasil di-reset ke awal.'),
                          ),
                        );
                      }
                    },
                    icon: const Icon(Icons.restart_alt_rounded, size: 16),
                    label: const Text('Reset Data Demo'),
                  ),
                ],
              ],
            ),
    );
  }

  IconData _walletIcon(String type) {
    return switch (type) {
      'cash' => Icons.payments_outlined,
      'ewallet' => Icons.qr_code_scanner_rounded,
      'credit' => Icons.credit_card_rounded,
      _ => Icons.account_balance_rounded,
    };
  }

  Future<void> _showBudgetDialog(
    BuildContext context,
    WidgetRef ref,
    double current,
  ) async {
    final ctrl = TextEditingController(text: current.round().toString());
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Target Budget Bulanan'),
        content: TextField(
          controller: ctrl,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(prefixText: 'Rp '),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () async {
              final val = double.tryParse(
                ctrl.text.replaceAll('.', '').replaceAll(',', ''),
              );
              if (val != null && val > 0) {
                await ref
                    .read(appStateProvider.notifier)
                    .changeBudgetTarget(val);
              }
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
    ctrl.dispose();
  }

  Future<void> _showPaydayDialog(
    BuildContext context,
    WidgetRef ref,
    int currentPayday,
  ) async {
    var selectedDay = currentPayday.clamp(1, 28);
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text('Atur Tanggal Gajian'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Tanggal $selectedDay',
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: AppColors.primary,
                ),
              ),
              Slider(
                min: 1,
                max: 28,
                divisions: 27,
                value: selectedDay.toDouble(),
                onChanged: (v) => setState(() => selectedDay = v.round()),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () async {
                await ref
                    .read(appStateProvider.notifier)
                    .changePaydayDate(selectedDay);
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showAddWalletDialog(BuildContext context, WidgetRef ref) async {
    final nameCtrl = TextEditingController();
    final balCtrl = TextEditingController(text: '0');
    var selectedType = 'ewallet';

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text('Tambah Dompet'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(
                  labelText: 'Nama Dompet (misal GoPay / Jago)',
                ),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                value: selectedType,
                decoration: const InputDecoration(labelText: 'Jenis'),
                items: const [
                  DropdownMenuItem(value: 'bank', child: Text('Bank')),
                  DropdownMenuItem(value: 'ewallet', child: Text('E-Wallet / QRIS')),
                  DropdownMenuItem(value: 'cash', child: Text('Cash')),
                  DropdownMenuItem(value: 'credit', child: Text('Kartu Kredit')),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => selectedType = v);
                },
              ),
              const SizedBox(height: 10),
              TextField(
                controller: balCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Saldo Awal',
                  prefixText: 'Rp ',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () async {
                final name = nameCtrl.text.trim();
                final bal = double.tryParse(
                      balCtrl.text.replaceAll('.', '').replaceAll(',', ''),
                    ) ??
                    0;
                if (name.isNotEmpty) {
                  await ref.read(appStateProvider.notifier).addWallet(
                        name: name,
                        type: selectedType,
                        initialBalance: bal,
                      );
                }
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('Tambah'),
            ),
          ],
        ),
      ),
    );
    nameCtrl.dispose();
    balCtrl.dispose();
  }

  Future<void> _showTransferDialog(
    BuildContext context,
    WidgetRef ref,
    List<WalletModel> wallets,
  ) async {
    if (wallets.length < 2) return;
    var fromId = wallets.first.id;
    var toId = wallets[1].id;
    final amountCtrl = TextEditingController();

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text('Transfer Antar Dompet'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                value: fromId,
                decoration: const InputDecoration(labelText: 'Dari Dompet'),
                items: wallets
                    .map((w) => DropdownMenuItem(value: w.id, child: Text(w.name)))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => fromId = v);
                },
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                value: toId,
                decoration: const InputDecoration(labelText: 'Ke Dompet'),
                items: wallets
                    .map((w) => DropdownMenuItem(value: w.id, child: Text(w.name)))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => toId = v);
                },
              ),
              const SizedBox(height: 10),
              TextField(
                controller: amountCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Nominal Transfer',
                  prefixText: 'Rp ',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () async {
                final val = double.tryParse(
                  amountCtrl.text.replaceAll('.', '').replaceAll(',', ''),
                );
                if (val == null || val <= 0 || fromId == toId) return;
                final from = wallets.firstWhere((w) => w.id == fromId);
                final to = wallets.firstWhere((w) => w.id == toId);
                await ref.read(appStateProvider.notifier).transferBetweenWallets(
                      fromWallet: from,
                      toWallet: to,
                      amount: val,
                    );
                if (ctx.mounted) {
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        'Transfer ${RupiahFormatter.format(val)} dari ${from.name} ke ${to.name} berhasil!',
                      ),
                    ),
                  );
                }
              },
              child: const Text('Transfer'),
            ),
          ],
        ),
      ),
    );
    amountCtrl.dispose();
  }
}
