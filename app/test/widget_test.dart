import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yusriva/domain.dart';
import 'package:yusriva/l10n/generated/strings.dart';
import 'package:yusriva/main.dart';
import 'package:yusriva/storage.dart';
import 'package:yusriva/ui.dart';
import 'package:yusriva/workspace_views.dart';

import 'domain_test.dart' show draft;

class _MemoryStore extends Fake implements LocalStore {
  _MemoryStore(this.state);
  Workspace state;

  @override
  Future<Workspace> load() async => state;

  @override
  Future<Workspace> change(Workspace Function(Workspace) update) async =>
      state = update(state);
}

void main() {
  testWidgets(
    'Today highlights the ongoing session and shows confirmed outcomes',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 900);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      const language = Locale('en');
      final s = lookupStrings(language);
      var state = Workspace().saveProject(
        draft(name: 'Overnight focus', days: 1, start: 23 * 60, end: 60),
        DateTime(2026, 11, 1),
      );
      final session = state.sessions.values.single;
      final window = session.effective;
      final running = DateTime(2026, 11, 3, 0, 15);

      Future<void> show(DateTime now) async {
        await tester.pumpWidget(
          MaterialApp(
            locale: language,
            localizationsDelegates: const [
              Strings.delegate,
              EnglishNumberMaterialLocalizations(),
              ...GlobalMaterialLocalizations.delegates,
            ],
            supportedLocales: Strings.supportedLocales,
            home: Scaffold(
              body: Dashboard(
                state: state,
                now: now,
                create: () {},
                openProject: (_) {},
                sessionAction: (_, _) {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      await show(window.startsAt.subtract(const Duration(minutes: 1)));
      expect(find.text(s.planned), findsWidgets);
      expect(find.text(s.sessionOngoing), findsNothing);

      await show(running);
      expect(find.text(s.ongoingSessions), findsOneWidget);
      expect(find.text('Overnight focus'), findsOneWidget);
      expect(find.text(s.sessionOngoing), findsOneWidget);
      expect(find.text(s.sessionTimeLeft('45')), findsOneWidget);
      expect(find.text(s.noToday), findsNothing);

      await show(window.endsAt);
      expect(find.text(s.sessionOngoing), findsNothing);
      expect(find.text(s.sessionAwaitingProgress), findsWidgets);
      expect(find.text(s.sessionNoAchievement), findsNothing);

      for (final (percent, label) in <(double?, String)>[
        (0, s.sessionNoAchievement),
        (null, s.unrated),
        (40, s.sessionPartialAchievement),
        (100, s.sessionAchieved),
      ]) {
        state = state.updateSession(
          session.id,
          (item) => item.log('', percent, window.endsAt),
        );
        await show(window.endsAt);
        expect(find.text(label), findsOneWidget);
        expect(find.text(s.sessionAwaitingProgress), findsNothing);
      }
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('reports open globally and from project actions with a scope', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 900);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final before = DateTime(2026, 11, 1);
    var state = Workspace(prefs: const Preferences(language: 'en'))
        .saveProject(draft(name: 'Writing', days: 1), before)
        .saveProject(draft(name: 'Drawing', days: 1), before);
    final writing = state.projects.values.first;
    state = state.updateSession(
      state.forProject(writing.id).single.id,
      (s) => s.log('', 50, before),
    );
    final drawing = state.projects.values.last;
    state = state.updateSession(
      state.forProject(drawing.id).single.id,
      (s) => s.log('', 150, before),
    );
    final store = _MemoryStore(state);
    final scope = find.byType(DropdownButton<int>);
    final s = lookupStrings(const Locale('en'));
    await tester.pumpWidget(Yusriva(localStore: store, systemReminders: false));
    await tester.pumpAndSettle();
    await tester.tap(find.text(s.projects));
    await tester.pumpAndSettle();
    await tester.tap(find.text(writing.name));
    await tester.pumpAndSettle();
    expect(find.text(s.report), findsNothing);
    expect(find.text(s.reportTips), findsNothing);
    await tester.tap(find.byTooltip(s.projectActions));
    await tester.pumpAndSettle();
    await tester.tap(find.text(s.report));
    await tester.pumpAndSettle();
    expect(tester.widget<DropdownButton<int>>(scope).value, writing.id);
    expect(find.text(s.reportTipSmaller), findsOneWidget);
    expect(find.text(s.allSessions), findsNothing);

    await tester.tap(scope);
    await tester.pumpAndSettle();
    await tester.tap(find.text(s.allProjects).last);
    await tester.pumpAndSettle();
    expect(tester.widget<DropdownButton<int>>(scope).value, 0);
    expect(find.text(s.reportTipKeep), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text(writing.name), findsOneWidget);
    expect(find.text(s.allSessions), findsOneWidget);
    await tester.tap(find.text(s.reports));
    await tester.pumpAndSettle();
    expect(tester.widget<DropdownButton<int>>(scope).value, 0);
    expect(find.byType(BackButton), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'project actions and headers adapt in Arabic with English numbers',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 760);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      const name =
          'مشروع طويل الاسم للتأكد من ترتيب رأس الصفحة على الشاشات الصغيرة والكبيرة';
      final s = lookupStrings(const Locale('ar'));
      final before = DateTime(2026, 11, 1);
      final state = Workspace(prefs: const Preferences(language: 'ar'))
          .saveProject(draft(name: name), before);
      final appBar = find.byType(AppBar);
      final actions = find.byTooltip(s.projectActions);
      final title = find.text(name);
      final back = find.byType(BackButton);
      final reportItem = find.widgetWithText(MenuItemButton, s.report);
      await tester.pumpWidget(
        Yusriva(localStore: _MemoryStore(state), systemReminders: false),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text(s.projects));
      await tester.pumpAndSettle();
      await tester.tap(actions);
      await tester.pumpAndSettle();
      expect(reportItem, findsOneWidget);
      await tester.tap(reportItem);
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<DropdownButton<int>>(find.byType(DropdownButton<int>))
            .value,
        state.projects.values.single.id,
      );
      await tester.tap(back);
      await tester.pumpAndSettle();

      await tester.longPress(title);
      await tester.pumpAndSettle();
      expect(find.text(s.editProject), findsOneWidget);
      await tester.tap(reportItem);
      await tester.pumpAndSettle();
      await tester.tap(back);
      await tester.pumpAndSettle();
      final rightClick = await tester.startGesture(
        tester.getCenter(title),
        kind: PointerDeviceKind.mouse,
        buttons: kSecondaryMouseButton,
      );
      await rightClick.up();
      await tester.pumpAndSettle();
      expect(find.text(s.pauseProject), findsOneWidget);
      await tester.tap(reportItem);
      await tester.pumpAndSettle();
      await tester.tap(back);
      await tester.pumpAndSettle();

      await tester.tap(title);
      await tester.pumpAndSettle();
      expect(find.descendant(of: appBar, matching: title), findsOneWidget);
      expect(find.descendant(of: appBar, matching: back), findsOneWidget);
      expect(
        find.descendant(of: appBar, matching: find.text(s.active)),
        findsOneWidget,
      );
      expect(find.descendant(of: appBar, matching: actions), findsOneWidget);
      expect(tester.widget<Text>(title).overflow, TextOverflow.ellipsis);
      expect(
        tester.getCenter(back).dx,
        greaterThan(tester.getCenter(title).dx),
      );
      expect(
        tester.getCenter(actions).dx,
        lessThan(tester.getCenter(title).dx),
      );
      expect(find.text('Yusriva'), findsNothing);
      expect(
        find.descendant(of: appBar, matching: find.textContaining('2026')),
        findsOneWidget,
      );
      final material = MaterialLocalizations.of(tester.element(appBar));
      expect(material.formatDecimal(12345), '12,345');
      expect(
        material.formatTimeOfDay(const TimeOfDay(hour: 8, minute: 5)),
        contains('8:05'),
      );
      expect(find.textContaining(RegExp('[٠-٩۰-۹]')), findsNothing);
      expect(tester.takeException(), isNull);

      tester.view.physicalSize = const Size(1100, 760);
      await tester.pumpAndSettle();
      expect(find.descendant(of: appBar, matching: title), findsOneWidget);
      expect(
        find.descendant(of: appBar, matching: find.text(s.projectActions)),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);

      tester.view.physicalSize = const Size(320, 760);
      await tester.pumpAndSettle();
      await tester.tap(find.text(s.settings));
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: appBar, matching: find.text(s.settings)),
        findsOneWidget,
      );
      expect(find.text('Yusriva'), findsNothing);
      expect(find.text(s.primaryColor), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('mobile creation and quick progress, then desktop table', (
    tester,
  ) async {
    final store = _MemoryStore(
      Workspace(prefs: const Preferences(language: 'en')),
    );
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(Yusriva(localStore: store, systemReminders: false));
    await tester.pumpAndSettle();
    await tester.tap(find.text('New project'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Project name'),
      'Write a book',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(store.state.projects.values.single.name, 'Write a book');
    expect(find.text('Write a book'), findsOneWidget);
    await tester.ensureVisible(find.text('Log progress').first);
    await tester.tap(find.text('Log progress').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('200%'));
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(
      store.state.sessions.values.where((item) => item.percent == 200),
      hasLength(1),
    );
    expect(find.text('Edit progress'), findsOneWidget);
    tester.view.physicalSize = const Size(1320, 860);
    await tester.pumpAndSettle();
    expect(find.byType(DataTable), findsOneWidget);
    expect(find.text('200%'), findsOneWidget);
    await tester.sendEventToBinding(
      const PointerScrollEvent(
        position: Offset(700, 500),
        scrollDelta: Offset(0, 150),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'all language choices render at narrow widths with expected direction',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(340, 740);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      for (final language in supportedLanguages) {
        final store = _MemoryStore(
          Workspace(
            prefs: Preferences(language: language, appearance: Appearance.dark),
          ).saveProject(draft(), DateTime(2026, 11, 1)),
        );
        await tester.pumpWidget(
          Yusriva(
            key: ValueKey(language),
            localStore: store,
            systemReminders: false,
          ),
        );
        await tester.pumpAndSettle();
        final strings = lookupStrings(Locale(language));
        final hero = find.text(strings.todayTitle);
        expect(hero, findsOneWidget);
        expect(
          Directionality.of(tester.element(hero)),
          language == 'ar' ? TextDirection.rtl : TextDirection.ltr,
        );
        await tester.tap(find.text(strings.settings));
        await tester.pumpAndSettle();
        expect(find.text(strings.primaryColor), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('appearance changes apply immediately and defaults restore', (
    tester,
  ) async {
    final store = _MemoryStore(
      Workspace(
        prefs: const Preferences(language: 'en', appearance: Appearance.dark),
      ),
    );
    await tester.pumpWidget(Yusriva(localStore: store, systemReminders: false));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    final label = find.text('Primary color');
    expect(Theme.of(tester.element(label)).brightness, Brightness.dark);
    await tester.tap(find.text('Light'));
    await tester.pumpAndSettle();
    expect(Theme.of(tester.element(label)).brightness, Brightness.light);
    final initial = Theme.of(tester.element(label)).colorScheme.primary;
    await tester.tap(find.byTooltip('Blue'));
    await tester.pumpAndSettle();
    expect(store.state.prefs.accent, Accent.blue);
    expect(Theme.of(tester.element(label)).colorScheme.primary, isNot(initial));
    await tester.tap(find.text('Restore appearance defaults'));
    await tester.pumpAndSettle();
    expect(store.state.prefs.accent, Accent.teal);
    expect(store.state.prefs.appearance, Appearance.system);
    await tester.pumpWidget(const SizedBox());
  });
}
