import 'package:flutter/material.dart';
import 'package:showcaseview/showcaseview.dart';

import '../constants/onboarding.dart';
import '../constants/theme.dart';
import '../i18n/lang.dart';
import '../services/analytics_service.dart';
import '../services/auth_service.dart';
import '../services/deep_link.dart';
import '../services/selection_store.dart';
import 'home_shell.dart';

/// Lets screens react to routes pushed over / popped off them.
/// Lets services (deep links, notifications) navigate without a context.
final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();

final routeObserver = RouteObserver<ModalRoute<void>>();

class TuneTrendApp extends StatefulWidget {
  const TuneTrendApp({super.key});

  @override
  State<TuneTrendApp> createState() => _TuneTrendAppState();
}

class _TuneTrendAppState extends State<TuneTrendApp>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    ThemeController.instance.addListener(_onThemeChanged);
    ThemeController.instance.load();
    LangController.instance.addListener(_onLangChanged);
    LangController.instance.load();
    OnboardingController.instance.load();
    AuthService.instance.restore();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => DeepLinkOpener.instance.markReady(),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    ThemeController.instance.removeListener(_onThemeChanged);
    LangController.instance.removeListener(_onLangChanged);
    super.dispose();
  }

  void _onThemeChanged() => setState(() {});
  void _onLangChanged() => setState(() {});

  @override
  void didChangePlatformBrightness() {
    if (ThemeController.instance.value == null) {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final brightness =
        ThemeController.instance.value ??
        WidgetsBinding.instance.platformDispatcher.platformBrightness;
    AppColors.applyBrightness(brightness);

    final locale = WidgetsBinding.instance.platformDispatcher.locale;
    final selection = SelectionStore.instance.resolve(locale);

    return MaterialApp(
      navigatorKey: appNavigatorKey,
      title: 'TuneTrend',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(brightness),
      navigatorObservers: [AnalyticsService().observer, routeObserver],
      builder: (context, child) => ShowCaseWidget(builder: (context) => child!),
      home: HomeShell(
        initialCountry: selection.country,
        initialTab: selection.tab,
        initialCategory: selection.categoryId,
      ),
    );
  }
}
