import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/config/app_config.dart';
import '../../core/utils/payday_cycle.dart';
import '../../data/billing_service.dart';
import '../../data/finance_repository.dart';
import '../../domain/models/finance_models.dart';

final billingServiceProvider = Provider<BillingService>((ref) {
  return BillingService();
});

final financeRepositoryProvider = Provider<FinanceRepository>((ref) {
  if (AppConfig.isSupabaseConfigured) {
    return SupabaseFinanceRepository(Supabase.instance.client);
  }
  return DemoFinanceRepository();
});

class AppState {
  const AppState({
    required this.isLoading,
    required this.isSending,
    required this.isLiveMode,
    required this.profile,
    required this.wallets,
    required this.categories,
    required this.transactions,
    required this.messages,
    this.errorMessage,
  });

  final bool isLoading;
  final bool isSending;
  final bool isLiveMode;
  final UserProfileModel profile;
  final List<WalletModel> wallets;
  final List<CategoryModel> categories;
  final List<TransactionModel> transactions;
  final List<ChatMessageModel> messages;
  final String? errorMessage;

  factory AppState.initial(bool isLiveMode) {
    return AppState(
      isLoading: true,
      isSending: false,
      isLiveMode: isLiveMode,
      profile: const UserProfileModel(
        displayName: 'Teman Saku',
        persona: AiPersona.bestie,
        isPremium: false,
        monthlyBudgetTarget: 3000000,
        paydayDate: 25,
        monthlyInsightUsed: 0,
      ),
      wallets: const [],
      categories: const [],
      transactions: const [],
      messages: const [],
    );
  }

  AppState copyWith({
    bool? isLoading,
    bool? isSending,
    UserProfileModel? profile,
    List<WalletModel>? wallets,
    List<CategoryModel>? categories,
    List<TransactionModel>? transactions,
    List<ChatMessageModel>? messages,
    String? errorMessage,
    bool clearError = false,
  }) {
    return AppState(
      isLoading: isLoading ?? this.isLoading,
      isSending: isSending ?? this.isSending,
      isLiveMode: isLiveMode,
      profile: profile ?? this.profile,
      wallets: wallets ?? this.wallets,
      categories: categories ?? this.categories,
      transactions: transactions ?? this.transactions,
      messages: messages ?? this.messages,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }

  PaydayPeriod paydayPeriod({int cycleOffset = 0}) {
    return PaydayCycleCalculator.periodFor(
      reference: DateTime.now(),
      paydayDate: profile.paydayDate,
      cycleOffset: cycleOffset,
    );
  }

  List<TransactionModel> transactionsForPeriod(PaydayPeriod period) {
    return transactions.where((t) => period.contains(t.occurredAt)).toList();
  }

  MonthlySummaryModel summaryForPeriod(PaydayPeriod period) {
    final periodTx = transactionsForPeriod(period);

    double totalExpense = 0;
    double totalIncome = 0;
    final Map<String, List<TransactionModel>> grouped = {};

    for (final tx in periodTx) {
      if (tx.type == TransactionType.income) {
        totalIncome += tx.amount;
      } else {
        totalExpense += tx.amount;
        grouped.putIfAbsent(tx.categoryId, () => []).add(tx);
      }
    }

    final breakdown = grouped.entries.map((entry) {
      final first = entry.value.first;
      final sum = entry.value.fold<double>(0, (acc, t) => acc + t.amount);
      final share = totalExpense > 0 ? (sum / totalExpense) * 100 : 0.0;
      return CategoryBreakdownItem(
        categoryId: entry.key,
        name: first.categoryName,
        icon: first.categoryIcon,
        color: first.categoryColor,
        totalAmount: sum,
        txCount: entry.value.length,
        sharePercent: share,
      );
    }).toList()
      ..sort((a, b) => b.totalAmount.compareTo(a.totalAmount));

    return MonthlySummaryModel(
      totalExpense: totalExpense,
      totalIncome: totalIncome,
      monthlyBudgetTarget: profile.monthlyBudgetTarget,
      transactionCount: periodTx.length,
      breakdown: breakdown,
    );
  }

  MonthlySummaryModel get monthlySummary => summaryForPeriod(paydayPeriod());

  double walletBalance(WalletModel wallet) {
    final delta = transactions.where((t) => t.walletId == wallet.id).fold<double>(
          0,
          (sum, t) =>
              sum + (t.type == TransactionType.income ? t.amount : -t.amount),
        );
    return wallet.initialBalance + delta;
  }

  TransactionModel? findTransactionById(String id) {
    for (final tx in transactions) {
      if (tx.id == id) return tx;
    }
    return null;
  }
}

class AppNotifier extends Notifier<AppState> {
  @override
  AppState build() {
    final repo = ref.watch(financeRepositoryProvider);
    Future.microtask(_load);
    return AppState.initial(repo.isLiveMode);
  }

  FinanceRepository get _repo => ref.read(financeRepositoryProvider);

  Future<void> _load() async {
    try {
      final data = await _repo.loadInitialData();
      state = state.copyWith(
        isLoading: false,
        profile: data.profile,
        wallets: data.wallets,
        categories: data.categories,
        transactions: data.transactions,
        messages: data.messages,
        clearError: true,
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Gagal memuat data: $e',
      );
    }
  }

  Future<void> reload() => _load();

  Future<void> sendMessage(
    String rawText, {
    String? imageBase64,
    String? attachmentLabel,
  }) async {
    final text = rawText.trim();
    final hasImage = imageBase64 != null && imageBase64.isNotEmpty;
    if ((text.isEmpty && !hasImage) || state.isSending) return;

    final optimisticUserMsg = ChatMessageModel(
      id: 'temp-${DateTime.now().millisecondsSinceEpoch}',
      isUser: true,
      content: text.isEmpty ? 'Scan struk / screenshot QRIS' : text,
      createdAt: DateTime.now(),
      attachmentLabel: attachmentLabel,
    );

    state = state.copyWith(
      isSending: true,
      messages: [...state.messages, optimisticUserMsg],
      clearError: true,
    );

    try {
      final res = await _repo.sendChatMessage(
        text: text,
        profile: state.profile,
        categories: state.categories,
        wallets: state.wallets,
        currentSummary: state.monthlySummary,
        imageBase64: imageBase64,
        attachmentLabel: attachmentLabel,
      );

      final updatedMessages = [
        ...state.messages.where((m) => m.id != optimisticUserMsg.id),
        res.userMessage,
        res.assistantMessage,
      ];

      final updatedTransactions = [
        ...res.newTransactions,
        ...state.transactions,
      ];

      final usedInsight = res.assistantMessage.intent == 'ASK_INSIGHT'
          ? state.profile.monthlyInsightUsed + 1
          : state.profile.monthlyInsightUsed;
      final usedScan = hasImage
          ? state.profile.monthlyScanUsed + 1
          : state.profile.monthlyScanUsed;

      state = state.copyWith(
        isSending: false,
        messages: updatedMessages,
        transactions: updatedTransactions,
        profile: state.profile.copyWith(
          monthlyInsightUsed: usedInsight,
          monthlyScanUsed: usedScan,
        ),
      );
      await _persistDemoIfNeeded();
    } catch (e) {
      state = state.copyWith(
        isSending: false,
        errorMessage: 'Ups, AI lagi sibuk: $e',
      );
    }
  }

  Future<void> updateTransaction(TransactionModel updated) async {
    await _repo.updateTransaction(updated);
    final list = state.transactions
        .map((t) => t.id == updated.id ? updated : t)
        .toList();
    state = state.copyWith(transactions: list);
    await _persistDemoIfNeeded();
  }

  Future<void> deleteTransaction(String id) async {
    await _repo.deleteTransaction(id);
    final list = state.transactions.where((t) => t.id != id).toList();
    state = state.copyWith(transactions: list);
    await _persistDemoIfNeeded();
  }

  Future<void> changePersona(AiPersona persona) async {
    await _repo.updatePersona(persona);
    state = state.copyWith(
      profile: state.profile.copyWith(persona: persona),
    );
  }

  Future<void> changeBudgetTarget(double newTarget) async {
    if (newTarget <= 0) return;
    await _repo.updateBudgetTarget(newTarget);
    state = state.copyWith(
      profile: state.profile.copyWith(monthlyBudgetTarget: newTarget),
    );
  }

  Future<void> changePaydayDate(int newPayday) async {
    final clamped = newPayday.clamp(1, 28);
    await _repo.updatePaydayDate(clamped);
    state = state.copyWith(
      profile: state.profile.copyWith(paydayDate: clamped),
    );
  }

  Future<void> addWallet({
    required String name,
    required String type,
    required double initialBalance,
  }) async {
    final created = await _repo.addWallet(
      name: name,
      type: type,
      initialBalance: initialBalance,
    );
    state = state.copyWith(wallets: [...state.wallets, created]);
    await _persistDemoIfNeeded();
  }

  Future<void> transferBetweenWallets({
    required WalletModel fromWallet,
    required WalletModel toWallet,
    required double amount,
  }) async {
    if (amount <= 0 || fromWallet.id == toWallet.id) return;
    await _repo.transferBetweenWallets(
      fromWallet: fromWallet,
      toWallet: toWallet,
      amount: amount,
    );
    final updatedWallets = state.wallets.map((w) {
      if (w.id == fromWallet.id) {
        return w.copyWith(initialBalance: w.initialBalance - amount);
      }
      if (w.id == toWallet.id) {
        return w.copyWith(initialBalance: w.initialBalance + amount);
      }
      return w;
    }).toList();
    state = state.copyWith(wallets: updatedWallets);
    await _persistDemoIfNeeded();
  }

  Future<void> resetDemoData() async {
    await _repo.resetDemoData();
    await _load();
  }

  Future<void> _persistDemoIfNeeded() async {
    if (!state.isLiveMode) {
      await _repo.saveLocalSnapshot(
        wallets: state.wallets,
        transactions: state.transactions,
        messages: state.messages,
      );
    }
  }

  Future<void> completeOnboarding({
    required String displayName,
    required AiPersona persona,
    required int paydayDate,
    required double monthlyBudgetTarget,
  }) async {
    await _repo.completeOnboarding(
      displayName: displayName,
      persona: persona,
      paydayDate: paydayDate,
      monthlyBudgetTarget: monthlyBudgetTarget,
    );
    state = state.copyWith(
      profile: state.profile.copyWith(
        displayName: displayName,
        persona: persona,
        paydayDate: paydayDate,
        monthlyBudgetTarget: monthlyBudgetTarget,
        onboardingCompleted: true,
      ),
    );
  }

  void toggleDemoPremium() {
    state = state.copyWith(
      profile: state.profile.copyWith(isPremium: !state.profile.isPremium),
    );
  }

  void setPremiumStatus(bool isPremium) {
    state = state.copyWith(
      profile: state.profile.copyWith(isPremium: isPremium),
    );
  }
}

final appStateProvider = NotifierProvider<AppNotifier, AppState>(
  AppNotifier.new,
);
