import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart' show GlobalWidgetsLocalizations, GlobalCupertinoLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qayd/core/format.dart';
import 'package:qayd/core/seed.dart';
import 'package:qayd/core/store.dart';
import 'package:qayd/ui/theme.dart';
import 'package:qayd/ui/widgets.dart';

final testNow = DateTime(2026, 12, 4, 19, 0);

Future<void> loadFonts() async {
  Future<void> load(String family, List<String> paths) async {
    final loader = FontLoader(family);
    for (final p in paths) {
      final f = File(p);
      if (f.existsSync()) {
        loader.addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
      }
    }
    await loader.load();
  }

  await load('Tajawal', [
    'assets/fonts/Tajawal-Light.ttf',
    'assets/fonts/Tajawal-Regular.ttf',
    'assets/fonts/Tajawal-Medium.ttf',
    'assets/fonts/Tajawal-Bold.ttf',
  ]);
  final icons = Platform.environment['MATERIAL_ICONS'] ?? '/tmp/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf';
  await load('MaterialIcons', [icons]);
}

Store demoStore({String lang = 'ar', bool dark = false}) {
  final s = Store();
  seedDemo(s, today: testNow);
  s.now = () => testNow;
  s.settings.lang = lang;
  s.settings.theme = dark ? 'dark' : 'light';
  Fmt.lang = lang;
  Fmt.latinDigits = true;
  Fmt.currency = s.settings.currency;
  return s;
}

Future<void> pumpScreen(WidgetTester tester, Store store, Widget screen, {Size size = const Size(390, 844)}) async {
  tester.view.physicalSize = size * 2;
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(AppScope(
    store: store,
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildTheme(Brightness.light),
      darkTheme: buildTheme(Brightness.dark),
      themeMode: store.settings.theme == 'dark' ? ThemeMode.dark : ThemeMode.light,
      locale: Locale(store.settings.lang),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [GlobalMaterialLocalizations.delegate, GlobalWidgetsLocalizations.delegate, GlobalCupertinoLocalizations.delegate],
      home: screen,
    ),
  ));
  await tester.pumpAndSettle();
}
