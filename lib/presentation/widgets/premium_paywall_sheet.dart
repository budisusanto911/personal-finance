import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_theme.dart';
import '../../data/billing_service.dart';
import '../providers/app_providers.dart';

class PremiumPaywallSheet extends ConsumerStatefulWidget {
  const PremiumPaywallSheet({super.key, this.triggerReason});

  final String? triggerReason;

  static Future<void> show(BuildContext context, {String? triggerReason}) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => PremiumPaywallSheet(triggerReason: triggerReason),
    );
  }

  @override
  ConsumerState<PremiumPaywallSheet> createState() =>
      _PremiumPaywallSheetState();
}

class _PremiumPaywallSheetState extends ConsumerState<PremiumPaywallSheet> {
  bool _isAnnual = true;

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(appStateProvider);
    final isPremium = state.profile.isPremium;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade400,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.amber.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Text(
                '✨ SAKUCHAT PREMIUM',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFFB45309),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'Upgrade Financial Buddy Kamu',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            if (widget.triggerReason != null) ...[
              const SizedBox(height: 6),
              Text(
                widget.triggerReason!,
                style: const TextStyle(
                  color: AppColors.accent,
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
            ],
            const SizedBox(height: 16),
            const _BenefitRow(
              icon: Icons.document_scanner_rounded,
              title: 'Scan Struk & Screenshot QRIS Unlimited',
              subtitle: 'Gratis 3x/bulan → Tanpa batas via NVIDIA Vision AI',
            ),
            const _BenefitRow(
              icon: Icons.local_fire_department_rounded,
              title: 'Buka Semua Persona AI',
              subtitle: 'Coach Realistis + Mode Roasting Emak-Emak Hemat',
            ),
            const _BenefitRow(
              icon: Icons.auto_graph_rounded,
              title: 'Tanya AI & Simulasi What-If Unlimited',
              subtitle: 'Cek "aman nggak beli X?" & proyeksi akhir bulan kapan saja',
            ),
            const _BenefitRow(
              icon: Icons.file_download_outlined,
              title: 'Multi-Dompet & Export PDF/Excel',
              subtitle: 'Rapi buat freelancer, cicilan, atau reimburse kantor',
            ),
            const SizedBox(height: 16),
            // Billing toggle cards
            Row(
              children: [
                Expanded(
                  child: _PlanCard(
                    title: 'Bulanan',
                    price: 'Rp 19.000',
                    subtitle: 'per bulan',
                    selected: !_isAnnual,
                    onTap: () => setState(() => _isAnnual = false),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _PlanCard(
                    title: 'Tahunan',
                    price: 'Rp 179.000',
                    subtitle: 'Hemat 21% (~14,9rb/bln)',
                    badge: 'POPULER',
                    selected: _isAnnual,
                    onTap: () => setState(() => _isAnnual = true),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: () async {
                  if (!state.isLiveMode && isPremium) {
                    ref.read(appStateProvider.notifier).toggleDemoPremium();
                    Navigator.pop(context);
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Mode Demo: Kembali ke paket Free.'),
                      ),
                    );
                    return;
                  }

                  final billing = ref.read(billingServiceProvider);
                  final plan = _isAnnual
                      ? SubscriptionPlan.yearly
                      : SubscriptionPlan.monthly;
                  final outcome = await billing.purchase(plan);
                  if (outcome.isPremiumActive) {
                    ref
                        .read(appStateProvider.notifier)
                        .setPremiumStatus(true);
                  }
                  if (context.mounted) {
                    Navigator.pop(context);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(outcome.message)),
                    );
                  }
                },
                child: Text(
                  !state.isLiveMode
                      ? (isPremium
                          ? 'Matikan Simulasi Pro (Demo)'
                          : 'Aktifkan Simulasi Pro (Gratis di Demo)')
                      : (_isAnnual
                          ? 'Mulai Premium — Rp 179rb/tahun'
                          : 'Mulai Premium — Rp 19rb/bulan'),
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ),
            const SizedBox(height: 6),
            Center(
              child: TextButton(
                onPressed: () async {
                  final billing = ref.read(billingServiceProvider);
                  final res = await billing.restorePurchases();
                  if (res.isPremiumActive) {
                    ref.read(appStateProvider.notifier).setPremiumStatus(true);
                  }
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(res.message)),
                    );
                  }
                },
                child: const Text(
                  'Pulihkan Pembelian',
                  style: TextStyle(fontSize: 12.5),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BenefitRow extends StatelessWidget {
  const _BenefitRow({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 18, color: AppColors.primary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 13.5,
                  ),
                ),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({
    required this.title,
    required this.price,
    required this.subtitle,
    required this.selected,
    required this.onTap,
    this.badge,
  });

  final String title;
  final String price;
  final String subtitle;
  final String? badge;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          color: selected
              ? AppColors.primary.withValues(alpha: 0.08)
              : Colors.transparent,
          border: Border.all(
            color: selected ? AppColors.primary : Colors.grey.shade400,
            width: selected ? 2 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
                if (badge != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.primary,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      badge!,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 9,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              price,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              style: const TextStyle(
                fontSize: 11,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
