import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:local_auth/local_auth.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/format.dart';
import '../theme.dart';

class LockScreen extends StatefulWidget {
  const LockScreen({super.key, required this.pin, required this.onUnlock});
  final String pin;
  final VoidCallback onUnlock;
  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  String entered = '';
  bool wrong = false;
  bool canBio = false;

  @override
  void initState() {
    super.initState();
    if (!kIsWeb) _checkBio(auto: true);
  }

  Future<void> _checkBio({bool auto = false}) async {
    try {
      final auth = LocalAuthentication();
      final ok = await auth.isDeviceSupported() && await auth.canCheckBiometrics;
      if (!mounted) return;
      setState(() => canBio = ok);
      if (ok && auto) await _bio();
    } catch (_) {}
  }

  Future<void> _bio() async {
    try {
      final ok = await LocalAuthentication().authenticate(
        localizedReason: t('افتح التطبيق', 'Unlock the app'),
        biometricOnly: true,
      );
      if (ok && mounted) widget.onUnlock();
    } catch (_) {}
  }

  void _tap(String d) {
    if (entered.length >= 4) return;
    setState(() {
      entered += d;
      wrong = false;
    });
    if (entered.length == 4) {
      if (entered == widget.pin) {
        widget.onUnlock();
      } else {
        setState(() {
          wrong = true;
          entered = '';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    Widget key(String d) => SizedBox(
          width: 76,
          height: 64,
          child: OutlinedButton(
            onPressed: () => _tap(d),
            child: Text(digits(d), style: const TextStyle(fontSize: 22)),
          ),
        );
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(color: cs.primary, borderRadius: BorderRadius.circular(20)),
              child: const Icon(Icons.lock_outline, color: Colors.white, size: 34),
            ),
            const SizedBox(height: 20),
            Text(t('أدخل الرمز', 'Enter your PIN'),
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
            const SizedBox(height: 16),
            Row(mainAxisSize: MainAxisSize.min, children: [
              for (var i = 0; i < 4; i++)
                Container(
                  margin: const EdgeInsets.all(6),
                  width: 16,
                  height: 16,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: i < entered.length ? cs.primary : Colors.transparent,
                    border: Border.all(color: wrong ? Palette.bad : cs.primary, width: 2),
                  ),
                ),
            ]),
            SizedBox(
              height: 28,
              child: wrong ? Text(t('رمز غير صحيح', 'Wrong PIN'), style: const TextStyle(color: Palette.bad)) : null,
            ),
            if (canBio)
              TextButton.icon(onPressed: _bio, icon: const Icon(Icons.fingerprint), label: Text(t('بصمة / وجه', 'Biometrics'))),
            const SizedBox(height: 8),
            for (final row in const [['1', '2', '3'], ['4', '5', '6'], ['7', '8', '9']])
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  for (final d in row) Padding(padding: const EdgeInsets.all(5), child: key(d)),
                ]),
              ),
            Row(mainAxisSize: MainAxisSize.min, children: [
              const SizedBox(width: 86),
              Padding(padding: const EdgeInsets.all(5), child: key('0')),
              SizedBox(
                width: 86,
                child: IconButton(
                  onPressed: () => setState(() {
                    if (entered.isNotEmpty) entered = entered.substring(0, entered.length - 1);
                  }),
                  icon: const Icon(Icons.backspace_outlined),
                ),
              ),
            ]),
          ]),
        ),
      ),
    );
  }
}
