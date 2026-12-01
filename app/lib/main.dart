import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'domain.dart';
import 'editors.dart';
import 'l10n/generated/strings.dart';
import 'notifications.dart';
import 'reports.dart';
import 'settings.dart';
import 'storage.dart';
import 'ui.dart';
import 'workspace_views.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const Yusriva());
}

enum _Section { today, projects, reports, settings }

class Yusriva extends StatefulWidget {
  const Yusriva({super.key, this.localStore, this.systemReminders = true});
  final LocalStore? localStore;
  final bool systemReminders;

  @override
  State<Yusriva> createState() => _YusrivaState();
}

class _YusrivaState extends State<Yusriva> with WidgetsBindingObserver {
  final navigator = GlobalKey<NavigatorState>();
  final messenger = GlobalKey<ScaffoldMessengerState>();
  final notificationService = Notifications();
  LocalStore? store;
  Workspace? workspace;
  bool failed = false, reminderError = false;
  _Section section = _Section.today;
  int? openedProject;
  int? reportProject;
  bool reportFromProjects = false;
  Timer? ticker;
  DateTime now = DateTime.now();
  var ticks = 0;
  NotificationResponse? pendingLaunch;
  bool handlingNotification = false;

  BuildContext? get contentContext => navigator.currentContext;
  Preferences get prefs => workspace?.prefs ?? const Preferences();
  Locale get locale => workspaceLocale(
    prefs,
    WidgetsBinding.instance.platformDispatcher.locales,
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_load());
    _scheduleMinuteTick();
  }

  void _scheduleMinuteTick() {
    ticker?.cancel();
    final elapsed =
        DateTime.now().microsecondsSinceEpoch % Duration.microsecondsPerMinute;
    ticker = Timer(
      Duration(microseconds: Duration.microsecondsPerMinute - elapsed),
      () {
        if (!mounted) return;
        final time = DateTime.now();
        final changedZone =
            time.timeZoneOffset != now.timeZoneOffset ||
            time.timeZoneName != now.timeZoneName;
        setState(() => now = time);
        if (changedZone || ++ticks % 5 == 0) unawaited(_refresh());
        _scheduleMinuteTick();
      },
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    ticker?.cancel();
    notificationService.dispose();
    if (widget.localStore == null) unawaited(store?.database.close());
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _scheduleMinuteTick();
      unawaited(_refresh());
    }
  }

  @override
  void didChangeLocales(List<Locale>? locales) {
    if (mounted) setState(() {});
    unawaited(_sync());
  }

  Future<void> _load() async {
    if (mounted) setState(() => failed = false);
    try {
      store ??= widget.localStore ?? await LocalStore.open();
      final state = await store!.load();
      if (!mounted) return;
      setState(() => workspace = state);
      unawaited(_sync());
    } catch (error) {
      debugPrint('Yusriva local data: $error');
      if (mounted) setState(() => failed = true);
    }
  }

  Future<void> _refresh() async {
    if (workspace == null || store == null) return;
    try {
      final state = await store!.load();
      if (!mounted) return;
      setState(() {
        workspace = state;
        now = DateTime.now();
      });
      unawaited(_sync());
    } catch (error) {
      debugPrint('Yusriva refresh: $error');
    }
  }

  Future<void> _sync() async {
    if (!widget.systemReminders || workspace == null) return;
    try {
      final launchResponse = await notificationService.initialize(locale, (
        response,
      ) {
        unawaited(_receive(response));
      });
      if (!mounted) return;
      if (launchResponse != null) {
        pendingLaunch = launchResponse;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          final pending = pendingLaunch;
          pendingLaunch = null;
          if (pending != null && mounted) unawaited(_receive(pending));
        });
        WidgetsBinding.instance.ensureVisualUpdate();
      }
      await notificationService.sync(workspace!, locale);
      if (mounted && reminderError) setState(() => reminderError = false);
    } catch (error, stack) {
      debugPrint('Yusriva reminders: $error\n$stack');
      if (mounted && !reminderError) setState(() => reminderError = true);
    }
  }

  void _toast(String Function(Strings) text) {
    final s = lookupStrings(locale);
    messenger.currentState?.showSnackBar(SnackBar(content: Text(text(s))));
  }

  Future<bool> _change(
    Workspace Function(Workspace) update, {
    bool announce = false,
  }) async {
    try {
      final state = await store!.change(update);
      if (!mounted) return false;
      setState(() {
        workspace = state;
        now = DateTime.now();
      });
      if (announce) _toast((s) => s.saved);
      unawaited(_sync());
      return true;
    } catch (error) {
      debugPrint('Yusriva change: $error');
      if (mounted) _toast((s) => s.writeError);
      return false;
    }
  }

  void _select(_Section destination) => setState(() {
    section = destination;
    openedProject = null;
    reportProject = null;
    reportFromProjects = false;
  });
  void _openProject(int id) => setState(() {
    section = _Section.projects;
    openedProject = id;
    reportProject = null;
    reportFromProjects = false;
  });
  void _openProjectReport(int id) => setState(() {
    section = _Section.reports;
    reportProject = id;
    reportFromProjects = true;
  });
  void _backFromReport() => setState(() {
    section = _Section.projects;
    reportProject = null;
    reportFromProjects = false;
  });

  Future<void> _editProject(Project? project, {bool extend = false}) async {
    final context = contentContext;
    if (context == null) return;
    final draft = await editProject(context, project, extend: extend);
    if (draft == null || !mounted) return;
    final first = workspace!.projects.isEmpty;
    var id = draft.id;
    final saved = await _change((old) {
      if (id == 0) id = old.nextId;
      return old.saveProject(draft, DateTime.now());
    }, announce: project != null);
    if (!saved || !mounted) return;
    _openProject(id);
    if (first && prefs.notifications) unawaited(_permission(false));
  }

  Future<void> _projectAction(Project project, ProjectAction action) async {
    final context = contentContext;
    if (context == null) return;
    final s = context.strings;
    switch (action) {
      case ProjectAction.report:
        _openProjectReport(project.id);
      case ProjectAction.edit:
      case ProjectAction.extend:
        await _editProject(project, extend: action == ProjectAction.extend);
      case ProjectAction.pause:
      case ProjectAction.resume:
      case ProjectAction.finish:
      case ProjectAction.archive:
        final (status, confirmation) = switch (action) {
          ProjectAction.pause => (ProjectStatus.paused, null),
          ProjectAction.resume => (ProjectStatus.active, null),
          ProjectAction.finish => (ProjectStatus.finished, s.finishProject),
          ProjectAction.archive => (ProjectStatus.archived, s.archiveProject),
          _ => throw StateError('Project transition'),
        };
        if (confirmation != null &&
            !await confirm(
              context,
              confirmation,
              s.finishWarning,
              confirmation,
            )) {
          return;
        }
        if (!mounted) return;
        await _change(
          (old) => old.changeStatus(project.id, status, DateTime.now()),
          announce: true,
        );
      case ProjectAction.delete:
        if (!await confirm(
              context,
              s.deleteProject,
              s.deleteWarning,
              s.deleteProject,
            ) ||
            !mounted) {
          return;
        }
        if (await _change(
              (old) => old.removeProject(project.id),
              announce: true,
            ) &&
            mounted) {
          _select(_Section.projects);
        }
    }
  }

  Future<void> _sessionAction(Session session, SessionAction action) async {
    final context = contentContext;
    if (context == null) return;
    switch (action) {
      case SessionAction.log:
        final draft = await logSession(context, session);
        if (draft == null || !mounted) return;
        final stamp = DateTime.now();
        final ordered = workspace!.forProject(session.projectId);
        final index = ordered.indexWhere((item) => item.id == session.id);
        final returning =
            session.loggedAt == null &&
            index > 0 &&
            ordered.take(index).any((item) => item.loggedAt != null) &&
            ordered[index - 1].loggedAt == null &&
            ordered[index - 1].effective.endsAt.isBefore(stamp);
        if (await _change(
          (old) => old.updateSession(
            session.id,
            (item) => item.log(draft.actual, draft.percent, stamp),
          ),
        )) {
          if (!mounted) return;
          final percent = draft.percent;
          _toast(
            (s) => prefs.motivation && returning
                ? s.motivationReturn
                : prefs.motivation && (percent ?? 0) > 100
                ? s.motivationExceed
                : prefs.motivation && percent == 100
                ? s.motivationAchieve
                : s.saved,
          );
        }
      case SessionAction.plan:
        final value = await planSession(context, session);
        if (value == null || !mounted) return;
        await _change(
          (old) => old.updateSession(session.id, (item) => item.plan(value)),
          announce: true,
        );
      case SessionAction.move:
        final window = await moveSession(context, session);
        if (window == null || !mounted) return;
        await _change(
          (old) => old.updateSession(session.id, (item) => item.move(window)),
          announce: true,
        );
      case SessionAction.original:
        await _change(
          (old) => old.updateSession(session.id, (item) => item.move(null)),
          announce: true,
        );
    }
  }

  Future<void> _receive(NotificationResponse response) async {
    final target = notificationTarget(response);
    if (target == null || handlingNotification) return;
    handlingNotification = true;
    try {
      final state = await store!.load();
      if (!mounted) return;
      final session = target.resolve(state);
      if (session == null) return;
      if (notificationService.isZero(response)) {
        await _change(
          (old) => target.logZero(old, DateTime.now()),
          announce: session.loggedAt == null,
        );
      } else {
        setState(() => workspace = state);
        _openProject(session.projectId);
        await _sessionAction(session, SessionAction.log);
      }
    } catch (error) {
      debugPrint('Yusriva notification response: $error');
      if (mounted) _toast((s) => s.writeError);
    } finally {
      handlingNotification = false;
    }
  }

  Future<void> _permission(bool exact) async {
    if (!widget.systemReminders) return;
    try {
      await notificationService.initialize(
        locale,
        (response) => unawaited(_receive(response)),
      );
      final allowed = await notificationService.requestPermission(exact: exact);
      if (!mounted) return;
      if (!allowed) _toast((s) => s.permissionDenied);
      unawaited(_sync());
    } catch (error) {
      debugPrint('Yusriva notification permission: $error');
      if (mounted) _toast((s) => s.permissionDenied);
    }
  }

  Future<void> _export() async {
    try {
      final content = await store!.exportBackup();
      final path = await FilePicker.saveFile(
        fileName: 'yusriva-${encodeDay(dayOf(DateTime.now()))}.json',
        mimeType: 'application/json',
        bytes: content,
      );
      if (mounted && path != null) _toast((s) => s.backupDone);
    } catch (error) {
      debugPrint('Yusriva export: $error');
      if (mounted) _toast((s) => s.backupError);
    }
  }

  Future<void> _restore() async {
    try {
      final files = await FilePicker.pickFiles();
      if (files.isEmpty || !mounted) return;
      final bytes = BytesBuilder(copy: false);
      await for (final chunk in files.single.readAsByteStream()) {
        if (bytes.length + chunk.length > LocalStore.maxBackupBytes) {
          throw const FormatException('Backup size');
        }
        bytes.add(chunk);
      }
      final incoming = LocalStore.decodeBackup(bytes.takeBytes());
      final context = contentContext;
      if (!mounted || context == null || !context.mounted) return;
      final s = context.strings;
      if (!await confirm(
            context,
            s.restore,
            s.restoreWarning,
            s.continueLabel,
          ) ||
          !mounted) {
        return;
      }
      final restored = await store!.restore(incoming);
      if (!mounted) return;
      setState(() {
        workspace = restored;
        openedProject = null;
        reportProject = null;
        reportFromProjects = false;
        section = _Section.settings;
      });
      _toast((s) => s.saved);
      unawaited(_sync());
    } catch (error) {
      debugPrint('Yusriva restore: $error');
      if (mounted) _toast((s) => s.backupError);
    }
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Yusriva',
    debugShowCheckedModeBanner: false,
    navigatorKey: navigator,
    scaffoldMessengerKey: messenger,
    localizationsDelegates: const [
      Strings.delegate,
      EnglishNumberMaterialLocalizations(),
      ...GlobalMaterialLocalizations.delegates,
    ],
    supportedLocales: Strings.supportedLocales,
    locale: locale,
    theme: yusrivaTheme(Brightness.light, prefs.accent),
    darkTheme: yusrivaTheme(Brightness.dark, prefs.accent),
    themeMode: switch (prefs.appearance) {
      Appearance.system => ThemeMode.system,
      Appearance.light => ThemeMode.light,
      Appearance.dark => ThemeMode.dark,
    },
    home: Builder(builder: _buildHome),
  );

  Widget _buildHome(BuildContext context) {
    final s = context.strings;
    final state = workspace;
    if (state == null) {
      return Scaffold(
        body: Center(
          child: failed
              ? Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Mark(),
                      const SizedBox(height: 14),
                      Text(s.loadingError, textAlign: TextAlign.center),
                      const SizedBox(height: 14),
                      FilledButton(onPressed: _load, child: Text(s.retry)),
                    ],
                  ),
                )
              : const CircularProgressIndicator(),
        ),
      );
    }
    final project = state.projects[openedProject];
    final detail = section == _Section.projects ? project : null;
    final canReturnFromReport =
        section == _Section.reports && reportFromProjects;
    final wide = MediaQuery.sizeOf(context).width >= 840;
    final body = switch (section) {
      _Section.today => Dashboard(
        state: state,
        now: now,
        create: () => _editProject(null),
        openProject: _openProject,
        sessionAction: _sessionAction,
      ),
      _Section.projects when project != null => ProjectView(
        key: ValueKey(project.id),
        project: project,
        sessions: state.forProject(project.id),
        now: now,
        sessionAction: _sessionAction,
      ),
      _Section.projects => ProjectsView(
        state: state,
        open: _openProject,
        create: () => _editProject(null),
        projectAction: _projectAction,
      ),
      _Section.reports => ReportsPage(
        workspace: state,
        now: now,
        projectId: reportProject,
        onProjectChanged: (id) => setState(() => reportProject = id),
        back: canReturnFromReport ? _backFromReport : null,
        createProject: () => _editProject(null),
      ),
      _Section.settings => SettingsView(
        prefs: state.prefs,
        change: (values) => _change(
          (old) => old.copy(
            prefs: Preferences.fromJson({...old.prefs.toJson(), ...values}),
          ),
        ),
        permission: _permission,
        export: _export,
        restore: _restore,
        retryReminders: _sync,
        reminderError: reminderError,
        showTitle: wide,
      ),
    };
    final destinations = [
      (s.today, Icons.today_outlined, Icons.today),
      (s.projects, Icons.folder_outlined, Icons.folder),
      (s.reports, Icons.insert_chart_outlined, Icons.insert_chart),
      (s.settings, Icons.settings_outlined, Icons.settings),
    ];
    return PopScope(
      canPop: detail == null && !canReturnFromReport,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (canReturnFromReport) {
          _backFromReport();
        } else if (detail != null) {
          _select(_Section.projects);
        }
      },
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.keyN, control: true): () =>
              _editProject(null),
          const SingleActivator(LogicalKeyboardKey.keyN, meta: true): () =>
              _editProject(null),
        },
        child: Focus(
          autofocus: true,
          child: LayoutBuilder(
            builder: (context, box) {
              final projectHeader = detail == null
                  ? null
                  : ProjectHeader(
                      project: detail,
                      back: () => _select(_Section.projects),
                      onAction: (action) => _projectAction(detail, action),
                      compact: box.maxWidth < 600,
                      primary: !wide,
                      toolbarHeight: math.max(
                        68.0,
                        MediaQuery.textScalerOf(context).scale(36) + 12,
                      ),
                    );
              return Scaffold(
                appBar: wide
                    ? null
                    : projectHeader ??
                          AppBar(
                            titleSpacing: 18,
                            title: Row(
                              children: [
                                const Mark(size: 33),
                                const SizedBox(width: 9),
                                Text(
                                  section == _Section.settings
                                      ? s.settings
                                      : 'Yusriva',
                                  style: context.type.titleLarge,
                                ),
                              ],
                            ),
                          ),
                bottomNavigationBar: wide
                    ? null
                    : NavigationBar(
                        selectedIndex: section.index,
                        onDestinationSelected: (index) =>
                            _select(_Section.values[index]),
                        destinations: [
                          for (final (label, icon, active) in destinations)
                            NavigationDestination(
                              icon: Icon(icon),
                              selectedIcon: Icon(active),
                              label: label,
                            ),
                        ],
                      ),
                body: SafeArea(
                  child: Row(
                    children: [
                      if (wide) ...[
                        SizedBox(
                          width: 224,
                          child: Material(
                            color: context.colors.surfaceContainerLow,
                            child: ListView(
                              padding: const EdgeInsets.all(15),
                              children: [
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    8,
                                    14,
                                    8,
                                    32,
                                  ),
                                  child: Row(
                                    children: [
                                      const Mark(),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              'Yusriva',
                                              style: context.type.titleLarge,
                                            ),
                                            Text(
                                              s.tagline,
                                              style: context.type.bodySmall,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                for (final (i, destination)
                                    in destinations.indexed)
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 5),
                                    child: ListTile(
                                      selected: i == section.index,
                                      onTap: () => _select(_Section.values[i]),
                                      selectedTileColor:
                                          context.colors.secondaryContainer,
                                      selectedColor:
                                          context.colors.onSecondaryContainer,
                                      leading: Icon(
                                        i == section.index
                                            ? destination.$3
                                            : destination.$2,
                                      ),
                                      title: Text(destination.$1),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                        VerticalDivider(
                          width: 1,
                          color: context.colors.outlineVariant,
                        ),
                      ],
                      Expanded(
                        child: Column(
                          children: [
                            if (wide && projectHeader != null) projectHeader,
                            Expanded(
                              child: KeyedSubtree(
                                key: ValueKey((section, openedProject)),
                                child: body,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
