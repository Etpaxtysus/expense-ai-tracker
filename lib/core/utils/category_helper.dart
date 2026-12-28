import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';

class CategoryHelper {
  static const List<String> all = [
    'Makanan & Minuman',
    'Belanja Harian',
    'Transportasi',
    'Tagihan & Utilitas',
    'Kesehatan',
    'Hiburan',
    'Lainnya',
  ];

  static const Map<String, Color> colors = {
    'Makanan & Minuman': Colors.teal,
    'Belanja Harian': Colors.orange,
    'Transportasi': Colors.blue,
    'Tagihan & Utilitas': Colors.purple,
    'Kesehatan': Colors.redAccent,
    'Hiburan': Colors.amber,
    'Lainnya': Colors.blueGrey,
  };

  static Color colorFor(String canonicalCategory) {
    return colors[canonicalCategory] ?? Colors.blueGrey;
  }

  static String localizedName(AppLocalizations l10n, String canonicalCategory) {
    switch (canonicalCategory) {
      case 'Makanan & Minuman':
        return l10n.categoryFood;
      case 'Belanja Harian':
        return l10n.categoryGroceries;
      case 'Transportasi':
        return l10n.categoryTransport;
      case 'Tagihan & Utilitas':
        return l10n.categoryBills;
      case 'Kesehatan':
        return l10n.categoryHealth;
      case 'Hiburan':
        return l10n.categoryEntertainment;
      case 'Lainnya':
      default:
        return l10n.categoryOther;
    }
  }
}
