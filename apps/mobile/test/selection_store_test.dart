import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tunetrend_mobile/constants/countries.dart';
import 'package:tunetrend_mobile/constants/tabs.dart';
import 'package:tunetrend_mobile/services/selection_store.dart';

void main() {
  const locale = Locale('ja', 'JP');

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('defaults to locale country, trending tab, no category', () async {
    final store = SelectionStore.forTest();
    await store.load();
    final s = store.resolve(locale);
    expect(s.country, detectCountryFromLocale(locale));
    expect(s.tab, TrendTab.trending);
    expect(s.categoryId, '');
  });

  test('returns saved values', () async {
    SharedPreferences.setMockInitialValues({
      'tunetrend_sel_country': 'KR',
      'tunetrend_sel_tab': 'new',
      'tunetrend_sel_category': '20',
    });
    final store = SelectionStore.forTest();
    await store.load();
    final s = store.resolve(locale);
    expect(s.country, 'KR');
    expect(s.tab, TrendTab.newReleases);
    expect(s.categoryId, '20');
  });

  test('invalid saved country or tab falls back', () async {
    SharedPreferences.setMockInitialValues({
      'tunetrend_sel_country': 'XX',
      'tunetrend_sel_tab': 'bogus',
    });
    final store = SelectionStore.forTest();
    await store.load();
    final s = store.resolve(locale);
    expect(s.country, 'JP');
    expect(s.tab, TrendTab.trending);
  });

  test('category with a category-less tab resets tab to trending', () async {
    SharedPreferences.setMockInitialValues({
      'tunetrend_sel_tab': 'mv',
      'tunetrend_sel_category': '20',
    });
    final store = SelectionStore.forTest();
    await store.load();
    final s = store.resolve(locale);
    expect(s.tab, TrendTab.trending);
    expect(s.categoryId, '20');
  });

  test('save then fresh load round-trips', () async {
    final a = SelectionStore.forTest();
    await a.save(country: 'GB', tab: TrendTab.musicVideos, categoryId: '');
    final b = SelectionStore.forTest();
    await b.load();
    final s = b.resolve(locale);
    expect(s.country, 'GB');
    expect(s.tab, TrendTab.musicVideos);
    expect(s.categoryId, '');
  });
}
