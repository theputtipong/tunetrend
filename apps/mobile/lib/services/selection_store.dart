import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../constants/countries.dart';
import '../constants/tabs.dart';

class SavedSelection {
  final String country;
  final TrendTab tab;
  final String categoryId;

  const SavedSelection({
    required this.country,
    required this.tab,
    required this.categoryId,
  });
}

/// Remembers the last country / tab / category chosen on the charts screen.
class SelectionStore {
  SelectionStore._();

  @visibleForTesting
  SelectionStore.forTest();

  static final instance = SelectionStore._();

  static const _keyCountry = 'tunetrend_sel_country';
  static const _keyTab = 'tunetrend_sel_tab';
  static const _keyCategory = 'tunetrend_sel_category';

  String? _country;
  String? _tab;
  String? _category;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    _country = prefs.getString(_keyCountry);
    _tab = prefs.getString(_keyTab);
    _category = prefs.getString(_keyCategory);
  }

  SavedSelection resolve(Locale locale) {
    final saved = _country;
    final country = saved != null && isValidCountry(saved)
        ? saved
        : detectCountryFromLocale(locale);
    var tab = TrendTab.trending;
    for (final t in TrendTab.values) {
      if (t.key == _tab) tab = t;
    }
    final categoryId = _category ?? '';
    // Music videos / searched tabs only exist with no category filter.
    if (categoryId.isNotEmpty &&
        (tab == TrendTab.musicVideos || tab == TrendTab.searched)) {
      tab = TrendTab.trending;
    }
    return SavedSelection(country: country, tab: tab, categoryId: categoryId);
  }

  Future<void> save({
    required String country,
    required TrendTab tab,
    required String categoryId,
  }) async {
    _country = country;
    _tab = tab.key;
    _category = categoryId;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyCountry, country);
    await prefs.setString(_keyTab, tab.key);
    await prefs.setString(_keyCategory, categoryId);
  }
}
