import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:expense_ai_tracker/core/settings/app_settings_provider.dart';
import 'package:expense_ai_tracker/features/auth/data/auth_repository.dart';
import 'package:expense_ai_tracker/features/expense/data/expense_repository.dart';
import 'package:expense_ai_tracker/features/receipt_scanner/data/scanned_receipt_model.dart';
import 'package:expense_ai_tracker/l10n/app_localizations.dart';
import 'package:expense_ai_tracker/main.dart';

class _TestEnglishSettingsNotifier extends AppSettingsNotifier {
  @override
  AppSettings build() => const AppSettings(languageCode: 'en');
}

void main() {
  group('ScannedReceipt & Items JSON Tests', () {
    test('ScannedReceipt.fromJson parses AI response accurately', () {
      final sampleJson = {
        'merchantName': 'Indomaret Point',
        'date': '2026-11-18',
        'category': 'Belanja Harian',
        'totalAmount': 25500,
        'notes': 'Belanja camilan',
        'items': [
          {'name': 'Kopi Kenangan Mantan', 'quantity': 1, 'price': 15000},
          {'name': 'Roti Tawar', 'quantity': 1, 'price': 10500},
        ],
      };

      final receipt = ScannedReceipt.fromJson(sampleJson);
      expect(receipt.merchantName, 'Indomaret Point');
      expect(receipt.category, 'Belanja Harian');
      expect(receipt.totalAmount, 25500);
      expect(receipt.items.length, 2);
      expect(receipt.items.first.name, 'Kopi Kenangan Mantan');
    });

    test('ExpenseRepository.parseItemsJson handles valid and empty JSON', () {
      const rawJson = '[{"name":"Nasi Goreng","quantity":2,"price":18000}]';
      final items = ExpenseRepository.parseItemsJson(rawJson);
      expect(items.length, 1);
      expect(items.first.name, 'Nasi Goreng');
      expect(items.first.quantity, 2);
      expect(items.first.price, 18000);

      expect(ExpenseRepository.parseItemsJson(null), isEmpty);
      expect(ExpenseRepository.parseItemsJson(''), isEmpty);
    });
  });

  testWidgets('Redirects to LoginScreen when user is not logged in', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authStateProvider.overrideWithValue(const AsyncData(null)),
        ],
        child: const ExpenseTrackerApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Expense AI Tracker'), findsOneWidget);
    expect(find.text('Lanjutkan dengan Google'), findsOneWidget);
    expect(find.byIcon(Icons.receipt_long_rounded), findsOneWidget);
  });

  testWidgets('Renders English UI when language is set to en', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authStateProvider.overrideWithValue(const AsyncData(null)),
          appSettingsProvider.overrideWith(_TestEnglishSettingsNotifier.new),
        ],
        child: const ExpenseTrackerApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Expense AI Tracker'), findsOneWidget);
    expect(find.text('Continue with Google'), findsOneWidget);
  });

  testWidgets(
    'Provides MaterialLocalizations for AppBar and PopupMenuButton in id locale',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('id'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            appBar: AppBar(
              title: const Text('Dashboard'),
              actions: [
                PopupMenuButton<String>(
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'a', child: Text('Bulan Ini')),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Dashboard'), findsOneWidget);
    },
  );
}
