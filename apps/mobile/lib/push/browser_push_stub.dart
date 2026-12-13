import 'web_push.dart';

class BrowserPush {
  bool get pushApi => false;
  bool get isIos => false;
  String get permission => 'default';
  Future<bool> requestPermission() async => false;
  Future<BrowserSubscription?> subscription() async => null;
  Future<BrowserSubscription> subscribe(String publicKey) => throw UnsupportedError('Web Push');
  Future<void> unsubscribe() async {}
}
