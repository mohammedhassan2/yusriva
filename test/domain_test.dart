import 'package:flutter_test/flutter_test.dart';
import 'package:yusriva/domain.dart';
import 'package:yusriva/reminder_plan.dart';

Project draft({
  int id = 0,
  String name = 'Personal project',
  int days = 7,
  int start = 19 * 60,
  int end = 20 * 60,
  int? review,
  Set<int> weekdays = const {1, 3, 5},
}) => Project(
  id: id,
  name: name,
  description: '',
  schedule: WorkWindow(DateTime.utc(2026, 11, 2), start, end, review),
  days: days,
  weekdays: weekdays,
);

void main() {
  final before = DateTime(2026, 11, 1);
  final after = DateTime(2026, 11, 9);

  test('effective session moves through start and end across midnight', () {
    final original = draft().schedule;
    final replacement = WorkWindow(DateTime.utc(2026, 11, 3), 23 * 60, 60, 90);
    final session = Session(
      id: 2,
      projectId: 1,
      original: original,
    ).move(replacement);
    final effective = session.effective;
    expect(effective.phaseAt(original.startsAt), SessionPhase.upcoming);
    expect(effective.phaseAt(effective.startsAt), SessionPhase.ongoing);
    expect(
      effective.phaseAt(DateTime(2026, 11, 4, 0, 30)),
      SessionPhase.ongoing,
    );
    expect(effective.phaseAt(effective.endsAt), SessionPhase.elapsed);
    expect(effective.phaseAt(effective.reviewAt), SessionPhase.elapsed);
  });

  test(
    'report scopes weight individual ratings and keep tips tied to data',
    () {
      var state = Workspace().saveProject(draft(), before);
      final first = state.projects.values.single;
      state = state.saveProject(draft(weekdays: {1, 5}), before);
      final second = state.projects.values.last;
      final left = state.forProject(first.id);
      final right = state.forProject(second.id);
      state = state.updateSession(left[0].id, (s) => s.log('', 0, before));
      state = state.updateSession(left[1].id, (s) => s.log('', null, before));
      state = state.updateSession(left[2].id, (s) => s.log('', 200, before));
      state = state.updateSession(
        right.first.id,
        (s) => s.log('', 150, before),
      );

      final all = ReportSummary(state, after);
      expect(all.selected, isNull);
      expect(all.planned, 5);
      expect(all.recorded, 4);
      expect(all.missing, 1);
      expect(all.average, closeTo(350 / 3, .00001));
      expect(all.loggingRate, 80);
      expect(all.best, 3);
      expect(all.rated.map((s) => s.id), [
        left[0].id,
        right.first.id,
        left[2].id,
      ]);
      expect(all.tips, [ReportTip.logRecent, ReportTip.keepRoutine]);

      final scoped = ReportSummary(state, after, project: first);
      expect(scoped.selected?.project.id, first.id);
      expect(scoped.planned, 3);
      expect(scoped.missing, 0);
      expect(scoped.average, 100);
      expect(scoped.loggingRate, 100);
      expect(scoped.tips, [ReportTip.keepRoutine]);
      expect(ReportSummary(Workspace(), before).loggingRate, isNull);
    },
  );

  test('calendar length produces sessions on selected weekdays', () {
    final state = Workspace().saveProject(draft(), before);
    final project = state.projects.values.single;
    expect(project.lastDay, DateTime.utc(2026, 11, 8));
    expect(
      ProjectReport(
        state.forProject(project.id),
        before,
        project,
      ).remainingDays,
      7,
    );
    expect(state.forProject(project.id).map((s) => s.original.day.day), [
      2,
      4,
      6,
    ]);
    final second = state.saveProject(draft(weekdays: {2}), before);
    expect(second.projects.length, 2);
    expect(
      second.sessions.values
          .where((s) => s.projectId != project.id)
          .single
          .original
          .day
          .day,
      3,
    );
  });

  test('overnight work ends next day and review cannot precede the end', () {
    final overnight = draft(start: 23 * 60, end: 60, review: 90).schedule;
    expect(overnight.minutes, 120);
    expect(overnight.endsAt, DateTime(2026, 11, 3, 1));
    expect(overnight.reviewAt, DateTime(2026, 11, 3, 1, 30));
    final nextMorning = draft(review: 9 * 60).schedule;
    expect(nextMorning.reviewAt, DateTime(2026, 11, 3, 9));
  });

  test('schedule edits preserve history, retained plan notes and alternate sessions', () {
    var state = Workspace().saveProject(draft(), before);
    final [past, reused, moved] = state.forProject(1);
    state = state.updateSession(past.id, (s) => s.log('Built it', 120, before));
    state = state.updateSession(reused.id, (s) => s.plan('Sketch'));
    final alternate = WorkWindow(DateTime.utc(2026, 11, 10), 600, 720, null);
    state = state.updateSession(moved.id, (s) => s.move(alternate));
    state = state.saveProject(
      draft(id: 1, days: 10, start: 18 * 60, weekdays: {1, 3}),
      DateTime(2026, 11, 3),
    );
    expect(state.sessions[past.id]!.percent, 120);
    expect(state.sessions[past.id]!.original.start, 19 * 60);
    expect(state.sessions[reused.id]!.expected, 'Sketch');
    expect(state.sessions[reused.id]!.original.start, 18 * 60);
    expect(state.sessions[moved.id]!.original.day.day, 6);
    expect(state.sessions[moved.id]!.effective.day.day, 10);
    final report = ProjectReport(
      state.forProject(1),
      after,
      state.projects[1]!,
    );
    expect(report.moved, 1);
    expect(report.missing, 1);
  });

  test('pause excludes skipped sessions and finish keeps recorded history', () {
    var state = Workspace().saveProject(draft(days: 14), before);
    final past = state.forProject(1).first;
    state = state.updateSession(
      past.id,
      (s) => s.log('', null, DateTime(2026, 11, 2, 21)),
    );
    state = state.changeStatus(1, ProjectStatus.paused, DateTime(2026, 11, 3));
    expect(planReminders(state, before), isEmpty);
    state = state.changeStatus(1, ProjectStatus.active, DateTime(2026, 11, 7));
    expect(state.forProject(1).map((s) => s.original.day.day), [2, 9, 11, 13]);
    state = state.changeStatus(
      1,
      ProjectStatus.finished,
      DateTime(2026, 11, 8),
    );
    expect(state.forProject(1).single.progressState, ProgressState.unrated);
    state = state.changeStatus(
      1,
      ProjectStatus.archived,
      DateTime(2026, 11, 8),
    );
    expect(state.forProject(1).single.id, past.id);
  });

  test(
    'report keeps unrated, unlogged, and zero distinct; records over 100%',
    () {
      var state = Workspace().saveProject(draft(days: 14), before);
      final sessions = state.forProject(1);
      final amounts = <double?>[0, null, 100, 200];
      for (var i = 0; i < amounts.length; i++) {
        state = state.updateSession(
          sessions[i].id,
          (s) => s.log('', amounts[i], s.effective.endsAt),
        );
      }
      final items = state.forProject(1);
      expect(items.map((item) => item.progressState), [
        ProgressState.zero,
        ProgressState.unrated,
        ProgressState.rated,
        ProgressState.rated,
        ProgressState.unlogged,
        ProgressState.unlogged,
      ]);
      final report = ProjectReport(
        items,
        DateTime(2026, 11, 12),
        state.projects[1]!,
      );
      expect(report.recorded, 4);
      expect(report.missing, 1);
      expect(report.zero, 1);
      expect(report.achieved, 2);
      expect(report.average, closeTo(100, .00001));
      expect(report.best, 4);
      expect(report.current, 0);
      expect(report.minutes, 360);
    },
  );

  test('reminders merge review/end and keep alternate identity, with zero action idempotent', () {
    var state = Workspace().saveProject(draft(weekdays: {1}, days: 1), before);
    final item = state.sessions.values.single;
    final first = planReminders(state, before);
    expect(first.where((r) => r.kind == ReminderKind.end), isEmpty);
    expect(first.first.at, DateTime(2026, 11, 2, 18, 45));
    final target = ReminderTarget.forSession(state, item);
    final alternate = WorkWindow(DateTime.utc(2026, 11, 3), 1200, 1260, null);
    state = state.updateSession(item.id, (s) => s.move(alternate));
    expect(target.resolve(state), isNull);
    final updated = planReminders(state, before);
    expect(updated.first.id, first.first.id);
    expect(updated.first.at, DateTime(2026, 11, 3, 19, 45));
    final actual = ReminderTarget.forSession(state, state.sessions[item.id]!);
    final logged = actual.logZero(state, after);
    expect(logged.sessions[item.id]!.progressState, ProgressState.zero);
    expect(identical(actual.logZero(logged, after), logged), isTrue);
    expect(planReminders(logged, before).where((r) => r.actionable), isEmpty);
    expect(actual.resolve(logged.copy(generation: 1)), isNull);
  });

  test('follow-ups honor work days and quiet hours and stop once logged', () {
    var state = Workspace().saveProject(draft(days: 1), before);
    final item = state.sessions.values.single;
    final plans = planReminders(state, before);
    final follow = plans.where((r) => r.kind == ReminderKind.followUp).toList();
    expect(follow.map((r) => r.at.weekday), [
      DateTime.wednesday,
      DateTime.monday,
    ]);
    final prefs = Preferences(
      quiet: true,
      quietStart: 19 * 60,
      quietEnd: 7 * 60,
    );
    expect(planReminders(state.copy(prefs: prefs), before).map((r) => r.kind), [
      ReminderKind.prepare,
    ]);
    state = state.updateSession(
      item.id,
      (s) => s.log('', null, DateTime(2026, 11, 2, 20)),
    );
    expect(planReminders(state, DateTime(2026, 11, 2, 21)), isEmpty);
  });
}
