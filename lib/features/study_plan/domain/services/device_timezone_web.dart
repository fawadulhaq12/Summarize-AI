import 'dart:js_interop';

bool get isAndroidDevice => false;

@JS('Intl.DateTimeFormat')
external _DateTimeFormat _dateTimeFormat();

extension type _DateTimeFormat(JSObject _) implements JSObject {
  external _DateTimeOptions resolvedOptions();
}

extension type _DateTimeOptions(JSObject _) implements JSObject {
  external String? get timeZone;
}

String? browserTimezone() => _dateTimeFormat().resolvedOptions().timeZone;
