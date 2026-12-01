import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import 'domain.dart';
import 'ui.dart';

String normalizeDigits(String input) {
  final result = StringBuffer();
  for (final code in input.runes) {
    const zeros = [0x660, 0x6f0, 0x966, 0xff10];
    final zero = zeros
        .where((zero) => code >= zero && code <= zero + 9)
        .firstOrNull;
    result.writeCharCode(zero == null ? code : code - zero + 48);
  }
  return result.toString();
}

Future<Project?> editProject(
  BuildContext context,
  Project? project, {
  bool extend = false,
}) => showDialog<Project>(
  context: context,
  builder: (context) => _ProjectEditor(project: project, extend: extend),
);

class _ProjectEditor extends StatefulWidget {
  const _ProjectEditor({required this.project, required this.extend});
  final Project? project;
  final bool extend;

  @override
  State<_ProjectEditor> createState() => _ProjectEditorState();
}

class _ProjectEditorState extends State<_ProjectEditor> {
  final form = GlobalKey<FormState>();
  late final TextEditingController name, description, days;
  late DateTime date;
  late int start, end;
  int? review;
  late Set<int> weekdays;
  bool validateSchedule = false;

  @override
  void initState() {
    super.initState();
    final project = widget.project;
    name = TextEditingController(text: project?.name);
    description = TextEditingController(text: project?.description);
    days = TextEditingController(text: (project?.days ?? 28).toString());
    date = project?.schedule.day ?? dayOf(DateTime.now());
    start = project?.schedule.start ?? 19 * 60;
    end = project?.schedule.end ?? 20 * 60;
    review = project?.schedule.review;
    weekdays = {...?project?.weekdays};
    if (project == null) weekdays.addAll([1, 2, 3, 4, 5]);
  }

  @override
  void dispose() {
    name.dispose();
    description.dispose();
    days.dispose();
    super.dispose();
  }

  int? get duration => int.tryParse(normalizeDigits(days.text.trim()));
  bool get invalidDuration =>
      duration == null ||
      duration! < (widget.extend ? widget.project!.days + 1 : 1) ||
      duration! > 3650;
  Project? get draft => invalidDuration
      ? null
      : Project(
          id: widget.project?.id ?? 0,
          name: name.text.trim(),
          description: description.text.trim(),
          schedule: WorkWindow(date, start, end, review),
          days: duration!,
          weekdays: Set.unmodifiable(weekdays),
        );

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final value = draft;
    final count = value?.windows.length ?? 0;
    final validWindow = weekdays.isNotEmpty && start != end;
    final local = MaterialLocalizations.of(context);
    final dayOrder = List.generate(
      7,
      (i) => (local.firstDayOfWeekIndex + i + 6) % 7 + 1,
    );
    return FormFrame(
      title: widget.extend
          ? s.extendProject
          : widget.project == null
          ? s.newProject
          : s.editProject,
      onSave: () {
        setState(() => validateSchedule = true);
        final current = draft;
        if (form.currentState!.validate() &&
            start != end &&
            current != null &&
            current.windows.isNotEmpty) {
          Navigator.pop(context, current);
        }
      },
      body: Form(
        key: form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!widget.extend) ...[
              TextFormField(
                controller: name,
                autofocus: widget.project == null,
                maxLength: 100,
                decoration: InputDecoration(labelText: s.name, counterText: ''),
                validator: (value) => value == null || value.trim().isEmpty
                    ? s.requiredName
                    : null,
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: description,
                maxLines: 3,
                minLines: 1,
                maxLength: 2000,
                decoration: InputDecoration(
                  labelText: s.description,
                  counterText: '',
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 8),
              ChoiceTile(
                label: s.startDate,
                value: context.date(date),
                icon: Icons.event_outlined,
                onTap: () async {
                  final result = await pickDay(context, date);
                  if (result != null && mounted) setState(() => date = result);
                },
              ),
            ],
            const SizedBox(height: 10),
            TextFormField(
              controller: days,
              autofocus: widget.extend,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(labelText: s.duration),
              validator: (_) => invalidDuration
                  ? (widget.extend ? s.invalidExtension : s.invalidDuration)
                  : null,
              onChanged: (_) => setState(() {}),
            ),
            if (!widget.extend) ...[
              const SizedBox(height: 18),
              Text(s.workDays, style: context.type.titleSmall),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  for (final weekday in dayOrder)
                    FilterChip(
                      label: Text(local.narrowWeekdays[weekday % 7]),
                      tooltip: DateFormat.EEEE(s.localeName)
                          .format(DateTime.utc(2024, 1, weekday)),
                      selected: weekdays.contains(weekday),
                      onSelected: (selected) => setState(() {
                        if (selected) {
                          weekdays.add(weekday);
                        } else {
                          weekdays.remove(weekday);
                        }
                      }),
                    ),
                ],
              ),
              WindowEditor(
                start: start,
                end: end,
                review: review,
                changed: (a, b, c) => setState(() {
                  start = a;
                  end = b;
                  review = c;
                }),
              ),
            ],
            if (validateSchedule &&
                (!validWindow || (count == 0 && value != null)))
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  !validWindow ? s.invalidSchedule : s.noMatchingDays,
                  style: TextStyle(color: context.colors.error),
                ),
              ),
            if (value != null) ...[
              const SizedBox(height: 14),
              Panel(
                padding: const EdgeInsets.all(12),
                child: Wrap(
                  spacing: 18,
                  runSpacing: 6,
                  children: [
                    Text('${s.endDate} · ${context.date(value.lastDay)}'),
                    Text(
                      context.sessionCount(count),
                      style: context.type.titleSmall,
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class WindowEditor extends StatelessWidget {
  const WindowEditor({
    super.key,
    required this.start,
    required this.end,
    required this.review,
    required this.changed,
  });
  final int start, end;
  final int? review;
  final void Function(int start, int end, int? review) changed;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    return Column(
      children: [
        ChoiceTile(
          label: s.startTime,
          value: context.clock(start),
          icon: Icons.play_circle_outline,
          onTap: () async {
            final result = await pickClock(context, start);
            if (result != null && context.mounted) changed(result, end, review);
          },
        ),
        ChoiceTile(
          label: s.endTime,
          value:
              '${context.clock(end)}${end < start ? ' · ${s.overnight}' : ''}',
          icon: Icons.stop_circle_outlined,
          onTap: () async {
            final result = await pickClock(context, end);
            if (result != null && context.mounted) {
              changed(start, result, review);
            }
          },
        ),
        ChoiceTile(
          label: s.reviewTime,
          value: review == null ? s.reviewDefault : context.clock(review!),
          icon: Icons.notifications_none,
          onTap: () async {
            final result = await pickClock(context, review ?? end);
            if (result != null && context.mounted) changed(start, end, result);
          },
        ),
        if (review != null)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton(
              onPressed: () => changed(start, end, null),
              child: Text(s.reviewDefault),
            ),
          ),
      ],
    );
  }
}

Future<String?> planSession(BuildContext context, Session session) =>
    showDialog<String>(
      context: context,
      builder: (context) => _PlanEditor(session: session),
    );

class _PlanEditor extends StatefulWidget {
  const _PlanEditor({required this.session});
  final Session session;

  @override
  State<_PlanEditor> createState() => _PlanEditorState();
}

class _PlanEditorState extends State<_PlanEditor> {
  late final draft = TextEditingController(text: widget.session.expected);
  @override
  void dispose() {
    draft.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FormFrame(
    title: context.strings.plan,
    onSave: () => Navigator.pop(context, draft.text.trim()),
    body: TextField(
      autofocus: true,
      controller: draft,
      minLines: 2,
      maxLines: 6,
      maxLength: 2000,
      decoration: InputDecoration(
        labelText: context.strings.expected,
        hintText: context.strings.optional,
      ),
    ),
  );
}

typedef ProgressDraft = ({String actual, double? percent});
Future<ProgressDraft?> logSession(BuildContext context, Session session) =>
    showDialog<ProgressDraft>(
      context: context,
      builder: (context) => _LogEditor(session: session),
    );

class _LogEditor extends StatefulWidget {
  const _LogEditor({required this.session});
  final Session session;
  @override
  State<_LogEditor> createState() => _LogEditorState();
}

class _LogEditorState extends State<_LogEditor> {
  final form = GlobalKey<FormState>();
  late final actual = TextEditingController(text: widget.session.actual);
  late final rating = TextEditingController(
    text: widget.session.percent?.toString(),
  );

  double? get parsedRating {
    final decimal = NumberFormat.decimalPattern(context.strings.localeName)
        .symbols
        .DECIMAL_SEP;
    return double.tryParse(
      normalizeDigits(rating.text.trim())
          .replaceAll(decimal, '.')
          .replaceAll('٫', '.'),
    );
  }

  @override
  void dispose() {
    actual.dispose();
    rating.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final session = widget.session;
    return FormFrame(
      title: session.loggedAt == null ? s.log : s.editLog,
      onSave: () {
        if (form.currentState!.validate()) {
          Navigator.pop(context, (
            actual: actual.text.trim(),
            percent: parsedRating,
          ));
        }
      },
      body: Form(
        key: form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '${context.date(session.effective.day)} · ${context.window(session.effective)}',
              style: context.type.labelLarge,
            ),
            if (session.expected.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(s.expected, style: context.type.titleSmall),
              Text(session.expected),
            ],
            const SizedBox(height: 16),
            TextField(
              controller: actual,
              minLines: 1,
              maxLines: 5,
              maxLength: 2000,
              decoration: InputDecoration(
                labelText: s.actual,
                hintText: s.optional,
                counterText: '',
              ),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: rating,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: s.rating,
                helperText: s.ratingHint,
                helperMaxLines: 3,
              ),
              validator: (value) {
                if (value == null || value.trim().isEmpty) return null;
                final parsed = parsedRating;
                return parsed == null || !parsed.isFinite || parsed < 0
                    ? s.invalidRating
                    : null;
              },
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 7,
              runSpacing: 4,
              children: [
                for (final quick in [0, 50, 100, 125, 200])
                  ChoiceChip(
                    label: Text(context.percentage(quick.toDouble())),
                    selected: parsedRating == quick,
                    onSelected: (selected) => setState(
                      () => rating.text = selected ? quick.toString() : '',
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

Future<WorkWindow?> moveSession(BuildContext context, Session session) =>
    showDialog<WorkWindow>(
      context: context,
      builder: (context) => _MoveEditor(session: session),
    );

class _MoveEditor extends StatefulWidget {
  const _MoveEditor({required this.session});
  final Session session;
  @override
  State<_MoveEditor> createState() => _MoveEditorState();
}

class _MoveEditorState extends State<_MoveEditor> {
  late DateTime date = widget.session.effective.day;
  late int start = widget.session.effective.start;
  late int end = widget.session.effective.end;
  late int? review = widget.session.effective.review;
  bool invalid = false;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final original = widget.session.original;
    return FormFrame(
      title: s.reschedule,
      onSave: () {
        if (start == end) {
          setState(() => invalid = true);
        } else {
          Navigator.pop(context, WorkWindow(date, start, end, review));
        }
      },
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '${s.original} · ${context.date(original.day)} · ${context.window(original)}',
          ),
          const SizedBox(height: 8),
          ChoiceTile(
            label: s.date,
            value: context.date(date),
            icon: Icons.event_outlined,
            onTap: () async {
              final result = await pickDay(context, date);
              if (result != null && mounted) setState(() => date = result);
            },
          ),
          WindowEditor(
            start: start,
            end: end,
            review: review,
            changed: (a, b, c) => setState(() {
              final shift = a - start;
              start = a;
              if (shift != 0) {
                end = (end + shift) % 1440;
                if (review != null) review = (review! + shift) % 1440;
              } else {
                end = b;
                review = c;
              }
            }),
          ),
          if (invalid && start == end)
            Text(
              s.invalidSchedule,
              style: TextStyle(color: context.colors.error),
            ),
        ],
      ),
    );
  }
}
