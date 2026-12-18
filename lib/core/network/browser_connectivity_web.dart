import 'package:web/web.dart' as web;

bool get browserIsOffline => !web.window.navigator.onLine;
