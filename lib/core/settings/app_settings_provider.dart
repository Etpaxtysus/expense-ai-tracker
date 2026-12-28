import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../features/auth/data/auth_repository.dart';
import '../../features/expense/data/expense_repository.dart';

class AppSettings {
  final ThemeMode themeMode;
  final String languageCode;

  const AppSettings({
    this.themeMode = ThemeMode.system,
    this.languageCode = 'id',
  });

  Locale get locale => Locale(languageCode);

  AppSettings copyWith({ThemeMode? themeMode, String? languageCode}) {
    return AppSettings(
      themeMode: themeMode ?? this.themeMode,
      languageCode: languageCode ?? this.languageCode,
    );
  }
}

final appSettingsProvider = NotifierProvider<AppSettingsNotifier, AppSettings>(
  AppSettingsNotifier.new,
);

class AppSettingsNotifier extends Notifier<AppSettings> {
  @override
  AppSettings build() {
    _loadSettings();
    return const AppSettings();
  }

  Future<File> _getSettingsFile() async {
    final appDir = await getApplicationDocumentsDirectory();
    return File(p.join(appDir.path, 'app_settings.json'));
  }

  Future<void> _loadSettings() async {
    try {
      final file = await _getSettingsFile();
      if (!file.existsSync()) return;

      final data = jsonDecode(await file.readAsString()) as Map<String, dynamic>;
      final rawTheme = data['themeMode'] as String?;
      final themeMode = switch (rawTheme) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      };
      final rawLang = data['languageCode'] as String?;
      final languageCode = (rawLang == 'en' || rawLang == 'id')
          ? rawLang!
          : 'id';

      state = state.copyWith(themeMode: themeMode, languageCode: languageCode);
    } catch (_) {
      // Gunakan default jika file pengaturan belum tersedia atau di lingkungan test
    }
  }

  Future<void> _saveSettings(AppSettings updated) async {
    try {
      final file = await _getSettingsFile();
      final themeString = switch (updated.themeMode) {
        ThemeMode.light => 'light',
        ThemeMode.dark => 'dark',
        ThemeMode.system => 'system',
      };
      await file.writeAsString(
        jsonEncode({
          'themeMode': themeString,
          'languageCode': updated.languageCode,
        }),
      );
    } catch (_) {}
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    state = state.copyWith(themeMode: mode);
    await _saveSettings(state);
  }

  Future<void> setLanguage(String languageCode) async {
    if (languageCode != 'id' && languageCode != 'en') return;
    state = state.copyWith(languageCode: languageCode);
    await _saveSettings(state);
  }
}

final monthlyBudgetProvider = NotifierProvider<MonthlyBudgetNotifier, int>(
  MonthlyBudgetNotifier.new,
);

class MonthlyBudgetNotifier extends Notifier<int> {
  @override
  int build() {
    final user = ref.watch(authStateProvider).value;
    if (user != null) {
      _loadBudget(user.uid);
    }
    return 0;
  }

  Future<void> _loadBudget(String userId) async {
    final budget = await ref
        .read(expenseRepositoryProvider)
        .getMonthlyBudget(userId);
    if (ref.mounted) {
      state = budget;
    }
  }

  Future<void> refresh() async {
    final user = ref.read(authRepositoryProvider).currentUser;
    if (user == null) return;
    await _loadBudget(user.uid);
  }

  Future<void> updateBudget(int newBudget) async {
    final user = ref.read(authRepositoryProvider).currentUser;
    if (user == null) return;
    state = newBudget;
    await ref
        .read(expenseRepositoryProvider)
        .setMonthlyBudget(user.uid, newBudget);
  }
}
