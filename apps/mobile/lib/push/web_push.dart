import '../api/api_client.dart';
import '../domain/push_prompt.dart';
import 'browser_push_stub.dart' if (dart.library.js_interop) 'browser_push_web.dart';

/// Web Push for the app opened in a browser, such as the owner's iPhone (ADR 0030).
/// On Android the app has no Web Push, and [prompt] is always [PushPrompt.hidden].
class WebPush {
  WebPush(this._api);
  final ApiClient _api;
  final _browser = BrowserPush();

  Future<PushPrompt> prompt() async {
    final pushApi = _browser.pushApi;
    final permission = pushApi ? _browser.permission : 'default';
    final current = pushApi ? await _browser.subscription() : null;
    // The row may be gone (a failed save, or removed after the push service refused it) while the browser
    // still holds the subscription, so it is saved again on each visit.
    if (current != null && permission == 'granted') await _save(current).catchError((_) {});
    return pushPrompt(pushApi: pushApi, isIos: _browser.isIos, permission: permission, subscribed: current != null);
  }

  /// Asks for permission first: Safari only shows the question right after a tap.
  /// Returns false when the user said no.
  Future<bool> enable() async {
    if (!await _browser.requestPermission()) return false;
    final body = await _api.getJson('/push/public-key');
    final key = body['publicKey'] as String;
    await _save(await _browser.subscribe(key));
    return true;
  }

  Future<void> _save(BrowserSubscription s) =>
      _api.putJson('/push/subscription', {'endpoint': s.endpoint, 'p256dh': s.p256dh, 'auth': s.auth});

  /// On sign-out, so the next login on this phone doesn't get the previous one's notifications.
  Future<void> disable() async {
    if (!_browser.pushApi) return;
    final s = await _browser.subscription();
    if (s == null) return;
    // Browser first: offline, the row stays, but the push service refuses the next send and the API drops it.
    await _browser.unsubscribe();
    await _api.deleteJson('/push/subscription?endpoint=${Uri.encodeQueryComponent(s.endpoint)}');
  }
}

class BrowserSubscription {
  const BrowserSubscription(this.endpoint, this.p256dh, this.auth);
  final String endpoint;
  final String p256dh;
  final String auth;
}
