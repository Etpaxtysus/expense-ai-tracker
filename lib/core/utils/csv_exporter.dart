import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../l10n/app_localizations.dart';
import '../database/app_database.dart';
import '../../features/expense/data/expense_repository.dart';
import 'category_helper.dart';

class ExpenseCsvExporter {
  static const _downloadsChannel = MethodChannel(
    'com.rhenaldy.expense_ai_tracker/downloads',
  );

  static String _escapeCsv(String value) {
    final cleaned = value.replaceAll('"', '""');
    if (cleaned.contains(',') ||
        cleaned.contains('\n') ||
        cleaned.contains('"')) {
      return '"$cleaned"';
    }
    return cleaned;
  }

  static Future<String> _saveFile(String fileName, String csvContent) async {
    // Tambahkan UTF-8 BOM agar karakter dan angka terbuka rapi di Excel & Google Sheets
    final contentWithBom = '\uFEFF$csvContent';

    if (Platform.isAndroid) {
      try {
        final savedPath = await _downloadsChannel.invokeMethod<String>(
          'saveToDownloads',
          {'fileName': fileName, 'content': contentWithBom},
        );
        if (savedPath != null && savedPath.isNotEmpty) {
          return savedPath;
        }
      } catch (_) {
        // Fallback ke folder aplikasi jika platform channel tidak tersedia
      }
    }

    final targetDir =
        await getDownloadsDirectory() ??
        await getApplicationDocumentsDirectory();
    final file = File(p.join(targetDir.path, fileName));
    await file.writeAsString(contentWithBom, flush: true);
    return file.path;
  }

  static Future<void> exportToCsv(
    BuildContext context,
    List<Expense> expenses, {
    required String label,
  }) async {
    final l10n = AppLocalizations.of(context)!;

    if (expenses.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.exportEmpty(label))),
      );
      return;
    }

    final buffer = StringBuffer();
    buffer.writeln(l10n.csvHeaderRow);

    final dateFmt = DateFormat('yyyy-MM-dd');
    for (final item in expenses) {
      final parsedItems = ExpenseRepository.parseItemsJson(item.itemsJson);
      final itemsSummary = parsedItems
          .map((e) => '${e.quantity}x ${e.name} (@${e.price})')
          .join('; ');

      buffer.writeln(
        [
          dateFmt.format(item.transactionDate),
          _escapeCsv(item.merchantName),
          _escapeCsv(CategoryHelper.localizedName(l10n, item.category)),
          item.amount.toString(),
          _escapeCsv(itemsSummary),
          _escapeCsv(item.notes ?? ''),
          item.isFromAi ? l10n.csvSourceAi : l10n.csvSourceManual,
        ].join(','),
      );
    }

    final csvContent = buffer.toString();
    final fileName =
        'Expense_AI_Tracker_${DateFormat('yyyyMMdd_HHmm').format(DateTime.now())}.csv';
    final savedLocation = await _saveFile(fileName, csvContent);

    if (!context.mounted) return;
    final colorScheme = Theme.of(context).colorScheme;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            Icon(Icons.table_view_outlined, color: colorScheme.primary),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                l10n.exportReadyTitle,
                style: const TextStyle(fontSize: 18),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.exportReadyBody(expenses.length, label),
              style: const TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.folder_outlined,
                    size: 16,
                    color: colorScheme.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: SelectableText(
                      savedLocation,
                      style: const TextStyle(
                        fontSize: 11,
                        fontFamily: 'monospace',
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(l10n.close),
          ),
          FilledButton.icon(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: csvContent));
              if (ctx.mounted) Navigator.pop(ctx);
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(l10n.csvCopied)),
                );
              }
            },
            icon: const Icon(Icons.copy, size: 18),
            label: Text(l10n.copyCsvButton),
          ),
        ],
      ),
    );
  }
}
