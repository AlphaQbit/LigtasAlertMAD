import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

@JS('document')
external JSObject get _document;

Future<void>? _loading;
void Function()? _onAuthFailure;
bool _authFailed = false;

/// Load only on picker entry; an absent/blocked SDK never delays runApp.
Future<void> prepareMaps(void Function() onAuthFailure) {
  _onAuthFailure = onAuthFailure;
  if (_authFailed) {
    return Future.error(StateError('Google Maps authorization failed.'));
  }
  return _loading ??= _load();
}

Future<void> _load() async {
  const key = String.fromEnvironment('GOOGLE_MAPS_WEB_KEY');
  if (key.trim().isEmpty) {
    throw StateError('Google Maps is not configured. Set GOOGLE_MAPS_WEB_KEY.');
  }
  final ready = Completer<void>();
  void fail() {
    if (!ready.isCompleted) {
      ready.completeError(StateError('Google Maps could not be loaded.'));
    }
  }

  globalContext.setProperty(
    'gm_authFailure'.toJS,
    (() {
      _authFailed = true;
      fail();
      _onAuthFailure?.call();
    }).toJS,
  );
  globalContext.setProperty(
    'ligtasMapsReady'.toJS,
    (() {
      if (!ready.isCompleted) ready.complete();
    }).toJS,
  );
  final script = _document.callMethod<JSObject>(
    'createElement'.toJS,
    'script'.toJS,
  );
  final url = Uri.https('maps.googleapis.com', '/maps/api/js', {
    'key': key,
    'loading': 'async',
    'callback': 'ligtasMapsReady',
    'libraries': 'marker',
  });
  script.setProperty('src'.toJS, url.toString().toJS);
  script.setProperty('async'.toJS, true.toJS);
  script.setProperty('onerror'.toJS, ((JSAny? _) => fail()).toJS);
  _document
      .getProperty<JSObject>('head'.toJS)
      .callMethod<JSAny?>('appendChild'.toJS, script);
  await ready.future.timeout(const Duration(seconds: 15));
}
