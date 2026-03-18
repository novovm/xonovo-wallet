import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../core/i18n/app_localizations.dart';
import '../core/theme/app_theme.dart';
import '../features/home/presentation/home_shell_page.dart';

class XonovoWalletApp extends StatefulWidget {
  const XonovoWalletApp({super.key});

  @override
  State<XonovoWalletApp> createState() => _XonovoWalletAppState();
}

class _XonovoWalletAppState extends State<XonovoWalletApp> {
  static const FlutterSecureStorage _localeStorage = FlutterSecureStorage();
  Locale? _locale;
  static const String _autoLocaleTag = 'auto';

  @override
  void initState() {
    super.initState();
    unawaited(_loadLocaleFromStorage());
  }

  Future<void> _loadLocaleFromStorage() async {
    final storedLocale = await _localeStorage.read(
      key: AppStrings.localStorageLocaleKey,
    );
    final resolvedLocale = _parseStoredLocale(storedLocale);
    if (!mounted) {
      return;
    }
    setState(() {
      _locale = resolvedLocale;
    });
  }

  Locale? _parseStoredLocale(String? value) {
    final normalized = value?.trim().toLowerCase();
    if (normalized == null ||
        normalized.isEmpty ||
        normalized == _autoLocaleTag) {
      return null;
    }
    final parts = normalized.split('_');
    final language = parts.first;
    if (language != 'zh' && language != 'en') {
      return null;
    }
    final country = parts.length > 1 && parts[1].isNotEmpty
        ? parts[1].toUpperCase()
        : (language == 'zh' ? 'CN' : 'US');
    return Locale(language, country);
  }

  String _serializeLocale(Locale? locale) {
    if (locale == null) {
      return _autoLocaleTag;
    }
    final code = locale.languageCode.toLowerCase();
    final country = locale.countryCode?.trim();
    if (country == null || country.isEmpty) {
      return code;
    }
    return '${code}_$country';
  }

  void _setLocale(Locale? locale) {
    if (_locale == locale) {
      return;
    }
    setState(() {
      _locale = locale;
    });
    unawaited(
      _localeStorage.write(
        key: AppStrings.localStorageLocaleKey,
        value: _serializeLocale(locale),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'XONOVO Wallet',
      debugShowCheckedModeBanner: false,
      locale: _locale,
      theme: AppTheme.light(),
      localizationsDelegates: AppStrings.localizationsDelegates,
      supportedLocales: AppStrings.supportedLocales,
      onGenerateTitle: (BuildContext context) {
        final appStrings = AppStrings.of(context);
        return appStrings.t('app_title');
      },
      home: HomeShellPage(currentLocale: _locale, onLocaleChanged: _setLocale),
    );
  }
}
