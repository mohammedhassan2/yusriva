import 'dart:math' as math;

import 'package:characters/characters.dart';

enum ProjectStatus { active, paused, finished, archived }

enum ProgressState { unlogged, unrated, zero, rated }

enum SessionPhase { upcoming, ongoing, elapsed }

enum ReminderKind { prepare, start, end, review, followUp }

enum Appearance { system, light, dark }

enum Accent { teal, blue, violet, coral, amber }

const supportedLanguages = ['ar', 'en', 'es', 'fr', 'zh', 'hi'];

DateTime dayOf(DateTime value) =>
    DateTime.utc(value.year, value.month, value.day);
String encodeDay(DateTime value) => value.toIso8601String().substring(0, 10);

DateTime readDay(Object? value) {
  final parsed = DateTime.tryParse('$value');
  if (parsed == null ||
      encodeDay(parsed) != value ||
      parsed.year < 1900 ||
      parsed.year > 9900) {
    throw const FormatException('Calendar date');
  }
  return dayOf(parsed);
}

int bounded(Object? value, int min, int max) {
  if (value is! int || value < min || value > max) {
    throw const FormatException('Number');
  }
  return value;
}

String clean(Object? value, {int limit = 2000}) {
  if (value is! String || value.characters.length > limit) {
    throw const FormatException('Text');
  }
  return value.trim();
}

typedef Record = Map<String, dynamic>;

class WorkWindow {
  const WorkWindow(this.day, this.start, this.end, this.review);

  final DateTime day;
  final int start;
  final int end;
  final int? review;

  int get minutes => (end - start + 1440) % 1440;
  int get endOffset => start + minutes;
  int get reviewOffset {
    final value = review;
    if (value == null) return endOffset;
    final earliest = value + (endOffset ~/ 1440) * 1440;
    return earliest < endOffset ? earliest + 1440 : earliest;
  }

  DateTime at(int minutes) =>
      DateTime(day.year, day.month, day.day, minutes ~/ 60, minutes % 60);
  DateTime get startsAt => at(start);
  DateTime get endsAt => at(endOffset);
  DateTime get reviewAt => at(reviewOffset);

  SessionPhase phaseAt(DateTime now) {
    if (now.isBefore(startsAt)) return SessionPhase.upcoming;
    return now.isBefore(endsAt) ? SessionPhase.ongoing : SessionPhase.elapsed;
  }

  bool sameAs(WorkWindow other) =>
      day == other.day &&
      start == other.start &&
      end == other.end &&
      review == other.review;

  Record toJson() => {
    'day': encodeDay(day),
    'start': start,
    'end': end,
    'review': review,
  };

  factory WorkWindow.fromJson(Record data) {
    final window = WorkWindow(
      readDay(data['day']),
      bounded(data['start'], 0, 1439),
      bounded(data['end'], 0, 1439),
      data['review'] == null ? null : bounded(data['review'], 0, 1439),
    );
    if (window.minutes == 0) throw const FormatException('Work window');
    return window;
  }
}

class Project {
  const Project({
    required this.id,
    required this.name,
    required this.description,
    required this.schedule,
    required this.days,
    required this.weekdays,
    this.status = ProjectStatus.active,
    this.pausedAt,
  });

  final int id;
  final String name;
  final String description;
  final WorkWindow schedule;
  final int days;
  final Set<int> weekdays;
  final ProjectStatus status;
  final DateTime? pausedAt;

  DateTime get lastDay => schedule.day.add(Duration(days: days - 1));
  Iterable<WorkWindow> get windows sync* {
    for (var i = 0; i < days; i++) {
      final day = schedule.day.add(Duration(days: i));
      if (weekdays.contains(day.weekday)) {
        yield WorkWindow(day, schedule.start, schedule.end, schedule.review);
      }
    }
  }

  Project identified(int value) => Project(
    id: value,
    name: name,
    description: description,
    schedule: schedule,
    days: days,
    weekdays: weekdays,
    status: status,
    pausedAt: pausedAt,
  );

  Project withStatus(ProjectStatus value, DateTime? paused) => Project(
    id: id,
    name: name,
    description: description,
    schedule: schedule,
    days: days,
    weekdays: weekdays,
    status: value,
    pausedAt: paused,
  );

  Record toJson() => {
    'id': id,
    'name': name,
    'description': description,
    'schedule': schedule.toJson(),
    'days': days,
    'weekdays': weekdays.toList(),
    'status': status.name,
    'pausedAt': pausedAt?.toUtc().toIso8601String(),
  };

  factory Project.fromJson(Record data) {
    final status = ProjectStatus.values.byName(data['status'] as String);
    final name = clean(data['name'], limit: 100);
    final weekdays = (data['weekdays'] as List)
        .map((v) => bounded(v, 1, 7))
        .toSet();
    final paused = data['pausedAt'] == null
        ? null
        : DateTime.parse(data['pausedAt'] as String);
    if (name.isEmpty ||
        weekdays.isEmpty ||
        (status == ProjectStatus.paused) != (paused != null)) {
      throw const FormatException('Project');
    }
    return Project(
      id: bounded(data['id'], 1, maxEntityId),
      name: name,
      description: clean(data['description']),
      schedule: WorkWindow.fromJson(data['schedule'] as Record),
      days: bounded(data['days'], 1, 3650),
      weekdays: Set.unmodifiable(weekdays),
      status: status,
      pausedAt: paused,
    );
  }
}

const maxEntityId = 100000000;

class Session {
  const Session({
    required this.id,
    required this.projectId,
    required this.original,
    this.alternate,
    this.expected = '',
    this.actual = '',
    this.percent,
    this.loggedAt,
  });

  final int id;
  final int projectId;
  final WorkWindow original;
  final WorkWindow? alternate;
  final String expected;
  final String actual;
  final double? percent;
  final DateTime? loggedAt;

  WorkWindow get effective => alternate ?? original;
  ProgressState get progressState => switch ((loggedAt, percent)) {
    (null, _) => ProgressState.unlogged,
    (_, null) => ProgressState.unrated,
    (_, 0) => ProgressState.zero,
    _ => ProgressState.rated,
  };

  Session plan(String value) => Session(
    id: id,
    projectId: projectId,
    original: original,
    alternate: alternate,
    expected: clean(value),
    actual: actual,
    percent: percent,
    loggedAt: loggedAt,
  );

  Session log(String value, double? amount, DateTime now) {
    if (amount != null && (!amount.isFinite || amount < 0)) {
      throw const FormatException('Progress amount');
    }
    return Session(
      id: id,
      projectId: projectId,
      original: original,
      alternate: alternate,
      expected: expected,
      actual: clean(value),
      percent: amount,
      loggedAt: now,
    );
  }

  Session move(WorkWindow? value) => Session(
    id: id,
    projectId: projectId,
    original: original,
    alternate: value?.sameAs(original) == true ? null : value,
    expected: expected,
    actual: actual,
    percent: percent,
    loggedAt: loggedAt,
  );

  Session withOriginal(WorkWindow window) => Session(
    id: id,
    projectId: projectId,
    original: window,
    expected: expected,
  );

  Record toJson() => {
    'id': id,
    'projectId': projectId,
    'original': original.toJson(),
    'alternate': alternate?.toJson(),
    'expected': expected,
    'actual': actual,
    'percent': percent,
    'loggedAt': loggedAt?.toUtc().toIso8601String(),
  };

  factory Session.fromJson(Record data) {
    final percent = (data['percent'] as num?)?.toDouble();
    final logged = data['loggedAt'] == null
        ? null
        : DateTime.parse(data['loggedAt'] as String);
    final actual = clean(data['actual']);
    if ((percent != null && (!percent.isFinite || percent < 0)) ||
        (logged == null && (percent != null || actual.isNotEmpty))) {
      throw const FormatException('Progress');
    }
    return Session(
      id: bounded(data['id'], 1, maxEntityId),
      projectId: bounded(data['projectId'], 1, maxEntityId),
      original: WorkWindow.fromJson(data['original'] as Record),
      alternate: data['alternate'] == null
          ? null
          : WorkWindow.fromJson(data['alternate'] as Record),
      expected: clean(data['expected']),
      actual: actual,
      percent: percent,
      loggedAt: logged,
    );
  }
}

class Preferences {
  const Preferences({
    this.language,
    this.appearance = Appearance.system,
    this.accent = Accent.teal,
    this.motivation = true,
    this.notifications = true,
    this.kinds = const {
      ReminderKind.prepare,
      ReminderKind.start,
      ReminderKind.end,
      ReminderKind.review,
      ReminderKind.followUp,
    },
    this.lead = 15,
    this.frequency = 2,
    this.sound = true,
    this.vibration = true,
    this.quiet = false,
    this.quietStart = 22 * 60,
    this.quietEnd = 8 * 60,
  });

  final String? language;
  final Appearance appearance;
  final Accent accent;
  final bool motivation, notifications, sound, vibration, quiet;
  final Set<ReminderKind> kinds;
  final int lead, frequency, quietStart, quietEnd;

  Record toJson() => {
    'language': language,
    'appearance': appearance.name,
    'accent': accent.name,
    'motivation': motivation,
    'notifications': notifications,
    'kinds': kinds.map((kind) => kind.name).toList(),
    'lead': lead,
    'frequency': frequency,
    'sound': sound,
    'vibration': vibration,
    'quiet': quiet,
    'quietStart': quietStart,
    'quietEnd': quietEnd,
  };

  factory Preferences.fromJson(Record data) {
    final language = data['language'] as String?;
    if (language != null && !supportedLanguages.contains(language)) {
      throw const FormatException('Language');
    }
    return Preferences(
      language: language,
      appearance: Appearance.values.byName(data['appearance'] as String),
      accent: Accent.values.byName(data['accent'] as String),
      motivation: data['motivation'] as bool,
      notifications: data['notifications'] as bool,
      kinds: Set.unmodifiable(
        (data['kinds'] as List).map(
          (v) => ReminderKind.values.byName(v as String),
        ),
      ),
      lead: bounded(data['lead'], 1, 120),
      frequency: bounded(data['frequency'], 1, 7),
      sound: data['sound'] as bool,
      vibration: data['vibration'] as bool,
      quiet: data['quiet'] as bool,
      quietStart: bounded(data['quietStart'], 0, 1439),
      quietEnd: bounded(data['quietEnd'], 0, 1439),
    );
  }
}

class Workspace {
  Workspace({
    this.nextId = 1,
    this.generation = 0,
    Map<int, Project> projects = const {},
    Map<int, Session> sessions = const {},
    this.prefs = const Preferences(),
  }) : projects = Map.unmodifiable(projects),
       sessions = Map.unmodifiable(sessions);

  final int nextId, generation;
  final Map<int, Project> projects;
  final Map<int, Session> sessions;
  final Preferences prefs;

  List<Session> forProject(int id) =>
      sessions.values.where((s) => s.projectId == id).toList()
        ..sort(_compareSessionTimes);

  Workspace copy({
    int? nextId,
    int? generation,
    Map<int, Project>? projects,
    Map<int, Session>? sessions,
    Preferences? prefs,
  }) => Workspace(
    nextId: nextId ?? this.nextId,
    generation: generation ?? this.generation,
    projects: projects ?? this.projects,
    sessions: sessions ?? this.sessions,
    prefs: prefs ?? this.prefs,
  );

  Workspace saveProject(Project draft, DateTime now) {
    var next = nextId;
    final current = projects[draft.id];
    final assigned = current == null
        ? draft.identified(next++)
        : draft.withStatus(current.status, current.pausedAt);
    final project = Project.fromJson(assigned.toJson());
    final updated = Map<int, Session>.of(sessions);
    final editable = <DateTime, Session>{};
    final reserved = <DateTime>{};
    for (final session in forProject(project.id)) {
      if (session.loggedAt != null ||
          session.alternate != null ||
          !session.original.startsAt.isAfter(current?.pausedAt ?? now) ||
          project.status == ProjectStatus.finished ||
          project.status == ProjectStatus.archived) {
        reserved.add(session.original.day);
      } else {
        editable[session.original.day] = session;
        updated.remove(session.id);
      }
    }
    if (project.status == ProjectStatus.active ||
        project.status == ProjectStatus.paused) {
      for (final window in project.windows) {
        final previous = editable[window.day];
        if (reserved.contains(window.day)) continue;
        if (current != null &&
            !window.startsAt.isAfter(current.pausedAt ?? now)) {
          if (previous != null) updated[previous.id] = previous;
          continue;
        }
        final session =
            previous?.withOriginal(window) ??
            Session(id: next++, projectId: project.id, original: window);
        updated[session.id] = session;
      }
    }
    if (next > maxEntityId) throw const FormatException('Workspace capacity');
    return copy(
      nextId: next,
      projects: {...projects, project.id: project},
      sessions: updated,
    );
  }

  Workspace changeStatus(int id, ProjectStatus status, DateTime now) {
    final project = projects[id]!;
    final changed = project.withStatus(
      status,
      status == ProjectStatus.paused ? now : null,
    );
    final retained = Map<int, Session>.of(sessions);
    for (final session in forProject(id)) {
      if (session.loggedAt != null) continue;
      final starts = session.effective.startsAt;
      final inPause =
          project.pausedAt != null && !starts.isBefore(project.pausedAt!);
      final ended =
          status == ProjectStatus.finished || status == ProjectStatus.archived;
      if ((ended && (starts.isAfter(now) || inPause)) ||
          (status == ProjectStatus.active && inPause && !starts.isAfter(now))) {
        retained.remove(session.id);
      }
    }
    return copy(projects: {...projects, id: changed}, sessions: retained);
  }

  Workspace removeProject(int id) => copy(
    projects: Map.of(projects)..remove(id),
    sessions: Map.of(sessions)
      ..removeWhere((_, session) => session.projectId == id),
  );

  Workspace updateSession(int id, Session Function(Session) change) {
    final session = sessions[id];
    return session == null
        ? this
        : copy(sessions: {...sessions, id: change(session)});
  }

  Record toJson() => {
    'version': 1,
    'nextId': nextId,
    'generation': generation,
    'projects': projects.values.map((p) => p.toJson()).toList(),
    'sessions': sessions.values.map((s) => s.toJson()).toList(),
    'preferences': prefs.toJson(),
  };

  factory Workspace.fromJson(Record data) {
    if (data['version'] != 1) throw const FormatException('Backup version');
    final next = bounded(data['nextId'], 1, maxEntityId);
    final ids = <int>{};
    final projects = <int, Project>{};
    final sessions = <int, Session>{};
    final dates = <(int, DateTime)>{};
    for (final item in data['projects'] as List) {
      final project = Project.fromJson(item as Record);
      if (project.id >= next || !ids.add(project.id)) {
        throw const FormatException('Project identity');
      }
      projects[project.id] = project;
    }
    for (final item in data['sessions'] as List) {
      final session = Session.fromJson(item as Record);
      if (session.id >= next ||
          !ids.add(session.id) ||
          !projects.containsKey(session.projectId) ||
          !dates.add((session.projectId, session.original.day))) {
        throw const FormatException('Session identity');
      }
      sessions[session.id] = session;
    }
    return Workspace(
      nextId: next,
      generation: bounded(data['generation'], 0, maxEntityId),
      projects: projects,
      sessions: sessions,
      prefs: Preferences.fromJson(data['preferences'] as Record),
    );
  }
}

int _compareSessionTimes(Session a, Session b) {
  final time = a.effective.startsAt.compareTo(b.effective.startsAt);
  return time == 0 ? a.id.compareTo(b.id) : time;
}

double _runningAverage(double previous, double value, int count) =>
    previous * ((count - 1) / count) + value / count;

class ProjectReport {
  ProjectReport(this.sessions, this.now, this.project) {
    var logRun = 0;
    var achievementRun = 0;
    for (final session in sessions) {
      minutes += session.original.minutes;
      if (session.alternate != null) moved++;
      final logged = session.loggedAt != null;
      if (!logged &&
          (session.effective.endsAt.isAfter(now) ||
              (project.pausedAt != null &&
                  !session.effective.startsAt.isBefore(project.pausedAt!)))) {
        continue;
      }
      if (logged) {
        logRun++;
        recorded++;
      } else {
        logRun = 0;
        missing++;
      }
      final percent = session.percent;
      if (percent != null) {
        rated.add(session);
        // Incremental weighted mean avoids overflow when several ratings are very large.
        average = _runningAverage(average ?? 0, percent, rated.length);
        if (percent == 0) zero++;
      }
      if (percent != null && percent >= 100) {
        achievementRun++;
        achieved++;
      } else {
        achievementRun = 0;
      }
      best = math.max(best, logRun);
    }
    current = logRun;
    achievement = achievementRun;
  }

  final List<Session> sessions;
  final DateTime now;
  final Project project;
  final rated = <Session>[];
  int minutes = 0, moved = 0, recorded = 0, missing = 0, zero = 0, achieved = 0;
  int current = 0, best = 0, achievement = 0;
  double? average;

  int get remainingDays =>
      project.status == ProjectStatus.finished ||
          project.status == ProjectStatus.archived
      ? 0
      : math.min(
          project.days,
          math.max(0, project.lastDay.difference(dayOf(now)).inDays + 1),
        );
}

enum ReportTip { firstLog, logRecent, addRating, smallerGoal, keepRoutine }

class ReportSummary {
  ReportSummary(Workspace workspace, DateTime now, {Project? project}) {
    final projects = project == null ? workspace.projects.values : [project];
    final grouped = <int, List<Session>>{};
    for (final session in workspace.sessions.values) {
      if (project == null || session.projectId == project.id) {
        (grouped[session.projectId] ??= []).add(session);
      }
    }
    for (final item in projects) {
      final sessions = (grouped[item.id] ?? <Session>[])
        ..sort(_compareSessionTimes);
      final report = ProjectReport(sessions, now, item);
      if (project != null) selected = report;
      planned += sessions.length;
      minutes += report.minutes;
      recorded += report.recorded;
      missing += report.missing;
      zero += report.zero;
      achieved += report.achieved;
      moved += report.moved;
      best = math.max(best, report.best);
      for (final session in report.rated) {
        rated.add(session);
        average = _runningAverage(average ?? 0, session.percent!, rated.length);
      }
    }
    rated.sort(_compareSessionTimes);
  }

  ProjectReport? selected;
  final rated = <Session>[];
  int planned = 0, minutes = 0, recorded = 0, missing = 0;
  int zero = 0, achieved = 0, moved = 0, best = 0;
  double? average;

  double? get loggingRate {
    final due = recorded + missing;
    return due == 0 ? null : recorded / due * 100;
  }

  Iterable<ReportTip> get tips sync* {
    if (missing > 0) yield ReportTip.logRecent;
    final value = average;
    if (recorded == 0) {
      if (missing == 0) yield ReportTip.firstLog;
    } else if (value == null) {
      yield ReportTip.addRating;
    } else {
      yield value < 100 ? ReportTip.smallerGoal : ReportTip.keepRoutine;
    }
  }
}
