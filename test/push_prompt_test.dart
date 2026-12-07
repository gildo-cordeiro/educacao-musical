import 'package:escola_musica/domain/push_prompt.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  PushPrompt prompt({bool pushApi = true, bool isIos = false, String permission = 'default', bool subscribed = false}) =>
      pushPrompt(pushApi: pushApi, isIos: isIos, permission: permission, subscribed: subscribed);

  test('Android app and browsers without Web Push show nothing', () {
    expect(prompt(pushApi: false), PushPrompt.hidden);
  });

  test('iPhone in a Safari tab is told to add the app to the home screen', () {
    expect(prompt(pushApi: false, isIos: true), PushPrompt.addToHomeScreen);
  });

  test('offers to turn notifications on until this browser is subscribed', () {
    expect(prompt(), PushPrompt.enable);
    expect(prompt(permission: 'granted'), PushPrompt.enable);
    expect(prompt(permission: 'granted', subscribed: true), PushPrompt.hidden);
  });

  test('a refusal points to the phone settings', () {
    expect(prompt(permission: 'denied', isIos: true), PushPrompt.blocked);
  });
}
