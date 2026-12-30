import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';
import '../core/utils/rupiah_formatter.dart';
import '../domain/models/finance_models.dart';
import 'local_indonesian_parser.dart';

class InitialAppData {
  const InitialAppData({
    required this.profile,
    required this.wallets,
    required this.categories,
    required this.transactions,
    required this.messages,
  });

  final UserProfileModel profile;
  final List<WalletModel> wallets;
  final List<CategoryModel> categories;
  final List<TransactionModel> transactions;
  final List<ChatMessageModel> messages;
}

class SendMessageResponse {
  const SendMessageResponse({
    required this.userMessage,
    required this.assistantMessage,
    required this.newTransactions,
  });

  final ChatMessageModel userMessage;
  final ChatMessageModel assistantMessage;
  final List<TransactionModel> newTransactions;
}

abstract class FinanceRepository {
  bool get isLiveMode;

  Future<InitialAppData> loadInitialData();

  Future<SendMessageResponse> sendChatMessage({
    required String text,
    required UserProfileModel profile,
    required List<CategoryModel> categories,
    required List<WalletModel> wallets,
    required MonthlySummaryModel currentSummary,
    String? imageBase64,
    String? attachmentLabel,
  });

  Future<void> updateTransaction(TransactionModel updated);
  Future<void> deleteTransaction(String id);
  Future<void> updatePersona(AiPersona persona);
  Future<void> updateBudgetTarget(double target);
  Future<void> updatePaydayDate(int paydayDate);
  Future<void> completeOnboarding({
    required String displayName,
    required AiPersona persona,
    required int paydayDate,
    required double monthlyBudgetTarget,
  });
  Future<WalletModel> addWallet({
    required String name,
    required String type,
    required double initialBalance,
  });
  Future<void> transferBetweenWallets({
    required WalletModel fromWallet,
    required WalletModel toWallet,
    required double amount,
  });
  Future<void> saveLocalSnapshot({
    required List<WalletModel> wallets,
    required List<TransactionModel> transactions,
    required List<ChatMessageModel> messages,
  });
  Future<void> resetDemoData();
}

/// Live repository backed by Supabase Auth + PostgreSQL + NVIDIA NIM Edge Function.
class SupabaseFinanceRepository implements FinanceRepository {
  SupabaseFinanceRepository(this._client);

  final SupabaseClient _client;
  static const _uuid = Uuid();

  @override
  bool get isLiveMode => true;

  @override
  Future<InitialAppData> loadInitialData() async {
    final user = _client.auth.currentUser;
    if (user == null) {
      return DemoFinanceRepository().loadInitialData();
    }

    final results = await Future.wait([
      _client.from('profiles').select().eq('id', user.id).single(),
      _client.from('wallets').select().eq('user_id', user.id).order('is_default', ascending: false),
      _client.from('categories').select().eq('user_id', user.id),
      _client
          .from('transactions')
          .select('id, type, amount, merchant, note, occurred_at, category_id, wallet_id, categories(name, icon, color_hex), wallets(name)')
          .eq('user_id', user.id)
          .order('occurred_at', ascending: false)
          .limit(100),
      _client
          .from('chat_messages')
          .select()
          .eq('user_id', user.id)
          .order('created_at', ascending: true)
          .limit(60),
    ]);

    final profileJson = results[0] as Map<String, dynamic>;
    final walletsJson = results[1] as List<dynamic>;
    final categoriesJson = results[2] as List<dynamic>;
    final txJson = results[3] as List<dynamic>;
    final chatJson = results[4] as List<dynamic>;

    final profile = UserProfileModel(
      displayName: profileJson['display_name']?.toString() ?? 'Teman Saku',
      persona: AiPersona.fromId(profileJson['ai_persona']?.toString()),
      isPremium: profileJson['subscription_tier'] == 'premium',
      monthlyBudgetTarget:
          (profileJson['monthly_budget_target'] as num?)?.toDouble() ?? 3000000,
      paydayDate: (profileJson['payday_date'] as num?)?.toInt() ?? 1,
      monthlyInsightUsed:
          (profileJson['monthly_insight_quota_used'] as num?)?.toInt() ?? 0,
      monthlyScanUsed:
          (profileJson['monthly_scan_quota_used'] as num?)?.toInt() ?? 0,
      onboardingCompleted: profileJson['onboarding_completed'] == true,
    );

    final wallets = walletsJson
        .map((e) => WalletModel.fromJson(e as Map<String, dynamic>))
        .toList();
    final categories = categoriesJson
        .map((e) => CategoryModel.fromJson(e as Map<String, dynamic>))
        .toList();
    final transactions = txJson
        .map((e) => TransactionModel.fromSupabaseJson(e as Map<String, dynamic>))
        .toList();

    final messages = chatJson.map((e) {
      final map = e as Map<String, dynamic>;
      final meta = map['metadata'] as Map<String, dynamic>? ?? {};
      final linked = (meta['transactions'] as List<dynamic>? ?? [])
          .map((t) => (t as Map<String, dynamic>)['id']?.toString() ?? '')
          .where((id) => id.isNotEmpty)
          .toList();
      return ChatMessageModel(
        id: map['id']?.toString() ?? _uuid.v4(),
        isUser: map['role'] == 'user',
        content: map['content']?.toString() ?? '',
        intent: map['intent']?.toString(),
        createdAt: DateTime.tryParse(map['created_at']?.toString() ?? '') ??
            DateTime.now(),
        linkedTransactionIds: linked,
      );
    }).toList();

    return InitialAppData(
      profile: profile,
      wallets: wallets,
      categories: categories,
      transactions: transactions,
      messages: messages,
    );
  }

  @override
  Future<SendMessageResponse> sendChatMessage({
    required String text,
    required UserProfileModel profile,
    required List<CategoryModel> categories,
    required List<WalletModel> wallets,
    required MonthlySummaryModel currentSummary,
    String? imageBase64,
    String? attachmentLabel,
  }) async {
    final userMsg = ChatMessageModel(
      id: _uuid.v4(),
      isUser: true,
      content: text.isEmpty ? 'Tolong catat dari struk/screenshot ini' : text,
      createdAt: DateTime.now(),
      attachmentLabel: attachmentLabel,
    );

    final payload = <String, dynamic>{'message': text};
    if (imageBase64 != null && imageBase64.isNotEmpty) {
      payload['image_base64'] = imageBase64;
    }

    final response = await _client.functions.invoke(
      'ai-chat',
      body: payload,
    );

    final data = response.data as Map<String, dynamic>;
    final aiMsgJson = data['message'] as Map<String, dynamic>?;
    final createdJson = data['transactions'] as List<dynamic>? ?? [];

    final newTransactions = createdJson
        .map((e) => TransactionModel.fromSupabaseJson(e as Map<String, dynamic>))
        .toList();

    final assistantMsg = ChatMessageModel(
      id: aiMsgJson?['id']?.toString() ?? _uuid.v4(),
      isUser: false,
      content: aiMsgJson?['content']?.toString() ??
          'Siap, catatanmu sudah diproses!',
      intent: data['intent']?.toString(),
      createdAt: DateTime.now(),
      linkedTransactionIds: newTransactions.map((t) => t.id).toList(),
    );

    return SendMessageResponse(
      userMessage: userMsg,
      assistantMessage: assistantMsg,
      newTransactions: newTransactions,
    );
  }

  @override
  Future<void> updateTransaction(TransactionModel updated) async {
    await _client.from('transactions').update({
      'type': updated.type == TransactionType.income ? 'income' : 'expense',
      'amount': updated.amount,
      'merchant': updated.merchant,
      'note': updated.note,
      'category_id': updated.categoryId,
      'wallet_id': updated.walletId,
      'updated_at': DateTime.now().toIso8601String(),
    }).eq('id', updated.id);
  }

  @override
  Future<void> deleteTransaction(String id) async {
    await _client.from('transactions').delete().eq('id', id);
  }

  @override
  Future<void> updatePersona(AiPersona persona) async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) return;
    await _client
        .from('profiles')
        .update({'ai_persona': persona.id}).eq('id', userId);
  }

  @override
  Future<void> updateBudgetTarget(double target) async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) return;
    await _client
        .from('profiles')
        .update({'monthly_budget_target': target}).eq('id', userId);
  }

  @override
  Future<void> updatePaydayDate(int paydayDate) async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) return;
    await _client
        .from('profiles')
        .update({'payday_date': paydayDate.clamp(1, 28)}).eq('id', userId);
  }

  @override
  Future<void> completeOnboarding({
    required String displayName,
    required AiPersona persona,
    required int paydayDate,
    required double monthlyBudgetTarget,
  }) async {
    final userId = _client.auth.currentUser?.id;
    if (userId != null) {
      await _client.from('profiles').update({
        'display_name': displayName,
        'ai_persona': persona.id,
        'payday_date': paydayDate,
        'monthly_budget_target': monthlyBudgetTarget,
        'onboarding_completed': true,
      }).eq('id', userId);
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('sakuchat_onboarding_done', true);
  }

  @override
  Future<WalletModel> addWallet({
    required String name,
    required String type,
    required double initialBalance,
  }) async {
    final userId = _client.auth.currentUser!.id;
    final row = await _client
        .from('wallets')
        .insert({
          'user_id': userId,
          'name': name,
          'type': type,
          'initial_balance': initialBalance,
        })
        .select()
        .single();
    return WalletModel.fromJson(row);
  }

  @override
  Future<void> transferBetweenWallets({
    required WalletModel fromWallet,
    required WalletModel toWallet,
    required double amount,
  }) async {
    await Future.wait([
      _client
          .from('wallets')
          .update({'initial_balance': fromWallet.initialBalance - amount})
          .eq('id', fromWallet.id),
      _client
          .from('wallets')
          .update({'initial_balance': toWallet.initialBalance + amount})
          .eq('id', toWallet.id),
    ]);
  }

  @override
  Future<void> saveLocalSnapshot({
    required List<WalletModel> wallets,
    required List<TransactionModel> transactions,
    required List<ChatMessageModel> messages,
  }) async {}

  @override
  Future<void> resetDemoData() async {}
}

/// Interactive Demo Repository so the app works immediately out-of-the-box
/// before configuring Supabase & NVIDIA NIM secrets.
class DemoFinanceRepository implements FinanceRepository {
  static const _uuid = Uuid();

  @override
  bool get isLiveMode => false;

  @override
  Future<InitialAppData> loadInitialData() async {
    const wallets = [
      WalletModel(
        id: 'w-bca',
        name: 'BCA',
        type: 'bank',
        initialBalance: 4500000,
        isDefault: true,
      ),
      WalletModel(
        id: 'w-qris',
        name: 'QRIS / E-Wallet',
        type: 'ewallet',
        initialBalance: 850000,
      ),
      WalletModel(
        id: 'w-cash',
        name: 'Cash',
        type: 'cash',
        initialBalance: 250000,
      ),
    ];

    const categories = [
      CategoryModel(id: 'c-makan', name: 'Makan & Minum', icon: '🍜', type: TransactionType.expense, colorHex: '#F97316'),
      CategoryModel(id: 'c-ngopi', name: 'Ngopi & Jajan', icon: '☕', type: TransactionType.expense, colorHex: '#A855F7'),
      CategoryModel(id: 'c-trans', name: 'Transportasi', icon: '🛵', type: TransactionType.expense, colorHex: '#3B82F6'),
      CategoryModel(id: 'c-belanja', name: 'Belanja', icon: '🛍️', type: TransactionType.expense, colorHex: '#EC4899'),
      CategoryModel(id: 'c-tagihan', name: 'Tagihan & Langganan', icon: '⚡', type: TransactionType.expense, colorHex: '#EAB308'),
      CategoryModel(id: 'c-hiburan', name: 'Hiburan & Nongkrong', icon: '🎬', type: TransactionType.expense, colorHex: '#14B8A6'),
      CategoryModel(id: 'c-sehat', name: 'Kesehatan', icon: '💊', type: TransactionType.expense, colorHex: '#EF4444'),
      CategoryModel(id: 'c-lain', name: 'Lainnya', icon: '📦', type: TransactionType.expense, colorHex: '#64748B'),
      CategoryModel(id: 'c-gaji', name: 'Gaji', icon: '💼', type: TransactionType.income, colorHex: '#10B981'),
      CategoryModel(id: 'c-bonus', name: 'Freelance / Bonus', icon: '✨', type: TransactionType.income, colorHex: '#06B6D4'),
    ];

    final now = DateTime.now();
    final seedTx = [
      TransactionModel(
        id: 'tx-1',
        type: TransactionType.expense,
        amount: 28000,
        merchant: 'Kopi Kenangan',
        note: 'Es kopi susu mantap',
        categoryId: 'c-ngopi',
        categoryName: 'Ngopi & Jajan',
        categoryIcon: '☕',
        categoryColorHex: '#A855F7',
        walletId: 'w-qris',
        walletName: 'QRIS / E-Wallet',
        occurredAt: now.subtract(const Duration(hours: 3)),
      ),
      TransactionModel(
        id: 'tx-2',
        type: TransactionType.expense,
        amount: 42000,
        merchant: 'Makan Siang Padang',
        note: 'Nasi rendang + es teh',
        categoryId: 'c-makan',
        categoryName: 'Makan & Minum',
        categoryIcon: '🍜',
        categoryColorHex: '#F97316',
        walletId: 'w-qris',
        walletName: 'QRIS / E-Wallet',
        occurredAt: now.subtract(const Duration(hours: 5)),
      ),
      TransactionModel(
        id: 'tx-3',
        type: TransactionType.expense,
        amount: 35000,
        merchant: 'Bensin Pertamax',
        note: 'Isi motor full tank',
        categoryId: 'c-trans',
        categoryName: 'Transportasi',
        categoryIcon: '🛵',
        categoryColorHex: '#3B82F6',
        walletId: 'w-cash',
        walletName: 'Cash',
        occurredAt: now.subtract(const Duration(days: 1)),
      ),
      TransactionModel(
        id: 'tx-4',
        type: TransactionType.expense,
        amount: 165000,
        merchant: 'Spotify & Netflix',
        note: 'Langganan bulanan',
        categoryId: 'c-tagihan',
        categoryName: 'Tagihan & Langganan',
        categoryIcon: '⚡',
        categoryColorHex: '#EAB308',
        walletId: 'w-bca',
        walletName: 'BCA',
        occurredAt: now.subtract(const Duration(days: 2)),
      ),
      TransactionModel(
        id: 'tx-5',
        type: TransactionType.expense,
        amount: 245000,
        merchant: 'Nongkrong & Bioskop',
        note: 'Weekend sama temen kantor',
        categoryId: 'c-hiburan',
        categoryName: 'Hiburan & Nongkrong',
        categoryIcon: '🎬',
        categoryColorHex: '#14B8A6',
        walletId: 'w-bca',
        walletName: 'BCA',
        occurredAt: now.subtract(const Duration(days: 3)),
      ),
      TransactionModel(
        id: 'tx-6',
        type: TransactionType.income,
        amount: 6500000,
        merchant: 'Gaji Bulanan',
        note: 'Payroll kantor',
        categoryId: 'c-gaji',
        categoryName: 'Gaji',
        categoryIcon: '💼',
        categoryColorHex: '#10B981',
        walletId: 'w-bca',
        walletName: 'BCA',
        occurredAt: now.subtract(const Duration(days: 5)),
      ),
    ];

    final seedMessages = [
      ChatMessageModel(
        id: 'msg-welcome',
        isUser: false,
        intent: 'SMALL_TALK',
        content:
            'Halo! Gue SakuChat, teman ngobrol soal keuanganmu. Cukup ketik santai kayak "beli kopi 28rb, parkir 3rb qris" atau tanya "aman nggak beli sepatu 500rb?" ya!',
        createdAt: now.subtract(const Duration(hours: 6)),
      ),
      ChatMessageModel(
        id: 'msg-sample-user',
        isUser: true,
        content: 'Tadi jajan kopi kenangan 28rb sama makan padang 42rb pake QRIS',
        createdAt: now.subtract(const Duration(hours: 3, minutes: 1)),
      ),
      ChatMessageModel(
        id: 'msg-sample-ai',
        isUser: false,
        intent: 'LOG_TRANSACTION',
        content:
            'Beres! 2 transaksi (Rp 70.000) udah langsung gue pecah & rapiin. Tap kartunya kalau mau koreksi kategori ya.',
        createdAt: now.subtract(const Duration(hours: 3)),
        linkedTransactionIds: const ['tx-1', 'tx-2'],
      ),
    ];

    final prefs = await SharedPreferences.getInstance();
    final onboardingDone = prefs.getBool('sakuchat_onboarding_done') ?? false;
    final savedName = prefs.getString('sakuchat_display_name') ?? 'Budi';
    final savedPersona = AiPersona.fromId(prefs.getString('sakuchat_persona'));
    final savedPayday = prefs.getInt('sakuchat_payday') ?? 25;
    final savedBudget = prefs.getDouble('sakuchat_budget') ?? 3000000;

    List<WalletModel> loadedWallets = wallets;
    List<TransactionModel> loadedTx = seedTx;
    List<ChatMessageModel> loadedMessages = seedMessages;

    try {
      final rawWallets = prefs.getString('sakuchat_demo_wallets');
      if (rawWallets != null) {
        loadedWallets = (jsonDecode(rawWallets) as List<dynamic>)
            .map((e) => WalletModel.fromJson(e as Map<String, dynamic>))
            .toList();
      }
      final rawTx = prefs.getString('sakuchat_demo_transactions');
      if (rawTx != null) {
        loadedTx = (jsonDecode(rawTx) as List<dynamic>)
            .map((e) => TransactionModel.fromLocalJson(e as Map<String, dynamic>))
            .toList();
      }
      final rawMsgs = prefs.getString('sakuchat_demo_messages');
      if (rawMsgs != null) {
        loadedMessages = (jsonDecode(rawMsgs) as List<dynamic>)
            .map((e) => ChatMessageModel.fromJson(e as Map<String, dynamic>))
            .toList();
      }
    } catch (_) {
      // Fallback safely to seed data if cached JSON was corrupted
    }

    return InitialAppData(
      profile: UserProfileModel(
        displayName: savedName,
        persona: savedPersona,
        isPremium: false,
        monthlyBudgetTarget: savedBudget,
        paydayDate: savedPayday,
        monthlyInsightUsed: 2,
        monthlyScanUsed: 0,
        onboardingCompleted: onboardingDone,
      ),
      wallets: loadedWallets,
      categories: categories,
      transactions: loadedTx,
      messages: loadedMessages,
    );
  }

  @override
  Future<SendMessageResponse> sendChatMessage({
    required String text,
    required UserProfileModel profile,
    required List<CategoryModel> categories,
    required List<WalletModel> wallets,
    required MonthlySummaryModel currentSummary,
    String? imageBase64,
    String? attachmentLabel,
  }) async {
    // Brief realistic typing delay
    await Future<void>.delayed(
      Duration(milliseconds: imageBase64 != null ? 950 : 550),
    );

    final userMsg = ChatMessageModel(
      id: _uuid.v4(),
      isUser: true,
      content: text.isEmpty ? 'Scan struk / screenshot QRIS' : text,
      createdAt: DateTime.now(),
      attachmentLabel: attachmentLabel,
    );

    // Demo multimodal receipt/QRIS scanner simulation
    if (imageBase64 != null && imageBase64.isNotEmpty) {
      final cat = categories.firstWhere(
        (c) => c.name == 'Belanja',
        orElse: () => categories.first,
      );
      final wallet = wallets.firstWhere(
        (w) => w.type == 'ewallet',
        orElse: () => wallets.first,
      );
      const demoAmount = 54500.0;
      final scannedTx = TransactionModel(
        id: _uuid.v4(),
        type: TransactionType.expense,
        amount: demoAmount,
        merchant: 'Indomaret / QRIS Merchant',
        note: 'Hasil scan struk (Mode Demo — tap untuk edit)',
        categoryId: cat.id,
        categoryName: cat.name,
        categoryIcon: cat.icon,
        categoryColorHex: cat.colorHex,
        walletId: wallet.id,
        walletName: wallet.name,
        occurredAt: DateTime.now(),
      );

      final remainingAfter = currentSummary.remainingBudget - demoAmount;
      final replyText = switch (profile.persona) {
        AiPersona.roasting =>
          'Struk terbaca! Total ${RupiahFormatter.format(demoAmount)} masuk kategori ${cat.name}. Sisa budget tinggal ${RupiahFormatter.format(remainingAfter)}, jangan kalap belanja cemilan ya! (Mode Demo)',
        AiPersona.coach =>
          'Ekstraksi struk selesai: ${RupiahFormatter.format(demoAmount)} (${cat.name} via ${wallet.name}). Sisa budget bulanan: ${RupiahFormatter.format(remainingAfter)}. Tap kartu di bawah untuk verifikasi.',
        AiPersona.bestie =>
          'Mantap, struknya udah kebaca! ${RupiahFormatter.format(demoAmount)} langsung masuk ke ${cat.name}. Kalau ada nominal yang perlu diubah tinggal tap kartunya ya!',
      };

      return SendMessageResponse(
        userMessage: userMsg,
        assistantMessage: ChatMessageModel(
          id: _uuid.v4(),
          isUser: false,
          content: replyText,
          intent: 'LOG_TRANSACTION',
          createdAt: DateTime.now(),
          linkedTransactionIds: [scannedTx.id],
        ),
        newTransactions: [scannedTx],
      );
    }

    final parsed = LocalIndonesianParser.process(
      input: text,
      persona: profile.persona,
      categories: categories,
      wallets: wallets,
      summary: currentSummary,
    );

    final assistantMsg = ChatMessageModel(
      id: _uuid.v4(),
      isUser: false,
      content: parsed.reply,
      intent: parsed.intent,
      createdAt: DateTime.now(),
      linkedTransactionIds: parsed.createdTransactions.map((t) => t.id).toList(),
    );

    return SendMessageResponse(
      userMessage: userMsg,
      assistantMessage: assistantMsg,
      newTransactions: parsed.createdTransactions,
    );
  }

  @override
  Future<void> updateTransaction(TransactionModel updated) async {}

  @override
  Future<void> deleteTransaction(String id) async {}

  @override
  Future<void> updatePersona(AiPersona persona) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('sakuchat_persona', persona.id);
  }

  @override
  Future<void> updateBudgetTarget(double target) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('sakuchat_budget', target);
  }

  @override
  Future<void> updatePaydayDate(int paydayDate) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('sakuchat_payday', paydayDate.clamp(1, 28));
  }

  @override
  Future<void> completeOnboarding({
    required String displayName,
    required AiPersona persona,
    required int paydayDate,
    required double monthlyBudgetTarget,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('sakuchat_onboarding_done', true);
    await prefs.setString('sakuchat_display_name', displayName);
    await prefs.setString('sakuchat_persona', persona.id);
    await prefs.setInt('sakuchat_payday', paydayDate);
    await prefs.setDouble('sakuchat_budget', monthlyBudgetTarget);
  }

  @override
  Future<WalletModel> addWallet({
    required String name,
    required String type,
    required double initialBalance,
  }) async {
    return WalletModel(
      id: _uuid.v4(),
      name: name,
      type: type,
      initialBalance: initialBalance,
    );
  }

  @override
  Future<void> transferBetweenWallets({
    required WalletModel fromWallet,
    required WalletModel toWallet,
    required double amount,
  }) async {}

  @override
  Future<void> saveLocalSnapshot({
    required List<WalletModel> wallets,
    required List<TransactionModel> transactions,
    required List<ChatMessageModel> messages,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      'sakuchat_demo_wallets',
      jsonEncode(wallets.map((w) => w.toJson()).toList()),
    );
    await prefs.setString(
      'sakuchat_demo_transactions',
      jsonEncode(transactions.map((t) => t.toLocalJson()).toList()),
    );
    await prefs.setString(
      'sakuchat_demo_messages',
      jsonEncode(messages.map((m) => m.toJson()).toList()),
    );
  }

  @override
  Future<void> resetDemoData() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('sakuchat_demo_wallets');
    await prefs.remove('sakuchat_demo_transactions');
    await prefs.remove('sakuchat_demo_messages');
  }
}
