import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

const kVersion = '1.0.0';
const kPrivacyUrl = 'https://nafasapp.github.io/privacy.html';
const kInk = Color(0xFF0B1026);

late final PracticeStore store;

// Breathing patterns ----------------------------------------------------------

enum Phase { inhale, hold, exhale, rest }

class BreathStep {
  const BreathStep(this.phase, this.seconds);
  final Phase phase;
  final int seconds;
}

class BreathPattern {
  const BreathPattern(this.id, this.steps, this.colors);
  final String id;
  final List<BreathStep> steps;
  final List<Color> colors;

  String get rhythm => steps.map((s) => s.seconds).join('·');
  int get cycle => steps.fold(0, (sum, s) => sum + s.seconds);
}

const patterns = [
  BreathPattern('calm', [BreathStep(Phase.inhale, 4), BreathStep(Phase.exhale, 6)],
      [Color(0xFF7DD3FC), Color(0xFF5EEAD4)]),
  BreathPattern(
      'box',
      [
        BreathStep(Phase.inhale, 4),
        BreathStep(Phase.hold, 4),
        BreathStep(Phase.exhale, 4),
        BreathStep(Phase.rest, 4),
      ],
      [Color(0xFFA5B4FC), Color(0xFFC4B5FD)]),
  BreathPattern('balance', [BreathStep(Phase.inhale, 5), BreathStep(Phase.exhale, 5)],
      [Color(0xFF86EFAC), Color(0xFF5EEAD4)]),
  BreathPattern(
      'sleep',
      [BreathStep(Phase.inhale, 4), BreathStep(Phase.hold, 7), BreathStep(Phase.exhale, 8)],
      [Color(0xFFC4B5FD), Color(0xFFF0ABFC)]),
];

const durations = [1, 3, 5, 10];

// Local practice history (stays on the device) --------------------------------

class PracticeStore extends ChangeNotifier {
  PracticeStore._(this._prefs) {
    final raw = _prefs.getString('days');
    if (raw != null) _days.addAll(Map<String, int>.from(jsonDecode(raw) as Map));
  }

  static Future<PracticeStore> load() async => PracticeStore._(await SharedPreferences.getInstance());

  final SharedPreferences _prefs;
  final Map<String, int> _days = {};

  int get sessions => _prefs.getInt('sessions') ?? 0;
  bool get haptics => _prefs.getBool('haptics') ?? true;
  int get minutes => _prefs.getInt('minutes') ?? 3;
  BreathPattern get pattern =>
      patterns.firstWhere((p) => p.id == _prefs.getString('pattern'), orElse: () => patterns.first);

  set haptics(bool v) {
    _prefs.setBool('haptics', v);
    notifyListeners();
  }

  set minutes(int v) {
    _prefs.setInt('minutes', v);
    notifyListeners();
  }

  set pattern(BreathPattern p) {
    _prefs.setString('pattern', p.id);
    notifyListeners();
  }

  static DateTime day([int back = 0]) {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day - back);
  }

  static String _key(DateTime d) => '${d.year}-${d.month}-${d.day}';
  int secondsOn(DateTime d) => _days[_key(d)] ?? 0;

  /// The last seven days, oldest first.
  List<DateTime> get week => [for (var i = 6; i >= 0; i--) day(i)];
  int get weekMinutes => (week.fold(0, (s, d) => s + secondsOn(d)) / 60).round();
  int get totalMinutes => (_days.values.fold(0, (s, v) => s + v) / 60).round();

  int get streak {
    final back = secondsOn(day()) > 0 ? 0 : 1;
    var n = 0;
    while (secondsOn(day(back + n)) > 0) {
      n++;
    }
    return n;
  }

  void record(int seconds) {
    final k = _key(day());
    _days[k] = (_days[k] ?? 0) + seconds;
    _prefs.setString('days', jsonEncode(_days));
    _prefs.setInt('sessions', sessions + 1);
    notifyListeners();
  }

  /// Sample history used only for App Store screenshots (`--dart-define=DEMO=true`).
  void seedDemo() {
    const mins = [6, 3, 10, 5, 3, 8, 5];
    final w = week;
    for (var i = 0; i < 7; i++) {
      _days[_key(w[i])] = mins[i] * 60;
    }
    _prefs.setString('days', jsonEncode(_days));
    _prefs.setInt('sessions', 23);
  }
}

// Native bridge: Core Haptics guidance and keeping the screen awake ------------

class Native {
  static const _channel = MethodChannel('nafas/native');
  static bool haptics = false;

  static Future<void> init() async {
    try {
      haptics = await _channel.invokeMethod<bool>('supportsHaptics') ?? false;
    } catch (_) {
      haptics = false;
    }
  }

  static void breath(Phase phase, int seconds) => _channel
      .invokeMethod<void>('breath', {'phase': phase.name, 'seconds': seconds.toDouble()}).ignore();
  static void stop() => _channel.invokeMethod<void>('stop').ignore();
  static void keepAwake(bool on) => _channel.invokeMethod<void>('keepAwake', {'on': on}).ignore();
}

// Strings (English, Arabic, French) -------------------------------------------

const _strings = <String, Map<String, String>>{
  'en': {
    'brand': 'nafas',
    'start': 'Start',
    'end': 'End',
    'done': 'Done',
    'inhale': 'Breathe in',
    'hold': 'Hold',
    'exhale': 'Breathe out',
    'p_calm': 'Calm',
    'p_calm_d': 'Longer exhales to help you unwind.',
    'p_box': 'Box',
    'p_box_d': 'An even four-part rhythm to steady your focus.',
    'p_balance': 'Balance',
    'p_balance_d': 'Equal, gentle breaths to find your center.',
    'p_sleep': 'Sleep',
    'p_sleep_d': 'A slow 4-7-8 rhythm to wind down at night.',
    'min': '{n} min',
    'sec': '{n} sec',
    'week': '{n} min this week',
    'hint': 'Follow the circle and breathe gently.',
    'hint_h': 'Follow the circle, or close your eyes and feel the rhythm.',
    'well_done': 'Well done',
    'streak': 'Day streak',
    'minutes': 'Minutes',
    'sessions': 'Sessions',
    'practice': 'Your practice',
    'last7': 'Last 7 days',
    'empty': 'Your first session will appear here.',
    'settings': 'Settings',
    'haptics': 'Haptic guidance',
    'haptics_d': 'Feel each breath through gentle vibrations.',
    'haptics_na': 'Vibrations aren’t available on this device.',
    'privacy': 'Privacy policy',
    'privacy_d': 'Nafas collects no data. Your practice history stays on this device.',
    'safety': 'Good to know',
    'safety_d':
        'Nafas is a relaxation aid, not a medical device. If you feel lightheaded, stop and breathe normally.',
    'version': 'Version',
  },
  'ar': {
    'brand': 'نفَس',
    'start': 'ابدأ',
    'end': 'إنهاء',
    'done': 'تم',
    'inhale': 'شهيق',
    'hold': 'احبس النفَس',
    'exhale': 'زفير',
    'p_calm': 'هدوء',
    'p_calm_d': 'زفير أطول يساعدك على الاسترخاء.',
    'p_box': 'مربّع',
    'p_box_d': 'إيقاع متوازن من أربع مراحل يثبّت تركيزك.',
    'p_balance': 'توازن',
    'p_balance_d': 'أنفاس متساوية وهادئة تعيد إليك توازنك.',
    'p_sleep': 'نوم',
    'p_sleep_d': 'إيقاع 4-7-8 بطيء لتهدأ قبل النوم.',
    'min': '{n} د',
    'sec': '{n} ث',
    'week': '{n} د هذا الأسبوع',
    'hint': 'اتّبع الدائرة وتنفّس بهدوء.',
    'hint_h': 'اتّبع الدائرة، أو أغمض عينيك واشعر بالإيقاع.',
    'well_done': 'أحسنت',
    'streak': 'أيام متتالية',
    'minutes': 'دقائق',
    'sessions': 'جلسات',
    'practice': 'ممارستك',
    'last7': 'آخر 7 أيام',
    'empty': 'ستظهر جلستك الأولى هنا.',
    'settings': 'الإعدادات',
    'haptics': 'الإرشاد بالاهتزاز',
    'haptics_d': 'اشعر بكل نفَس عبر اهتزازات لطيفة.',
    'haptics_na': 'الاهتزاز غير متاح على هذا الجهاز.',
    'privacy': 'سياسة الخصوصية',
    'privacy_d': 'لا يجمع نفَس أي بيانات. يبقى سجل ممارستك على هذا الجهاز فقط.',
    'safety': 'معلومة مهمة',
    'safety_d': 'نفَس أداة للاسترخاء وليس جهازاً طبياً. إذا شعرت بدوار، توقّف وتنفّس بشكل طبيعي.',
    'version': 'الإصدار',
  },
  'fr': {
    'brand': 'nafas',
    'start': 'Commencer',
    'end': 'Terminer',
    'done': 'Terminé',
    'inhale': 'Inspirez',
    'hold': 'Retenez',
    'exhale': 'Expirez',
    'p_calm': 'Calme',
    'p_calm_d': 'Des expirations plus longues pour vous détendre.',
    'p_box': 'Carré',
    'p_box_d': 'Un rythme régulier en quatre temps pour rester concentré.',
    'p_balance': 'Équilibre',
    'p_balance_d': 'Des respirations égales et douces pour vous recentrer.',
    'p_sleep': 'Sommeil',
    'p_sleep_d': 'Un rythme lent 4-7-8 pour vous apaiser le soir.',
    'min': '{n} min',
    'sec': '{n} s',
    'week': '{n} min cette semaine',
    'hint': 'Suivez le cercle et respirez doucement.',
    'hint_h': 'Suivez le cercle, ou fermez les yeux et ressentez le rythme.',
    'well_done': 'Bravo',
    'streak': 'Jours de suite',
    'minutes': 'Minutes',
    'sessions': 'Séances',
    'practice': 'Votre pratique',
    'last7': '7 derniers jours',
    'empty': 'Votre première séance apparaîtra ici.',
    'settings': 'Réglages',
    'haptics': 'Guidage haptique',
    'haptics_d': 'Ressentez chaque respiration grâce à de douces vibrations.',
    'haptics_na': 'Les vibrations ne sont pas disponibles sur cet appareil.',
    'privacy': 'Confidentialité',
    'privacy_d': 'Nafas ne collecte aucune donnée. Votre historique reste sur cet appareil.',
    'safety': 'Bon à savoir',
    'safety_d':
        'Nafas est une aide à la relaxation, pas un dispositif médical. En cas d’étourdissement, arrêtez et respirez normalement.',
    'version': 'Version',
  },
};

extension Tr on BuildContext {
  String tr(String key, [Object? n]) {
    final lang = Localizations.localeOf(this).languageCode;
    final s = _strings[lang]?[key] ?? _strings['en']![key] ?? key;
    return n == null ? s : s.replaceAll('{n}', '$n');
  }
}
