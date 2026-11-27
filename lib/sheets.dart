import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'core.dart';

Future<void> _sheet(BuildContext context, WidgetBuilder builder) => showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF111A33),
      showDragHandle: true,
      isScrollControlled: true,
      builder: (c) => SafeArea(
        child: Padding(padding: const EdgeInsets.fromLTRB(24, 0, 24, 16), child: builder(c)),
      ),
    );

Widget _tile(IconData icon, String value, String label) => Expanded(
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 18, color: Colors.white54),
            const SizedBox(height: 10),
            Text(value, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w600)),
            Text(label, maxLines: 2, style: const TextStyle(fontSize: 12, color: Colors.white54)),
          ],
        ),
      ),
    );

Widget _card(Widget child) => Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Material(type: MaterialType.transparency, child: child),
    );

Future<void> showStats(BuildContext context) => _sheet(context, (c) {
      final week = store.week;
      final mins = [for (final d in week) store.secondsOn(d) / 60];
      final top = mins.fold<double>(1, (m, v) => v > m ? v : m);
      final days = MaterialLocalizations.of(c).narrowWeekdays;
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(c.tr('practice'), style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w600)),
          const SizedBox(height: 20),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _tile(Icons.local_fire_department_rounded, '${store.streak}', c.tr('streak')),
                const SizedBox(width: 10),
                _tile(Icons.timer_outlined, '${store.totalMinutes}', c.tr('minutes')),
                const SizedBox(width: 10),
                _tile(Icons.spa_outlined, '${store.sessions}', c.tr('sessions')),
              ],
            ),
          ),
          const SizedBox(height: 28),
          Text(c.tr('last7'), style: const TextStyle(fontSize: 15, color: Colors.white60)),
          const SizedBox(height: 14),
          if (store.sessions == 0)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 48),
              child: Center(child: Text(c.tr('empty'), style: const TextStyle(color: Colors.white38))),
            )
          else
            SizedBox(
              height: 170,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (var i = 0; i < 7; i++)
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Text(mins[i] > 0 ? '${mins[i].round()}' : '',
                              style: const TextStyle(fontSize: 11, color: Colors.white54)),
                          const SizedBox(height: 6),
                          Container(
                            height: 4 + 100 * mins[i] / top,
                            margin: const EdgeInsets.symmetric(horizontal: 8),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(8),
                              gradient: LinearGradient(
                                begin: Alignment.bottomCenter,
                                end: Alignment.topCenter,
                                colors: mins[i] > 0 ? store.pattern.colors : [Colors.white12, Colors.white12],
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            days[week[i].weekday % 7],
                            style: TextStyle(fontSize: 12, color: i == 6 ? Colors.white : Colors.white38),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
        ],
      );
    });

Future<void> showSettings(BuildContext context) => _sheet(
      context,
      (c) => StatefulBuilder(
        builder: (c, setSheet) {
          const pad = EdgeInsets.symmetric(horizontal: 16, vertical: 4);
          const sub = TextStyle(color: Colors.white54, height: 1.35);
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(c.tr('settings'), style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w600)),
              const SizedBox(height: 16),
              _card(SwitchListTile.adaptive(
                contentPadding: pad,
                title: Text(c.tr('haptics')),
                subtitle: Text(c.tr(Native.haptics ? 'haptics_d' : 'haptics_na'), style: sub),
                value: store.haptics && Native.haptics,
                activeTrackColor: const Color(0xFF5EEAD4),
                onChanged: Native.haptics ? (v) => setSheet(() => store.haptics = v) : null,
              )),
              const SizedBox(height: 12),
              _card(ListTile(
                contentPadding: pad,
                title: Text(c.tr('privacy')),
                subtitle: Text(c.tr('privacy_d'), style: sub),
                trailing: const Icon(Icons.open_in_new_rounded, size: 18, color: Colors.white38),
                onTap: () => launchUrl(Uri.parse(kPrivacyUrl), mode: LaunchMode.inAppBrowserView),
              )),
              const SizedBox(height: 12),
              _card(ListTile(
                contentPadding: pad,
                title: Text(c.tr('safety')),
                subtitle: Text(c.tr('safety_d'), style: sub),
              )),
              const SizedBox(height: 18),
              Center(
                child: Text(
                  '${c.tr('brand')} · ${c.tr('version')} $kVersion',
                  style: const TextStyle(fontSize: 12, color: Colors.white38),
                ),
              ),
            ],
          );
        },
      ),
    );

Future<void> showDone(BuildContext context, int secs, BreathPattern p) => _sheet(
      context,
      (c) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: p.colors),
            ),
            child: const Icon(Icons.check_rounded, size: 36, color: kInk),
          ),
          const SizedBox(height: 18),
          Text(c.tr('well_done'), style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          Text(
            '${secs >= 60 ? c.tr('min', (secs / 60).round()) : c.tr('sec', secs)} · ${c.tr('p_${p.id}')}',
            style: const TextStyle(fontSize: 15, color: Colors.white60),
          ),
          const SizedBox(height: 24),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _tile(Icons.local_fire_department_rounded, '${store.streak}', c.tr('streak')),
                const SizedBox(width: 10),
                _tile(Icons.timer_outlined, '${store.totalMinutes}', c.tr('minutes')),
              ],
            ),
          ),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            height: 54,
            child: FilledButton(
              onPressed: () => Navigator.pop(c),
              style: FilledButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: kInk,
                shape: const StadiumBorder(),
              ),
              child: Text(c.tr('done'), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
            ),
          ),
        ],
      ),
    );
