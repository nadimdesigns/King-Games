import 'dart:async';
import 'dart:io';

import 'package:jni/jni.dart';
import 'package:jni_flutter/jni_flutter.dart';

/// Where the stand-alone game apps live: the `downloads/` folder of the (public) King Games repository on GitHub.
/// Replace a file there (same name) to update an app; nothing in this app has to change.
const String kApkBase = 'https://raw.githubusercontent.com/nadimdesigns/King-Games/main/downloads/';

/// Catalogue id -> the file name in `downloads/`.
const Map<String, String> kApkFiles = {
  'chess': 'OlimpinChess.apk',
  'carrom': 'OlimpinCarrom.apk',
  'billiard': 'OlimpinBilliard.apk',
  'penalty': 'OlimpinPenalty.apk',
  'cricket': 'OlimpinCricket.apk',
  'cards': 'OlimpinCrazyEights.apk',
  'marriage29': 'OlimpinMarriage29.apk',
  'archery': 'OlimpinArchery.apk',
  'bounce': 'OlimpinBounce.apk',
  'moto': 'OlimpinMotoGP.apk',
};

/// The download address of a game's app, or null for an id without one.
Uri? apkUrlFor(String gameId) {
  final f = kApkFiles[gameId];
  return f == null ? null : Uri.parse('$kApkBase$f');
}

/// What a check of the file's address found.
class ApkProbe {
  const ApkProbe.ok(this.bytes) : ok = true;
  const ApkProbe.failed() : ok = false, bytes = null;
  final bool ok;

  /// File size, when the server tells it.
  final int? bytes;
}

/// Checks that the file can be fetched, and downloads it. Replaceable, so tests need no phone and no network.
abstract class ApkDownloader {
  Future<ApkProbe> probe(Uri url);

  /// Starts the download in the background (Android's own download service: a progress notification, and a tap on the finished
  /// one opens the installer). Throws if it cannot be started.
  Future<void> start({required Uri url, required String fileName, required String title});
}

ApkDownloader apkDownloader = AndroidApkDownloader();

class AndroidApkDownloader implements ApkDownloader {
  @override
  Future<ApkProbe> probe(Uri url) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    try {
      final req = await client.headUrl(url).timeout(const Duration(seconds: 10));
      req.followRedirects = true;
      final res = await req.close().timeout(const Duration(seconds: 10));
      await res.drain<void>();
      if (res.statusCode != 200) return const ApkProbe.failed();
      return ApkProbe.ok(res.contentLength > 0 ? res.contentLength : null);
    } on Object {
      return const ApkProbe.failed();
    } finally {
      client.close(force: true);
    }
  }

  @override
  Future<void> start({required Uri url, required String fileName, required String title}) async {
    if (!Platform.isAndroid) throw UnsupportedError('Downloads from the app work on Android only.');
    final context = androidApplicationContext;

    // DownloadManager dm = (DownloadManager) context.getSystemService("download");
    final contextClass = JClass.forName('android/content/Context');
    final dm = contextClass.instanceMethodId('getSystemService', '(Ljava/lang/String;)Ljava/lang/Object;')(context, JObject.type, ['download'.toJString()]);

    // Uri uri = Uri.parse(url);
    final uriClass = JClass.forName('android/net/Uri');
    final uri = uriClass.staticMethodId('parse', '(Ljava/lang/String;)Landroid/net/Uri;')(uriClass, JObject.type, [url.toString().toJString()]);

    // Request r = new DownloadManager.Request(uri) ... in the public Downloads folder, with a notification at the end
    final reqClass = JClass.forName('android/app/DownloadManager\$Request');
    final request = reqClass.constructorId('(Landroid/net/Uri;)V')(reqClass, [uri]);
    const ret = 'Landroid/app/DownloadManager\$Request;';
    reqClass.instanceMethodId('setTitle', '(Ljava/lang/CharSequence;)$ret')(request, JObject.type, [title.toJString()]);
    reqClass.instanceMethodId('setDescription', '(Ljava/lang/CharSequence;)$ret')(request, JObject.type, ['Olimpin'.toJString()]);
    reqClass.instanceMethodId('setMimeType', '(Ljava/lang/String;)$ret')(request, JObject.type, ['application/vnd.android.package-archive'.toJString()]);
    // 1 = VISIBILITY_VISIBLE_NOTIFY_COMPLETED: progress while it runs, and a notification when it is done
    reqClass.instanceMethodId('setNotificationVisibility', '(I)$ret')(request, JObject.type, [JValueInt(1)]);
    reqClass.instanceMethodId('setDestinationInExternalPublicDir', '(Ljava/lang/String;Ljava/lang/String;)$ret')(request, JObject.type, ['Download'.toJString(), fileName.toJString()]);

    // dm.enqueue(r)
    final dmClass = JClass.forName('android/app/DownloadManager');
    final id = dmClass.instanceMethodId('enqueue', '(Landroid/app/DownloadManager\$Request;)J')(dm, jlong.type, [request]);
    if (id <= 0) throw StateError('The download was not accepted.');
  }
}
