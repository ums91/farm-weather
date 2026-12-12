import 'dart:convert';
import 'dart:html' as html;
import 'package:shared_preferences/shared_preferences.dart';

/// Sound effects and haptic feedback. The sounds are synthesised in `web/fx_engine.html`,
/// which lives in a hidden frame so the Flutter code only has to post short messages.
class FarmFx {
  static bool sound = true;
  static bool haptics = true;
  static html.IFrameElement? _frame;
  static bool _ready = false;

  static Future<void> init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      sound = prefs.getBool('fx_sound') ?? true;
      haptics = prefs.getBool('fx_haptics') ?? true;
    } catch (_) {
      // Fall back to the defaults if storage is unavailable.
    }
    if (_frame != null) return;
    final body = html.document.body;
    if (body == null) return;
    final frame = html.IFrameElement()
      ..src = 'fx_engine.html'
      ..title = 'Sound effects'
      ..setAttribute('aria-hidden', 'true')
      ..style.position = 'fixed'
      ..style.width = '0'
      ..style.height = '0'
      ..style.border = '0'
      ..style.opacity = '0'
      ..style.pointerEvents = 'none';
    frame.onLoad.listen((_) => _ready = true);
    body.append(frame);
    _frame = frame;
  }

  static Future<void> setSound(bool value) async {
    sound = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('fx_sound', value);
  }

  static Future<void> setHaptics(bool value) async {
    haptics = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('fx_haptics', value);
  }

  /// Plays one of: tap, tab, water, feed, harvest, coin, level, error.
  static void play(String name) {
    if (!_ready || (!sound && !haptics)) return;
    _frame?.contentWindow?.postMessage('fx:${jsonEncode({'name': name, 'sound': sound, 'haptic': haptics})}', '*');
  }
}
