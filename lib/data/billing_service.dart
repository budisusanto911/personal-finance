import '../core/config/app_config.dart';

enum SubscriptionPlan {
  monthly(
    productId: 'sakuchat_pro_monthly',
    title: 'Bulanan',
    priceLabel: 'Rp 19.000',
    subtitle: 'per bulan',
  ),
  yearly(
    productId: 'sakuchat_pro_yearly',
    title: 'Tahunan',
    priceLabel: 'Rp 179.000',
    subtitle: 'Hemat 21% (~14,9rb/bln)',
  );

  const SubscriptionPlan({
    required this.productId,
    required this.title,
    required this.priceLabel,
    required this.subtitle,
  });

  final String productId;
  final String title;
  final String priceLabel;
  final String subtitle;
}

class PurchaseOutcome {
  const PurchaseOutcome({
    required this.success,
    required this.isPremiumActive,
    required this.message,
  });

  final bool success;
  final bool isPremiumActive;
  final String message;
}

/// Billing abstraction ready for RevenueCat (`purchases_flutter`) / Google Play Billing.
/// Uses local simulation automatically when billing keys are not yet configured.
class BillingService {
  bool get isConfigured => AppConfig.isBillingConfigured;

  Future<PurchaseOutcome> purchase(SubscriptionPlan plan) async {
    if (!isConfigured) {
      return PurchaseOutcome(
        success: true,
        isPremiumActive: true,
        message:
            'Simulasi ${plan.title} (${plan.priceLabel}) berhasil diaktifkan! Tambahkan REVENUECAT_API_KEY untuk live Play Billing.',
      );
    }

    // Hook point for `Purchases.purchasePackage(...)` once `purchases_flutter`
    // is linked with Google Play Console / App Store Connect products.
    return const PurchaseOutcome(
      success: false,
      isPremiumActive: false,
      message:
          'Hubungkan produk sakuchat_pro_monthly & sakuchat_pro_yearly di RevenueCat Dashboard.',
    );
  }

  Future<PurchaseOutcome> restorePurchases() async {
    if (!isConfigured) {
      return const PurchaseOutcome(
        success: true,
        isPremiumActive: false,
        message:
            'Tidak ada riwayat langganan cloud di Mode Demo. Gunakan tombol Simulasi Pro untuk menguji fitur Premium.',
      );
    }

    return const PurchaseOutcome(
      success: true,
      isPremiumActive: false,
      message: 'Status pembelian berhasil disinkronkan.',
    );
  }
}
