import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:speech_to_text/speech_to_text.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/rupiah_formatter.dart';
import '../../domain/models/finance_models.dart';
import '../providers/app_providers.dart';
import '../widgets/edit_transaction_sheet.dart';
import '../widgets/premium_paywall_sheet.dart';

class ChatScreen extends ConsumerStatefulWidget {
  const ChatScreen({super.key});

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final _inputCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  final _imagePicker = ImagePicker();
  final _speech = SpeechToText();

  bool _isListening = false;
  bool _speechAvailable = false;

  static const _quickPrompts = [
    'Kopi 28rb, parkir 3rb qris',
    'Bulan ini paling boros di mana?',
    'Aman nggak beli sepatu 500rb?',
    'Makan siang 35rb cash',
  ];

  @override
  void dispose() {
    _speech.stop();
    _inputCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollCtrl.hasClients) return;
      _scrollCtrl.animateTo(
        _scrollCtrl.position.maxScrollExtent + 140,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOut,
      );
    });
  }

  Future<void> _handleSend([String? preset]) async {
    if (_isListening) {
      await _speech.stop();
      setState(() => _isListening = false);
    }

    final text = (preset ?? _inputCtrl.text).trim();
    if (text.isEmpty) return;
    _inputCtrl.clear();
    _scrollToBottom();
    await ref.read(appStateProvider.notifier).sendMessage(text);
    _scrollToBottom();
  }

  Future<void> _toggleVoiceInput() async {
    if (_isListening) {
      await _speech.stop();
      setState(() => _isListening = false);
      return;
    }

    try {
      if (!_speechAvailable) {
        _speechAvailable = await _speech.initialize(
          onStatus: (status) {
            if (status == 'done' || status == 'notListening') {
              if (mounted) setState(() => _isListening = false);
            }
          },
          onError: (_) {
            if (mounted) setState(() => _isListening = false);
          },
        );
      }

      if (!_speechAvailable) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Fitur suara belum tersedia atau izin mikrofon belum aktif di perangkat ini.',
            ),
          ),
        );
        return;
      }

      setState(() => _isListening = true);
      await _speech.listen(
        localeId: 'id_ID',
        onResult: (result) {
          if (!mounted) return;
          setState(() {
            _inputCtrl.text = result.recognizedWords;
            _inputCtrl.selection = TextSelection.fromPosition(
              TextPosition(offset: _inputCtrl.text.length),
            );
          });
        },
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isListening = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal memulai suara: $e')),
      );
    }
  }

  Future<void> _openReceiptScanner() async {
    final profile = ref.read(appStateProvider).profile;
    if (!profile.canScanReceipt) {
      await PremiumPaywallSheet.show(
        context,
        triggerReason:
            'Kuota gratis 3x scan struk/QRIS bulan ini sudah habis!',
      );
      return;
    }

    final source = await showModalBottomSheet<ImageSource>(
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
                'Scan Struk / Screenshot QRIS',
                style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
              const SizedBox(height: 4),
              Text(
                profile.isPremium
                    ? 'Unlimited (SakuChat Premium)'
                    : 'Sisa kuota gratis bulan ini: ${UserProfileModel.freeScanLimit - profile.monthlyScanUsed}/${UserProfileModel.freeScanLimit}',
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 12),
              ListTile(
                leading: const CircleAvatar(
                  child: Icon(Icons.camera_alt_rounded),
                ),
                title: const Text('Foto Struk Belanja'),
                subtitle: const Text('Ambil langsung pakai kamera'),
                onTap: () => Navigator.pop(ctx, ImageSource.camera),
              ),
              ListTile(
                leading: const CircleAvatar(
                  child: Icon(Icons.photo_library_rounded),
                ),
                title: const Text('Pilih Screenshot QRIS / Transfer'),
                subtitle: const Text('Ambil dari galeri HP'),
                onTap: () => Navigator.pop(ctx, ImageSource.gallery),
              ),
            ],
          ),
        ),
      ),
    );

    if (source == null) return;

    try {
      final picked = await _imagePicker.pickImage(
        source: source,
        maxWidth: 1280,
        imageQuality: 80,
      );
      if (picked == null) return;

      final bytes = await picked.readAsBytes();
      final base64Str = base64Encode(bytes);
      final caption = _inputCtrl.text.trim();
      _inputCtrl.clear();

      _scrollToBottom();
      await ref.read(appStateProvider.notifier).sendMessage(
            caption,
            imageBase64: base64Str,
            attachmentLabel: source == ImageSource.camera
                ? '📷 Foto Struk'
                : '🖼️ Screenshot QRIS',
          );
      _scrollToBottom();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal membaca gambar: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(appStateProvider);
    final summary = state.monthlySummary;
    final persona = state.profile.persona;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(12),
              ),
              alignment: Alignment.center,
              child: Text(persona.emoji, style: const TextStyle(fontSize: 20)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Text(
                        'SakuChat',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: (state.isLiveMode
                                  ? AppColors.primary
                                  : AppColors.accent)
                              .withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          state.isLiveMode ? 'NVIDIA NIM' : 'DEMO',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: state.isLiveMode
                                ? AppColors.primaryDark
                                : AppColors.accent,
                          ),
                        ),
                      ),
                    ],
                  ),
                  Text(
                    '${persona.label} • Sisa budget ${RupiahFormatter.compact(summary.remainingBudget)}',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: summary.remainingBudget < 0
                              ? AppColors.danger
                              : AppColors.textSecondary,
                        ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      body: state.isLoading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                if (state.errorMessage != null)
                  Container(
                    width: double.infinity,
                    color: AppColors.danger.withValues(alpha: 0.1),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    child: Text(
                      state.errorMessage!,
                      style: const TextStyle(
                        color: AppColors.danger,
                        fontSize: 12,
                      ),
                    ),
                  ),
                if (summary.budgetUsedRatio >= 0.8)
                  Container(
                    width: double.infinity,
                    color: (summary.remainingBudget < 0
                            ? AppColors.danger
                            : AppColors.warning)
                        .withValues(alpha: 0.14),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          summary.remainingBudget < 0
                              ? Icons.warning_amber_rounded
                              : Icons.notifications_active_outlined,
                          size: 18,
                          color: summary.remainingBudget < 0
                              ? AppColors.danger
                              : AppColors.warning,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            summary.remainingBudget < 0
                                ? 'Budget siklus ini sudah lewat batas (${RupiahFormatter.compact(summary.remainingBudget)})!'
                                : 'Budget sudah ${(summary.budgetUsedRatio * 100).round()}% terpakai (sisa ${RupiahFormatter.compact(summary.remainingBudget)}).',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        TextButton(
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          onPressed: state.isSending
                              ? null
                              : () => _handleSend(
                                    'Bulan ini paling boros di mana? Kasih tips hemat dong',
                                  ),
                          child: const Text(
                            'Minta Tips',
                            style: TextStyle(fontSize: 12),
                          ),
                        ),
                      ],
                    ),
                  ),
                if (_isListening)
                  Container(
                    width: double.infinity,
                    color: AppColors.danger.withValues(alpha: 0.12),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    child: const Row(
                      children: [
                        Icon(Icons.mic_rounded, color: AppColors.danger, size: 16),
                        SizedBox(width: 8),
                        Text(
                          'Mendengarkan (id-ID)... ngomong aja santai!',
                          style: TextStyle(
                            color: AppColors.danger,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                Expanded(
                  child: ListView.builder(
                    controller: _scrollCtrl,
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                    itemCount: state.messages.length + (state.isSending ? 1 : 0),
                    itemBuilder: (context, index) {
                      if (index == state.messages.length) {
                        return const _TypingIndicatorBubble();
                      }
                      final msg = state.messages[index];
                      final linkedTx = msg.linkedTransactionIds
                          .map(state.findTransactionById)
                          .whereType<TransactionModel>()
                          .toList();

                      return _ChatBubble(
                        message: msg,
                        linkedTransactions: linkedTx,
                        onTapTransaction: (tx) =>
                            EditTransactionSheet.show(context, tx),
                      );
                    },
                  ),
                ),
                // Quick prompt suggestions
                SizedBox(
                  height: 40,
                  child: ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    scrollDirection: Axis.horizontal,
                    itemCount: _quickPrompts.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (context, i) {
                      final prompt = _quickPrompts[i];
                      return ActionChip(
                        label: Text(
                          prompt,
                          style: const TextStyle(fontSize: 12),
                        ),
                        onPressed: state.isSending
                            ? null
                            : () => _handleSend(prompt),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 8),
                // Input composer with Receipt Scan + Voice Note + Send
                Container(
                  padding: const EdgeInsets.fromLTRB(8, 8, 12, 12),
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.surfaceDark : AppColors.surfaceLight,
                    border: Border(
                      top: BorderSide(
                        color: isDark ? AppColors.borderDark : AppColors.borderLight,
                      ),
                    ),
                  ),
                  child: SafeArea(
                    top: false,
                    child: Row(
                      children: [
                        IconButton(
                          tooltip: 'Scan struk / screenshot QRIS',
                          onPressed:
                              state.isSending ? null : _openReceiptScanner,
                          icon: const Icon(Icons.document_scanner_outlined),
                        ),
                        IconButton(
                          tooltip: _isListening
                              ? 'Berhenti rekam suara'
                              : 'Catat pakai suara (Voice Note)',
                          onPressed: state.isSending ? null : _toggleVoiceInput,
                          icon: Icon(
                            _isListening
                                ? Icons.stop_circle_rounded
                                : Icons.mic_none_rounded,
                            color: _isListening ? AppColors.danger : null,
                          ),
                        ),
                        Expanded(
                          child: TextField(
                            controller: _inputCtrl,
                            textInputAction: TextInputAction.send,
                            onSubmitted: (_) => _handleSend(),
                            decoration: const InputDecoration(
                              hintText: 'Curhat jajanmu atau tanya budget...',
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        FilledButton(
                          style: FilledButton.styleFrom(
                            shape: const CircleBorder(),
                            padding: const EdgeInsets.all(13),
                          ),
                          onPressed: state.isSending ? null : () => _handleSend(),
                          child: const Icon(Icons.send_rounded, size: 20),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

class _ChatBubble extends StatelessWidget {
  const _ChatBubble({
    required this.message,
    required this.linkedTransactions,
    required this.onTapTransaction,
  });

  final ChatMessageModel message;
  final List<TransactionModel> linkedTransactions;
  final ValueChanged<TransactionModel> onTapTransaction;

  @override
  Widget build(BuildContext context) {
    final isUser = message.isUser;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.84,
        ),
        margin: const EdgeInsets.only(bottom: 12),
        child: Column(
          crossAxisAlignment:
              isUser ? CrossAxisAlignment.end : CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              decoration: BoxDecoration(
                color: isUser
                    ? AppColors.primary
                    : (isDark ? AppColors.surfaceDark : AppColors.surfaceLight),
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(18),
                  topRight: const Radius.circular(18),
                  bottomLeft: Radius.circular(isUser ? 18 : 4),
                  bottomRight: Radius.circular(isUser ? 4 : 18),
                ),
                border: isUser
                    ? null
                    : Border.all(
                        color:
                            isDark ? AppColors.borderDark : AppColors.borderLight,
                      ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (message.attachmentLabel != null) ...[
                    Container(
                      margin: const EdgeInsets.only(bottom: 6),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        message.attachmentLabel!,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                  Text(
                    message.content,
                    style: TextStyle(
                      color: isUser
                          ? Colors.white
                          : (isDark ? Colors.white : AppColors.textPrimary),
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
            if (linkedTransactions.isNotEmpty) ...[
              const SizedBox(height: 8),
              ...linkedTransactions.map(
                (tx) => _InteractiveTransactionCard(
                  tx: tx,
                  onTap: () => onTapTransaction(tx),
                ),
              ),
            ],
            const SizedBox(height: 4),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(
                RupiahFormatter.shortTime(message.createdAt),
                style: const TextStyle(
                  fontSize: 10,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InteractiveTransactionCard extends StatelessWidget {
  const _InteractiveTransactionCard({
    required this.tx,
    required this.onTap,
  });

  final TransactionModel tx;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isIncome = tx.type == TransactionType.income;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Material(
        color: isDark ? AppColors.surfaceDark : AppColors.surfaceLight,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: isDark ? AppColors.borderDark : AppColors.borderLight,
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: tx.categoryColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    tx.categoryIcon,
                    style: const TextStyle(fontSize: 18),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tx.merchant,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13.5,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${tx.categoryName} • ${tx.walletName}',
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '${isIncome ? '+' : '-'}${RupiahFormatter.format(tx.amount)}',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13.5,
                        color: isIncome ? AppColors.primary : AppColors.danger,
                      ),
                    ),
                    const SizedBox(height: 2),
                    const Text(
                      'Tap edit',
                      style: TextStyle(
                        fontSize: 10,
                        color: AppColors.accent,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TypingIndicatorBubble extends StatelessWidget {
  const _TypingIndicatorBubble();

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: isDark ? AppColors.surfaceDark : AppColors.surfaceLight,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isDark ? AppColors.borderDark : AppColors.borderLight,
          ),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            SizedBox(width: 10),
            Text(
              'SakuChat lagi mikir...',
              style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}
