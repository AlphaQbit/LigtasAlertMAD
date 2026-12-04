import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Device appearance preference, independent of the signed-in account.
class ThemeController extends ChangeNotifier {
  ThemeController({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  static const preferenceKey = 'ligtasalert.theme_mode';
  final FlutterSecureStorage _storage;
  ThemeMode _mode = ThemeMode.light;
  bool _saving = false;
  bool _disposed = false;

  ThemeMode get mode => _mode;
  bool get isDark => _mode == ThemeMode.dark;
  bool get saving => _saving;

  Future<void> load() async {
    String? saved;
    try {
      saved = await _storage.read(key: preferenceKey);
    } catch (_) {
      // An unavailable preference store must not prevent emergency app access.
    }
    if (_disposed) return;
    _mode = saved == 'dark' ? ThemeMode.dark : ThemeMode.light;
    notifyListeners();
  }

  /// Apply immediately; roll back and let Account report an unsuccessful save.
  Future<bool> setDark(bool dark) async {
    if (_saving || _disposed) return false;
    final previous = _mode;
    _mode = dark ? ThemeMode.dark : ThemeMode.light;
    _saving = true;
    notifyListeners();
    var saved = false;
    try {
      await _storage.write(key: preferenceKey, value: dark ? 'dark' : 'light');
      saved = true;
    } catch (_) {
      if (!_disposed) _mode = previous;
    } finally {
      if (!_disposed) {
        _saving = false;
        notifyListeners();
      }
    }
    return saved;
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

class ThemeScope extends InheritedNotifier<ThemeController> {
  const ThemeScope({
    super.key,
    required ThemeController controller,
    required super.child,
  }) : super(notifier: controller);

  static ThemeController? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ThemeScope>()?.notifier;
}
