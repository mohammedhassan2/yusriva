import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as locations;
import 'package:timezone/timezone.dart' as zones;

import 'domain.dart';
import 'l10n/generated/strings.dart';
import 'reminder_plan.dart';
import 'storage.dart';

const _log = 'log';
const _zero = 'zero';

Locale workspaceLocale(Preferences prefs, List<Locale> deviceLocales) {
  final requested = prefs.language;
  if (requested != null) return Locale(requested);
  for (final locale in deviceLocales) {
    if (supportedLanguages.contains(locale.languageCode)) {
      return Locale(locale.languageCode);
    }
  }
  return const Locale('en');
}

ReminderTarget? notificationTarget(NotificationResponse response) {
  try {
    final source = response.payload?.isNotEmpty == true
        ? response.payload
        : response.actionId;
    if (source == null || source.isEmpty) return null;
    return ReminderTarget.fromJson(
      (jsonDecode(source) as Record)['target'] as Record,
    );
  } catch (_) {
    return null;
  }
}

@pragma('vm:entry-point')
void notificationInBackground(NotificationResponse response) async {
  if (response.actionId != _zero) return;
  final target = notificationTarget(response);
  if (target == null) return;
  WidgetsFlutterBinding.ensureInitialized();
  DartPluginRegistrant.ensureInitialized();
  try {
    final store = await LocalStore.open();
    final state = await store.change(
      (old) => target.logZero(old, DateTime.now()),
    );
    if (target.resolve(state)?.loggedAt != null) {
      // Remove only review and follow-ups. Keep start and end reminders.
      final plugin = FlutterLocalNotificationsPlugin();
      for (final slot in [3, 5, 6]) {
        await plugin.cancel(id: target.sessionId * 8 + slot);
      }
    }
  } catch (error, stack) {
    debugPrint('Yusriva notification action: $error\n$stack');
  }
}

class Notifications {
  final _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;
  String? _locale;
  Future<void> _tail = Future.value();
  final _linuxTimers = <int, Timer>{};
  final _windowsPending = <int, String>{};
  Set<int> _visibleLinux = {};
  Timer? _linuxRefresh;

  bool get linux => Platform.isLinux;

  Future<NotificationResponse?> initialize(
    Locale locale,
    void Function(NotificationResponse) receive,
  ) async {
    if (_ready && _locale == locale.languageCode) return null;
    final first = !_ready;
    final strings = lookupStrings(locale);
    final categories = [
      DarwinNotificationCategory(
        'review',
        actions: [
          DarwinNotificationAction.plain(
            _log,
            strings.log,
            options: const {DarwinNotificationActionOption.foreground},
          ),
          DarwinNotificationAction.plain(
            _zero,
            strings.quickZero,
            options: Platform.isMacOS
                ? const {DarwinNotificationActionOption.foreground}
                : const {},
          ),
        ],
      ),
    ];
    final darwin = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestSoundPermission: false,
      requestBadgePermission: false,
      notificationCategories: categories,
    );
    await _plugin.initialize(
      settings: InitializationSettings(
        android: const AndroidInitializationSettings('ic_yusriva_notification'),
        iOS: darwin,
        macOS: darwin,
        linux: LinuxInitializationSettings(defaultActionName: strings.log),
        windows: const WindowsInitializationSettings(
          appName: 'Yusriva',
          appUserModelId: 'Yusriva.Progress.Desktop',
          guid: '32824e28-eba8-4949-a42c-949e86a93c91',
        ),
      ),
      onDidReceiveNotificationResponse: receive,
      onDidReceiveBackgroundNotificationResponse: notificationInBackground,
    );
    _ready = true;
    _locale = locale.languageCode;
    if (!first) return null;
    locations.initializeTimeZones();
    final details = await _plugin.getNotificationAppLaunchDetails();
    return details?.didNotificationLaunchApp == true
        ? details?.notificationResponse
        : null;
  }

  bool isZero(NotificationResponse response) {
    if (response.actionId == _zero) return true;
    try {
      return (jsonDecode(response.actionId ?? '') as Record)['action'] == _zero;
    } catch (_) {
      return false;
    }
  }

  Future<bool> requestPermission({bool exact = false}) async {
    if (Platform.isAndroid) {
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()!;
      final allowed = await android.requestNotificationsPermission() ?? true;
      if (allowed && exact) await android.requestExactAlarmsPermission();
      return allowed;
    }
    if (Platform.isIOS) {
      return await _plugin
              .resolvePlatformSpecificImplementation<
                IOSFlutterLocalNotificationsPlugin
              >()
              ?.requestPermissions(alert: true, sound: true) ??
          false;
    }
    if (Platform.isMacOS) {
      return await _plugin
              .resolvePlatformSpecificImplementation<
                MacOSFlutterLocalNotificationsPlugin
              >()
              ?.requestPermissions(alert: true, sound: true) ??
          false;
    }
    return true;
  }

  Future<void> sync(Workspace state, Locale locale) {
    final operation = _tail.then((_) => _sync(state, locale));
    _tail = operation.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return operation;
  }

  Future<void> _sync(Workspace state, Locale locale) async {
    if (!_ready) return;
    final now = DateTime.now();
    final desired = planReminders(
      state,
      now,
      limit: Platform.isAndroid
          ? 360
          : Platform.isWindows
          ? 180
          : 60,
    );
    final strings = lookupStrings(locale);
    if (linux) {
      for (final timer in _linuxTimers.values) {
        timer.cancel();
      }
      _linuxTimers.clear();
      // Keep already visible alerts until their session changes or is logged.
      final stillValid = _visibleLinux.where((id) {
        final session = state.sessions[id ~/ 8];
        final kind = id % 8;
        return session != null &&
            state.prefs.notifications &&
            state.projects[session.projectId]?.status == ProjectStatus.active &&
            (kind < 3 || session.loggedAt == null);
      }).toSet();
      for (final id in _visibleLinux.difference(stillValid)) {
        await _plugin.cancel(id: id);
      }
      _visibleLinux = stillValid;
      for (final reminder in desired) {
        _linuxTimers[reminder.id] = Timer(
          reminder.at.difference(now),
          () async {
            _linuxTimers.remove(reminder.id);
            final payload = _payload(state, reminder, strings, '');
            try {
              await _plugin.show(
                id: reminder.id,
                title: strings.reminderTitle(reminder.project.name),
                body: _body(reminder, strings, state.prefs),
                payload: payload,
                notificationDetails: _details(
                  reminder,
                  state.prefs,
                  strings,
                  payload: payload,
                ),
              );
              _visibleLinux.add(reminder.id);
            } catch (error) {
              debugPrint('Yusriva Linux reminder: $error');
            }
          },
        );
      }
      _linuxRefresh?.cancel();
      _linuxRefresh = Timer(const Duration(minutes: 5), () {
        unawaited(
          sync(state, locale).catchError((Object error) {
            debugPrint('Yusriva reminder refresh: $error');
          }),
        );
      });
      return;
    }
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    final exact = await android?.canScheduleExactNotifications() ?? false;
    final pending = await _plugin.pendingNotificationRequests();
    if (desired.isEmpty) {
      for (final former in pending) {
        await _plugin.cancel(id: former.id);
      }
      _windowsPending.clear();
      return;
    }
    var zone = zones.UTC;
    try {
      zone = zones.getLocation(
        (await FlutterTimezone.getLocalTimezone()).identifier,
      );
    } catch (error) {
      // UTC conversion below preserves the instant even if an IANA ID is unavailable.
      debugPrint('Yusriva time zone: $error');
    }
    final payloads = {
      for (final reminder in desired)
        reminder.id: _payload(state, reminder, strings, '${zone.name}:$exact'),
    };
    final unchanged = <int>{};
    _windowsPending.removeWhere((id, _) => !payloads.containsKey(id));
    for (final former in pending) {
      if (payloads[former.id] != null &&
          payloads[former.id] ==
              (former.payload ?? _windowsPending[former.id])) {
        unchanged.add(former.id);
      } else {
        await _plugin.cancel(id: former.id);
        _windowsPending.remove(former.id);
      }
    }
    for (final reminder in desired) {
      if (unchanged.contains(reminder.id) ||
          !reminder.at.isAfter(DateTime.now())) {
        continue;
      }
      final payload = payloads[reminder.id]!;
      await _plugin.zonedSchedule(
        id: reminder.id,
        scheduledDate: zones.TZDateTime.from(reminder.at, zone),
        title: strings.reminderTitle(reminder.project.name),
        body: _body(reminder, strings, state.prefs),
        notificationDetails: _details(
          reminder,
          state.prefs,
          strings,
          payload: payload,
        ),
        androidScheduleMode: exact
            ? AndroidScheduleMode.exactAllowWhileIdle
            : AndroidScheduleMode.inexactAllowWhileIdle,
        payload: payload,
      );
      if (Platform.isWindows) _windowsPending[reminder.id] = payload;
    }
  }

  String _payload(
    Workspace state,
    Reminder reminder,
    Strings strings,
    String platformStamp,
  ) => jsonEncode({
    'target': ReminderTarget.forSession(state, reminder.session).toJson(),
    'at': reminder.at.millisecondsSinceEpoch,
    'language': strings.localeName,
    'title': reminder.project.name,
    'body': _body(reminder, strings, state.prefs),
    'lead': state.prefs.lead,
    'sound': state.prefs.sound,
    'vibration': state.prefs.vibration,
    'clock': platformStamp,
  });

  String _body(Reminder reminder, Strings s, Preferences prefs) =>
      switch (reminder.kind) {
        ReminderKind.prepare => s.prepareBody(prefs.lead.toString()),
        ReminderKind.start => s.startBody,
        ReminderKind.end => s.endBody,
        ReminderKind.review => s.reviewBody,
        ReminderKind.followUp =>
          reminder.follow == 1 ? s.followBody : s.followLater,
      };

  NotificationDetails _details(
    Reminder reminder,
    Preferences prefs,
    Strings s, {
    required String payload,
  }) {
    final review = reminder.actionable;
    final name = reminderKindLabel(s, reminder.kind);
    final channel =
        'yusriva_v1_${reminder.kind.name}_${s.localeName}_${prefs.sound}_${prefs.vibration}';
    final darwin = DarwinNotificationDetails(
      categoryIdentifier: review ? 'review' : null,
      presentSound: prefs.sound,
    );
    return NotificationDetails(
      android: AndroidNotificationDetails(
        channel,
        name,
        importance: Importance.high,
        priority: Priority.high,
        playSound: prefs.sound,
        enableVibration: prefs.vibration,
        actions: review
            ? [
                AndroidNotificationAction(
                  _log,
                  s.log,
                  showsUserInterface: true,
                ),
                AndroidNotificationAction(_zero, s.quickZero),
              ]
            : null,
      ),
      iOS: darwin,
      macOS: darwin,
      windows: WindowsNotificationDetails(
        audio: prefs.sound ? null : WindowsNotificationAudio.silent(),
        actions: review && Platform.isWindows
            ? [
                WindowsAction(content: s.log, arguments: payload),
                WindowsAction(
                  content: s.quickZero,
                  arguments: jsonEncode({
                    ...jsonDecode(payload) as Record,
                    'action': _zero,
                  }),
                ),
              ]
            : const [],
      ),
      linux: LinuxNotificationDetails(
        suppressSound: !prefs.sound,
        actions: review
            ? [
                LinuxNotificationAction(key: _log, label: s.log),
                LinuxNotificationAction(key: _zero, label: s.quickZero),
              ]
            : const [],
      ),
    );
  }

  void dispose() {
    _linuxRefresh?.cancel();
    for (final timer in _linuxTimers.values) {
      timer.cancel();
    }
  }
}

String reminderKindLabel(Strings s, ReminderKind kind) => switch (kind) {
  ReminderKind.prepare => s.prepare,
  ReminderKind.start => s.startReminder,
  ReminderKind.end => s.endReminder,
  ReminderKind.review => s.reviewReminder,
  ReminderKind.followUp => s.followReminder,
};
