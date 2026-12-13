import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

import 'web_push.dart';

class BrowserPush {
  // Safari only has PushManager in the app opened from the home screen icon (iOS 16.4+).
  bool get pushApi =>
      globalContext.has('PushManager') && globalContext.has('Notification') &&
      web.window.navigator.has('serviceWorker');

  bool get isIos {
    final nav = web.window.navigator;
    // iPads report a Mac user agent, but Macs have no touch screen.
    return RegExp('iPhone|iPad|iPod').hasMatch(nav.userAgent) ||
        (nav.platform == 'MacIntel' && nav.maxTouchPoints > 1);
  }

  String get permission => web.Notification.permission;

  Future<bool> requestPermission() async =>
      (await web.Notification.requestPermission().toDart).toDart == 'granted';

  // Registered by web/flutter_bootstrap.js on every load; `ready` never completes without it.
  Future<web.PushManager> get _manager async =>
      (await web.window.navigator.serviceWorker.ready.toDart.timeout(const Duration(seconds: 10))).pushManager;

  Future<BrowserSubscription?> subscription() async {
    final s = await (await _manager).getSubscription().toDart;
    return s == null ? null : _read(s);
  }

  Future<BrowserSubscription> subscribe(String publicKey) async {
    final key = base64Url.decode(base64Url.normalize(publicKey));
    final s = await (await _manager)
        .subscribe(web.PushSubscriptionOptionsInit(userVisibleOnly: true, applicationServerKey: key.toJS))
        .toDart;
    return _read(s);
  }

  Future<void> unsubscribe() async {
    await (await (await _manager).getSubscription().toDart)?.unsubscribe().toDart;
  }

  BrowserSubscription _read(web.PushSubscription s) {
    String key(String name) =>
        base64Url.encode(Uint8List.view(s.getKey(name)!.toDart)).replaceAll('=', '');
    return BrowserSubscription(s.endpoint, key('p256dh'), key('auth'));
  }
}
