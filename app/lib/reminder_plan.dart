import 'domain.dart';

class Reminder {
  const Reminder(
    this.session,
    this.project,
    this.kind,
    this.at, {
    this.follow = 0,
  });
  final Session session;
  final Project project;
  final ReminderKind kind;
  final DateTime at;
  final int follow;
  int get id =>
      session.id * 8 +
      (kind == ReminderKind.followUp ? 4 + follow : kind.index);
  bool get actionable =>
      kind == ReminderKind.review || kind == ReminderKind.followUp;
}

bool isQuiet(DateTime time, Preferences prefs) {
  if (!prefs.quiet || prefs.quietStart == prefs.quietEnd) return false;
  final clock = time.hour * 60 + time.minute;
  return prefs.quietStart < prefs.quietEnd
      ? clock >= prefs.quietStart && clock < prefs.quietEnd
      : clock >= prefs.quietStart || clock < prefs.quietEnd;
}

List<Reminder> planReminders(Workspace state, DateTime now, {int limit = 60}) {
  final prefs = state.prefs;
  if (!prefs.notifications || prefs.kinds.isEmpty) return [];
  final result = <Reminder>[];
  final follows = <(int, DateTime), Reminder>{};
  final firstReviewDay = dayOf(now).subtract(const Duration(days: 51));
  for (final session in state.sessions.values) {
    final project = state.projects[session.projectId]!;
    if (project.status != ProjectStatus.active) continue;
    final window = session.effective;
    final logged = session.loggedAt != null;
    void add(ReminderKind kind, DateTime at) {
      if (prefs.kinds.contains(kind) &&
          at.isAfter(now) &&
          !isQuiet(at, prefs)) {
        result.add(Reminder(session, project, kind, at));
      }
    }

    final end = window.endsAt;
    final review = window.reviewAt;
    add(
      ReminderKind.prepare,
      window.startsAt.subtract(Duration(minutes: prefs.lead)),
    );
    add(ReminderKind.start, window.startsAt);
    if (logged || !prefs.kinds.contains(ReminderKind.review) || end != review) {
      add(ReminderKind.end, end);
    }
    if (logged) continue;
    add(ReminderKind.review, review);
    if (!prefs.kinds.contains(ReminderKind.followUp)) continue;
    // Count configured work days after review, and never notify on a rest day.
    final reviewDay = dayOf(review);
    if (reviewDay.isBefore(firstReviewDay)) {
      continue;
    }
    var since = 0;
    for (var offset = 1; since <= prefs.frequency; offset++) {
      final day = reviewDay.add(Duration(days: offset));
      if (!project.weekdays.contains(day.weekday)) continue;
      since++;
      final follow = since == 1
          ? 1
          : since == prefs.frequency + 1
          ? 2
          : 0;
      if (follow == 0) continue;
      final reviewClock = review.hour * 60 + review.minute;
      final followClock = reviewClock + 45 < 1440 ? reviewClock + 45 : 12 * 60;
      final at = DateTime(
        day.year,
        day.month,
        day.day,
        followClock ~/ 60,
        followClock % 60,
      );
      if (at.isAfter(now) && !isQuiet(at, prefs)) {
        final key = (project.id, day);
        final existing = follows[key];
        if (existing == null ||
            follow > existing.follow ||
            (follow == existing.follow &&
                review.isAfter(existing.session.effective.reviewAt))) {
          follows[key] = Reminder(
            session,
            project,
            ReminderKind.followUp,
            at,
            follow: follow,
          );
        }
      }
    }
  }
  final occupied = {
    for (final reminder in result) (reminder.project.id, reminder.at),
  };
  result.addAll(
    follows.values.where(
      (item) => !occupied.contains((item.project.id, item.at)),
    ),
  );
  result.sort((a, b) {
    final time = a.at.compareTo(b.at);
    if (time != 0) return time;
    final priority = a.kind.index.compareTo(b.kind.index);
    return priority != 0 ? priority : a.id.compareTo(b.id);
  });
  return result.take(limit).toList();
}

class ReminderTarget {
  const ReminderTarget(this.generation, this.sessionId, this.schedule);
  factory ReminderTarget.forSession(Workspace state, Session session) =>
      ReminderTarget(state.generation, session.id, session.effective);

  final int generation, sessionId;
  final WorkWindow schedule;

  Record toJson() => {
    'generation': generation,
    'id': sessionId,
    'schedule': schedule.toJson(),
  };

  factory ReminderTarget.fromJson(Record data) => ReminderTarget(
    data['generation'] as int,
    data['id'] as int,
    WorkWindow.fromJson(data['schedule'] as Record),
  );

  Session? resolve(Workspace state) {
    final session = state.sessions[sessionId];
    return generation == state.generation &&
            session != null &&
            schedule.sameAs(session.effective)
        ? session
        : null;
  }

  Workspace logZero(Workspace state, DateTime now) {
    final session = resolve(state);
    if (session == null ||
        session.loggedAt != null ||
        !state.prefs.notifications ||
        state.projects[session.projectId]?.status != ProjectStatus.active) {
      return state;
    }
    return state.updateSession(session.id, (item) => item.log('', 0, now));
  }
}
