import 'package:flutter/foundation.dart';
import 'package:flutter_localizations/flutter_localizations.dart' show GlobalWidgetsLocalizations, GlobalCupertinoLocalizations;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'core/format.dart';
import 'core/seed.dart';
import 'core/store.dart';
import 'ui/shell.dart';
import 'ui/theme.dart';
import 'ui/widgets.dart';
import 'ui/screens/lock.dart';

const _key = 'qayd.data.v1';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  final store = Store(saver: (json) async => prefs.setString(_key, json));
  final saved = prefs.getString(_key);
  if (saved != null) {
    try {
      store.loadJson(saved);
    } catch (e) {
      debugPrint('could not load saved data: $e');
      seedDemo(store);
    }
  } else {
    seedDemo(store);
  }
  runApp(QaydApp(store: store));
}

class QaydApp extends StatefulWidget {
  const QaydApp({super.key, required this.store});
  final Store store;
  @override
  State<QaydApp> createState() => _QaydAppState();
}

class _QaydAppState extends State<QaydApp> {
  bool unlocked = false;

  @override
  Widget build(BuildContext context) {
    return AppScope(
      store: widget.store,
      child: ListenableBuilder(
        listenable: widget.store,
        builder: (context, _) {
          final s = widget.store.settings;
          Fmt.lang = s.lang;
          Fmt.latinDigits = s.latinDigits;
          Fmt.currency = s.currency;
          final mode = s.theme == 'dark'
              ? ThemeMode.dark
              : (s.theme == 'system' ? ThemeMode.system : ThemeMode.light);
          final locked = s.pin.isNotEmpty && !unlocked;
          return MaterialApp(
            title: 'قيد',
            debugShowCheckedModeBanner: false,
            theme: buildTheme(Brightness.light),
            darkTheme: buildTheme(Brightness.dark),
            themeMode: mode,
            locale: Locale(s.lang),
            supportedLocales: const [Locale('ar'), Locale('en')],
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
            ],
            home: locked
                ? LockScreen(pin: s.pin, onUnlock: () => setState(() => unlocked = true))
                : const Shell(),
          );
        },
      ),
    );
  }
}
