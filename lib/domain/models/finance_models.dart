import 'package:flutter/material.dart';

enum AiPersona {
  bestie(
    id: 'bestie',
    label: 'Bestie Suportif',
    emoji: '🫶',
    tagline: 'Santai, hangat, dan nggak menghakimi',
    sampleQuote:
        'Oke dicatet ya kopi 28rb! Masih aman kok, jajan minggu ini masih di jalur hijau.',
    isPremium: false,
  ),
  coach(
    id: 'coach',
    label: 'Coach Realistis',
    emoji: '📊',
    tagline: 'Tegas, berbasis angka, fokus target nabung',
    sampleQuote:
        'Kopi ke-4 minggu ini (Rp 118rb). Rem sedikit di kategori Jajan biar target tabungan aman.',
    isPremium: true,
  ),
  roasting(
    id: 'roasting',
    label: 'Mode Roasting',
    emoji: '🔥',
    tagline: 'Sarkas kocak ala emak-emak hemat (shareable!)',
    sampleQuote:
        'Kopi 35rb lagi? Gaji baru lewat seminggu, dompet udah minta napas buatan nih.',
    isPremium: true,
  );

  const AiPersona({
    required this.id,
    required this.label,
    required this.emoji,
    required this.tagline,
    required this.sampleQuote,
    required this.isPremium,
  });

  final String id;
  final String label;
  final String emoji;
  final String tagline;
  final String sampleQuote;
  final bool isPremium;

  static AiPersona fromId(String? id) {
    return AiPersona.values.firstWhere(
      (p) => p.id == id,
      orElse: () => AiPersona.bestie,
    );
  }
}

enum TransactionType { expense, income }

class CategoryModel {
  const CategoryModel({
    required this.id,
    required this.name,
    required this.icon,
    required this.type,
    required this.colorHex,
  });

  final String id;
  final String name;
  final String icon;
  final TransactionType type;
  final String colorHex;

  Color get color {
    final cleaned = colorHex.replaceAll('#', '');
    final value = int.tryParse('FF$cleaned', radix: 16) ?? 0xFF6366F1;
    return Color(value);
  }

  factory CategoryModel.fromJson(Map<String, dynamic> json) {
    return CategoryModel(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? 'Lainnya',
      icon: json['icon']?.toString() ?? '📦',
      type: json['type'] == 'income'
          ? TransactionType.income
          : TransactionType.expense,
      colorHex: json['color_hex']?.toString() ?? '#64748B',
    );
  }
}

class WalletModel {
  const WalletModel({
    required this.id,
    required this.name,
    required this.type,
    required this.initialBalance,
    this.isDefault = false,
  });

  final String id;
  final String name;
  final String type;
  final double initialBalance;
  final bool isDefault;

  factory WalletModel.fromJson(Map<String, dynamic> json) {
    return WalletModel(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? 'BCA',
      type: json['type']?.toString() ?? 'bank',
      initialBalance: (json['initial_balance'] as num?)?.toDouble() ?? 0,
      isDefault: json['is_default'] == true,
    );
  }

  WalletModel copyWith({
    String? name,
    String? type,
    double? initialBalance,
    bool? isDefault,
  }) {
    return WalletModel(
      id: id,
      name: name ?? this.name,
      type: type ?? this.type,
      initialBalance: initialBalance ?? this.initialBalance,
      isDefault: isDefault ?? this.isDefault,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'type': type,
        'initial_balance': initialBalance,
        'is_default': isDefault,
      };
}

class TransactionModel {
  const TransactionModel({
    required this.id,
    required this.type,
    required this.amount,
    required this.merchant,
    required this.note,
    required this.categoryId,
    required this.categoryName,
    required this.categoryIcon,
    required this.categoryColorHex,
    required this.walletId,
    required this.walletName,
    required this.occurredAt,
  });

  final String id;
  final TransactionType type;
  final double amount;
  final String merchant;
  final String note;
  final String categoryId;
  final String categoryName;
  final String categoryIcon;
  final String categoryColorHex;
  final String walletId;
  final String walletName;
  final DateTime occurredAt;

  Color get categoryColor {
    final cleaned = categoryColorHex.replaceAll('#', '');
    final value = int.tryParse('FF$cleaned', radix: 16) ?? 0xFF6366F1;
    return Color(value);
  }

  TransactionModel copyWith({
    TransactionType? type,
    double? amount,
    String? merchant,
    String? note,
    String? categoryId,
    String? categoryName,
    String? categoryIcon,
    String? categoryColorHex,
    String? walletId,
    String? walletName,
    DateTime? occurredAt,
  }) {
    return TransactionModel(
      id: id,
      type: type ?? this.type,
      amount: amount ?? this.amount,
      merchant: merchant ?? this.merchant,
      note: note ?? this.note,
      categoryId: categoryId ?? this.categoryId,
      categoryName: categoryName ?? this.categoryName,
      categoryIcon: categoryIcon ?? this.categoryIcon,
      categoryColorHex: categoryColorHex ?? this.categoryColorHex,
      walletId: walletId ?? this.walletId,
      walletName: walletName ?? this.walletName,
      occurredAt: occurredAt ?? this.occurredAt,
    );
  }

  factory TransactionModel.fromSupabaseJson(Map<String, dynamic> json) {
    final cat = json['categories'] as Map<String, dynamic>?;
    final wallet = json['wallets'] as Map<String, dynamic>?;
    return TransactionModel(
      id: json['id']?.toString() ?? '',
      type: json['type'] == 'income'
          ? TransactionType.income
          : TransactionType.expense,
      amount: (json['amount'] as num?)?.toDouble() ?? 0,
      merchant: json['merchant']?.toString() ?? '',
      note: json['note']?.toString() ?? '',
      categoryId: json['category_id']?.toString() ?? '',
      categoryName: cat?['name']?.toString() ?? 'Lainnya',
      categoryIcon: cat?['icon']?.toString() ?? '📦',
      categoryColorHex: cat?['color_hex']?.toString() ?? '#64748B',
      walletId: json['wallet_id']?.toString() ?? '',
      walletName: wallet?['name']?.toString() ?? 'BCA',
      occurredAt: DateTime.tryParse(json['occurred_at']?.toString() ?? '') ??
          DateTime.now(),
    );
  }

  Map<String, dynamic> toLocalJson() => {
        'id': id,
        'type': type == TransactionType.income ? 'income' : 'expense',
        'amount': amount,
        'merchant': merchant,
        'note': note,
        'category_id': categoryId,
        'category_name': categoryName,
        'category_icon': categoryIcon,
        'category_color_hex': categoryColorHex,
        'wallet_id': walletId,
        'wallet_name': walletName,
        'occurred_at': occurredAt.toIso8601String(),
      };

  factory TransactionModel.fromLocalJson(Map<String, dynamic> json) {
    return TransactionModel(
      id: json['id']?.toString() ?? '',
      type: json['type'] == 'income'
          ? TransactionType.income
          : TransactionType.expense,
      amount: (json['amount'] as num?)?.toDouble() ?? 0,
      merchant: json['merchant']?.toString() ?? '',
      note: json['note']?.toString() ?? '',
      categoryId: json['category_id']?.toString() ?? '',
      categoryName: json['category_name']?.toString() ?? 'Lainnya',
      categoryIcon: json['category_icon']?.toString() ?? '📦',
      categoryColorHex: json['category_color_hex']?.toString() ?? '#64748B',
      walletId: json['wallet_id']?.toString() ?? '',
      walletName: json['wallet_name']?.toString() ?? 'BCA',
      occurredAt: DateTime.tryParse(json['occurred_at']?.toString() ?? '') ??
          DateTime.now(),
    );
  }
}

class ChatMessageModel {
  const ChatMessageModel({
    required this.id,
    required this.isUser,
    required this.content,
    required this.createdAt,
    this.intent,
    this.linkedTransactionIds = const [],
    this.attachmentLabel,
  });

  final String id;
  final bool isUser;
  final String content;
  final DateTime createdAt;
  final String? intent;
  final List<String> linkedTransactionIds;
  final String? attachmentLabel;

  Map<String, dynamic> toJson() => {
        'id': id,
        'is_user': isUser,
        'content': content,
        'created_at': createdAt.toIso8601String(),
        'intent': intent,
        'linked_transaction_ids': linkedTransactionIds,
        'attachment_label': attachmentLabel,
      };

  factory ChatMessageModel.fromJson(Map<String, dynamic> json) {
    return ChatMessageModel(
      id: json['id']?.toString() ?? '',
      isUser: json['is_user'] == true,
      content: json['content']?.toString() ?? '',
      createdAt: DateTime.tryParse(json['created_at']?.toString() ?? '') ??
          DateTime.now(),
      intent: json['intent']?.toString(),
      linkedTransactionIds: (json['linked_transaction_ids'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toList(),
      attachmentLabel: json['attachment_label']?.toString(),
    );
  }
}

class UserProfileModel {
  const UserProfileModel({
    required this.displayName,
    required this.persona,
    required this.isPremium,
    required this.monthlyBudgetTarget,
    required this.paydayDate,
    required this.monthlyInsightUsed,
    this.monthlyScanUsed = 0,
    this.onboardingCompleted = false,
  });

  final String displayName;
  final AiPersona persona;
  final bool isPremium;
  final double monthlyBudgetTarget;
  final int paydayDate;
  final int monthlyInsightUsed;
  final int monthlyScanUsed;
  final bool onboardingCompleted;

  static const int freeInsightLimit = 10;
  static const int freeScanLimit = 3;

  bool get canScanReceipt => isPremium || monthlyScanUsed < freeScanLimit;

  UserProfileModel copyWith({
    String? displayName,
    AiPersona? persona,
    bool? isPremium,
    double? monthlyBudgetTarget,
    int? paydayDate,
    int? monthlyInsightUsed,
    int? monthlyScanUsed,
    bool? onboardingCompleted,
  }) {
    return UserProfileModel(
      displayName: displayName ?? this.displayName,
      persona: persona ?? this.persona,
      isPremium: isPremium ?? this.isPremium,
      monthlyBudgetTarget: monthlyBudgetTarget ?? this.monthlyBudgetTarget,
      paydayDate: paydayDate ?? this.paydayDate,
      monthlyInsightUsed: monthlyInsightUsed ?? this.monthlyInsightUsed,
      monthlyScanUsed: monthlyScanUsed ?? this.monthlyScanUsed,
      onboardingCompleted: onboardingCompleted ?? this.onboardingCompleted,
    );
  }
}

class CategoryBreakdownItem {
  const CategoryBreakdownItem({
    required this.categoryId,
    required this.name,
    required this.icon,
    required this.color,
    required this.totalAmount,
    required this.txCount,
    required this.sharePercent,
  });

  final String categoryId;
  final String name;
  final String icon;
  final Color color;
  final double totalAmount;
  final int txCount;
  final double sharePercent;
}

class MonthlySummaryModel {
  const MonthlySummaryModel({
    required this.totalExpense,
    required this.totalIncome,
    required this.monthlyBudgetTarget,
    required this.transactionCount,
    required this.breakdown,
  });

  final double totalExpense;
  final double totalIncome;
  final double monthlyBudgetTarget;
  final int transactionCount;
  final List<CategoryBreakdownItem> breakdown;

  double get netCashflow => totalIncome - totalExpense;
  double get remainingBudget => monthlyBudgetTarget - totalExpense;
  double get budgetUsedRatio =>
      monthlyBudgetTarget > 0 ? (totalExpense / monthlyBudgetTarget) : 0;
}
