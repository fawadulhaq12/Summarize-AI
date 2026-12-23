enum StudyPushFailure implements Exception {
  unsupported(
    'Use Chrome on a secure site or localhost to receive browser reminders.',
  ),
  blocked('Allow notifications in Chrome Site settings, then choose Retry.'),
  permissionRequired('Choose Retry and allow notifications when Chrome asks.'),
  serviceUnavailable(
    'The browser reminder service could not be reached. Check the local backend and try again.',
  ),
  registrationFailed(
    'Chrome could not register this device for reminders. Try again.',
  );

  const StudyPushFailure(this.message);
  final String message;
}
