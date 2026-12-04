import 'dart:convert';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'store.dart';
import 'format.dart';
import '../ui/widgets.dart';

/// Google client IDs are supplied at build time (free Google Cloud config):
/// flutter build ... --dart-define=GOOGLE_CLIENT_ID=... --dart-define=GOOGLE_SERVER_CLIENT_ID=...
const _clientId = String.fromEnvironment('GOOGLE_CLIENT_ID');
const _serverClientId = String.fromEnvironment('GOOGLE_SERVER_CLIENT_ID');
const _scope = 'https://www.googleapis.com/auth/drive.appdata';
const _fileName = 'qayd-backup.json';

bool get driveConfigured => _clientId.isNotEmpty || _serverClientId.isNotEmpty;

/// Backs up to the hidden per-app folder in the user's Google Drive
/// (appDataFolder scope: the app sees only its own file, not the whole Drive).
class DriveBackup {
  static bool _init = false;

  static Future<Map<String, String>> _headers() async {
    final gs = GoogleSignIn.instance;
    if (!_init) {
      await gs.initialize(
        clientId: _clientId.isEmpty ? null : _clientId,
        serverClientId: _serverClientId.isEmpty ? null : _serverClientId,
      );
      _init = true;
    }
    if (!gs.supportsAuthenticate()) {
      throw UnsupportedError('Drive sign-in is available in the Android and iOS apps');
    }
    final acc = await gs.authenticate(scopeHint: [_scope]);
    final h = await acc.authorizationClient.authorizationHeaders([_scope], promptIfNecessary: true);
    if (h == null) throw StateError('Drive access was not granted');
    return h;
  }

  static Future<String?> _findId(Map<String, String> h) async {
    final r = await http.get(
      Uri.parse('https://www.googleapis.com/drive/v3/files?spaces=appDataFolder&q=name%3D%27$_fileName%27&fields=files(id)'),
      headers: h,
    );
    if (r.statusCode != 200) throw StateError('Drive list failed (${r.statusCode})');
    final files = (jsonDecode(r.body)['files'] as List);
    return files.isEmpty ? null : files.first['id'] as String;
  }

  static Future<void> upload(Store s) async {
    final h = await _headers();
    final id = await _findId(h);
    final data = utf8.encode(s.exportJson());
    final boundary = 'qayd${DateTime.now().microsecondsSinceEpoch}';
    final meta = id == null ? {'name': _fileName, 'parents': ['appDataFolder']} : <String, dynamic>{};
    final body = utf8.encode('--$boundary\r\nContent-Type: application/json; charset=UTF-8\r\n\r\n${jsonEncode(meta)}\r\n--$boundary\r\nContent-Type: application/json\r\n\r\n') +
        data +
        utf8.encode('\r\n--$boundary--');
    final uri = id == null
        ? Uri.parse('https://www.googleapis.com/upload/drive/v3/files?uploadType=multipart')
        : Uri.parse('https://www.googleapis.com/upload/drive/v3/files/$id?uploadType=multipart');
    final req = http.Request(id == null ? 'POST' : 'PATCH', uri)
      ..headers.addAll(h)
      ..headers['Content-Type'] = 'multipart/related; boundary=$boundary'
      ..bodyBytes = body;
    final r = await http.Response.fromStream(await req.send());
    if (r.statusCode != 200) throw StateError('Drive upload failed (${r.statusCode})');
  }

  /// Returns true when a backup was found and loaded.
  static Future<bool> restore(Store s) async {
    final h = await _headers();
    final id = await _findId(h);
    if (id == null) return false;
    final r = await http.get(Uri.parse('https://www.googleapis.com/drive/v3/files/$id?alt=media'), headers: h);
    if (r.statusCode != 200) throw StateError('Drive download failed (${r.statusCode})');
    s.loadJson(utf8.decode(r.bodyBytes));
    return true;
  }
}

class DriveBackupTile extends StatefulWidget {
  const DriveBackupTile({super.key, required this.store});
  final Store store;
  @override
  State<DriveBackupTile> createState() => _DriveBackupTileState();
}

class _DriveBackupTileState extends State<DriveBackupTile> {
  bool busy = false;

  Future<void> _run(Future<String> Function() job) async {
    setState(() => busy = true);
    try {
      final msg = await job();
      if (mounted) toast(context, msg);
    } catch (e) {
      if (mounted) toast(context, t('تعذر إكمال العملية: $e', 'Could not complete: $e'));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!driveConfigured) {
      return Text(
        t('نسخ Google Drive الاحتياطي يحتاج معرّف OAuth مجاني (انظر README).', 'Google Drive backup needs a free OAuth client ID (see README).'),
        style: TextStyle(color: Theme.of(context).hintColor),
      );
    }
    return Wrap(spacing: 8, runSpacing: 8, children: [
      FilledButton.icon(
        onPressed: busy ? null : () => _run(() async {
          await DriveBackup.upload(widget.store);
          return t('تم النسخ الاحتياطي إلى Google Drive', 'Backed up to Google Drive');
        }),
        icon: const Icon(Icons.cloud_upload_outlined),
        label: Text(t('نسخ احتياطي', 'Back up')),
      ),
      OutlinedButton.icon(
        onPressed: busy ? null : () => _run(() async {
          final ok = await DriveBackup.restore(widget.store);
          return ok ? t('تمت الاستعادة', 'Restored') : t('لا توجد نسخة', 'No backup found');
        }),
        icon: const Icon(Icons.cloud_download_outlined),
        label: Text(t('استعادة', 'Restore')),
      ),
    ]);
  }
}
