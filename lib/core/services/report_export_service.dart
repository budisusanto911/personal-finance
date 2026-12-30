import 'dart:io';
import 'dart:typed_data';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';
import '../../domain/models/finance_models.dart';
import '../utils/payday_cycle.dart';
import '../utils/rupiah_formatter.dart';

class ReportExportService {
  /// Builds RFC-4180 compliant UTF-8 CSV content (pure function for easy unit testing).
  static String buildCsvContent({
    required List<TransactionModel> transactions,
  }) {
    final buffer = StringBuffer();
    buffer.writeln('Tanggal,Tipe,Merchant,Kategori,Dompet,Nominal,Catatan');

    for (final tx in transactions) {
      final dateStr =
          '${tx.occurredAt.year}-${tx.occurredAt.month.toString().padLeft(2, '0')}-${tx.occurredAt.day.toString().padLeft(2, '0')}';
      final typeStr = tx.type == TransactionType.income ? 'Pemasukan' : 'Pengeluaran';
      final row = [
        dateStr,
        typeStr,
        _csvEscape(tx.merchant),
        _csvEscape(tx.categoryName),
        _csvEscape(tx.walletName),
        tx.amount.round().toString(),
        _csvEscape(tx.note),
      ];
      buffer.writeln(row.join(','));
    }

    return buffer.toString();
  }

  /// Generates a clean executive SakuChat PDF report in bytes.
  static Future<Uint8List> buildPdfBytes({
    required UserProfileModel profile,
    required PaydayPeriod period,
    required MonthlySummaryModel summary,
    required List<TransactionModel> transactions,
  }) async {
    final doc = pw.Document();

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        build: (context) => [
          // Header
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    'SakuChat — Laporan Keuangan',
                    style: pw.TextStyle(
                      fontSize: 18,
                      fontWeight: pw.FontWeight.bold,
                      color: PdfColor.fromHex('#059669'),
                    ),
                  ),
                  pw.SizedBox(height: 4),
                  pw.Text(
                    'Pemilik: ${profile.displayName}',
                    style: const pw.TextStyle(fontSize: 11),
                  ),
                ],
              ),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Text(
                    'Periode Siklus Gajian',
                    style: pw.TextStyle(
                      fontSize: 10,
                      color: PdfColor.fromHex('#64748B'),
                    ),
                  ),
                  pw.Text(
                    period.label,
                    style: pw.TextStyle(
                      fontSize: 12,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ],
          ),
          pw.SizedBox(height: 18),

          // Summary Grid
          pw.Container(
            padding: const pw.EdgeInsets.all(14),
            decoration: pw.BoxDecoration(
              color: PdfColor.fromHex('#F8FAFC'),
              borderRadius: pw.BorderRadius.circular(8),
              border: pw.Border.all(color: PdfColor.fromHex('#E2E8F0')),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                _pdfMetric('Total Pemasukan', RupiahFormatter.format(summary.totalIncome)),
                _pdfMetric('Total Pengeluaran', RupiahFormatter.format(summary.totalExpense)),
                _pdfMetric('Net Cashflow', RupiahFormatter.format(summary.netCashflow)),
                _pdfMetric('Sisa Budget', RupiahFormatter.format(summary.remainingBudget)),
              ],
            ),
          ),
          pw.SizedBox(height: 20),

          // Category Breakdown
          if (summary.breakdown.isNotEmpty) ...[
            pw.Text(
              'Ringkasan per Kategori',
              style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 8),
            pw.TableHelper.fromTextArray(
              headerStyle: pw.TextStyle(
                fontWeight: pw.FontWeight.bold,
                fontSize: 10,
                color: PdfColors.white,
              ),
              headerDecoration: pw.BoxDecoration(
                color: PdfColor.fromHex('#0F172A'),
              ),
              cellStyle: const pw.TextStyle(fontSize: 10),
              cellPadding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              headers: ['Kategori', 'Jumlah Transaksi', 'Porsi', 'Total'],
              data: summary.breakdown.map((b) {
                return [
                  b.name,
                  '${b.txCount}x',
                  '${b.sharePercent.toStringAsFixed(1)}%',
                  RupiahFormatter.format(b.totalAmount),
                ];
              }).toList(),
            ),
            pw.SizedBox(height: 20),
          ],

          // Ledger Table
          pw.Text(
            'Rincian Transaksi (${transactions.length} item)',
            style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 8),
          if (transactions.isEmpty)
            pw.Text(
              'Belum ada transaksi pada periode ini.',
              style: pw.TextStyle(color: PdfColor.fromHex('#64748B')),
            )
          else
            pw.TableHelper.fromTextArray(
              headerStyle: pw.TextStyle(
                fontWeight: pw.FontWeight.bold,
                fontSize: 9.5,
                color: PdfColors.white,
              ),
              headerDecoration: pw.BoxDecoration(
                color: PdfColor.fromHex('#059669'),
              ),
              cellStyle: const pw.TextStyle(fontSize: 9),
              cellPadding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 5),
              headers: ['Tanggal', 'Merchant', 'Kategori', 'Dompet', 'Nominal'],
              data: transactions.map((tx) {
                final sign = tx.type == TransactionType.income ? '+' : '-';
                return [
                  RupiahFormatter.shortDate(tx.occurredAt),
                  tx.merchant,
                  tx.categoryName,
                  tx.walletName,
                  '$sign${RupiahFormatter.format(tx.amount)}',
                ];
              }).toList(),
            ),
        ],
      ),
    );

    return doc.save();
  }

  static Future<void> exportAndShareCsv({
    required PaydayPeriod period,
    required List<TransactionModel> transactions,
  }) async {
    final csv = buildCsvContent(transactions: transactions);
    final dir = await getTemporaryDirectory();
    final safeTag = '${period.start.year}${period.start.month.toString().padLeft(2, '0')}';
    final file = File('${dir.path}/sakuchat_laporan_$safeTag.csv');
    await file.writeAsString(csv);

    await Share.shareXFiles(
      [XFile(file.path, mimeType: 'text/csv')],
      subject: 'Laporan SakuChat (${period.label})',
      text: 'Laporan transaksi SakuChat periode ${period.label}',
    );
  }

  static Future<void> exportAndSharePdf({
    required UserProfileModel profile,
    required PaydayPeriod period,
    required MonthlySummaryModel summary,
    required List<TransactionModel> transactions,
  }) async {
    final bytes = await buildPdfBytes(
      profile: profile,
      period: period,
      summary: summary,
      transactions: transactions,
    );
    final dir = await getTemporaryDirectory();
    final safeTag = '${period.start.year}${period.start.month.toString().padLeft(2, '0')}';
    final file = File('${dir.path}/sakuchat_laporan_$safeTag.pdf');
    await file.writeAsBytes(bytes);

    await Share.shareXFiles(
      [XFile(file.path, mimeType: 'application/pdf')],
      subject: 'Laporan PDF SakuChat (${period.label})',
      text: 'Laporan keuangan PDF SakuChat periode ${period.label}',
    );
  }

  static pw.Widget _pdfMetric(String label, String value) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          label,
          style: pw.TextStyle(
            fontSize: 8.5,
            color: PdfColor.fromHex('#64748B'),
          ),
        ),
        pw.SizedBox(height: 3),
        pw.Text(
          value,
          style: pw.TextStyle(
            fontSize: 10.5,
            fontWeight: pw.FontWeight.bold,
          ),
        ),
      ],
    );
  }

  static String _csvEscape(String input) {
    final needsQuote =
        input.contains(',') || input.contains('"') || input.contains('\n');
    if (!needsQuote) return input;
    return '"${input.replaceAll('"', '""')}"';
  }
}
