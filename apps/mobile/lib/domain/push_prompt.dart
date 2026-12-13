/// What the owner's home shows about notifications (issue #32, ADR 0030).
enum PushPrompt {
  /// Nothing to show: already on, or a platform without Web Push (the Android app).
  hidden,

  /// iPhone in a Safari tab: notifications only exist for the app opened from the home screen icon.
  addToHomeScreen,
  enable,

  /// The user said no; only the phone's settings can undo it.
  blocked,
}

/// [permission] is the browser's `Notification.permission`: `default`, `granted` or `denied`.
PushPrompt pushPrompt({
  required bool pushApi,
  required bool isIos,
  required String permission,
  required bool subscribed,
}) {
  if (!pushApi) return isIos ? PushPrompt.addToHomeScreen : PushPrompt.hidden;
  if (permission == 'denied') return PushPrompt.blocked;
  if (permission == 'granted' && subscribed) return PushPrompt.hidden;
  return PushPrompt.enable;
}
