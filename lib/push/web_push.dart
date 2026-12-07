import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/push_prompt.dart';
import 'browser_push_stub.dart' if (dart.library.js_interop) 'browser_push_web.dart';

/// Web Push for the app opened in a browser, such as the owner's iPhone (ADR 0030).
/// On Android the app has no Web Push, and [prompt] is always [PushPrompt.hidden].
class WebPush {
  WebPush(this._client);
  final SupabaseClient _client;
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
    final response = await _client.functions.invoke('push-notifications', body: {'action': 'public-key'});
    final key = (response.data as Map)['public_key'] as String;
    await _save(await _browser.subscribe(key));
    return true;
  }

  Future<void> _save(BrowserSubscription s) => _client.rpc('save_push_subscription', params: {
        'p_endpoint': s.endpoint,
        'p_p256dh': s.p256dh,
        'p_auth': s.auth,
      });

  /// On sign-out, so the next login on this phone doesn't get the previous one's notifications.
  Future<void> disable() async {
    if (!_browser.pushApi) return;
    final s = await _browser.subscription();
    if (s == null) return;
    // Browser first: offline, the row stays, but the push service refuses the next send and the function drops it.
    await _browser.unsubscribe();
    await _client.rpc('delete_push_subscription', params: {'p_endpoint': s.endpoint});
  }
}

class BrowserSubscription {
  const BrowserSubscription(this.endpoint, this.p256dh, this.auth);
  final String endpoint;
  final String p256dh;
  final String auth;
}
