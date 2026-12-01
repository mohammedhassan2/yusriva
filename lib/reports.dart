import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'domain.dart';
import 'l10n/generated/strings.dart';
import 'ui.dart';

class ReportsPage extends StatelessWidget {
  const ReportsPage({
    super.key,
    required this.workspace,
    required this.now,
    required this.projectId,
    required this.onProjectChanged,
    required this.createProject,
    this.back,
  });

  final Workspace workspace;
  final DateTime now;
  final int? projectId;
  final ValueChanged<int?> onProjectChanged;
  final VoidCallback createProject;
  final VoidCallback? back;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final projects = workspace.projects.values;
    final project = workspace.projects[projectId];
    final report = ReportSummary(workspace, now, project: project);
    final shown = report.selected;
    final methodStyle = context.type.bodySmall?.copyWith(
      color: context.colors.onSurfaceVariant,
    );
    return PageBody(
      children: [
        if (back != null)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: BackButton(onPressed: back),
          ),
        PageTitle(
          s.reports,
          action: projects.isEmpty
              ? null
              : SizedBox(
                  width: 300,
                  child: InputDecorator(
                    decoration: InputDecoration(labelText: s.reportScope),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<int>(
                        value: project?.id ?? 0,
                        isDense: true,
                        isExpanded: true,
                        onChanged: (id) =>
                            onProjectChanged(id == 0 ? null : id),
                        items: [
                          DropdownMenuItem(
                            value: 0,
                            child: Text(s.allProjects),
                          ),
                          for (final item in projects)
                            DropdownMenuItem(
                              value: item.id,
                              child: Text(
                                item.name,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
        ),
        if (projects.isEmpty)
          BlankPanel(
            icon: Icons.insert_chart_outlined,
            title: s.noProjects,
            body: s.noProjectsBody,
            action: FilledButton(
              onPressed: createProject,
              child: Text(s.newProject),
            ),
          )
        else ...[
          AdaptiveColumns(
            breakpoint: 750,
            first: Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(s.reportOverview, style: context.type.titleLarge),
                  const SizedBox(height: 14),
                  _Stats([
                    (
                      s.recorded,
                      context.number(report.recorded),
                      Icons.fact_check_outlined,
                    ),
                    (
                      s.missing,
                      context.number(report.missing),
                      Icons.pending_outlined,
                    ),
                    (
                      s.loggingRate,
                      _percentage(context, report.loggingRate),
                      Icons.donut_small_outlined,
                    ),
                    (
                      s.average,
                      _percentage(context, report.average),
                      Icons.insights_outlined,
                    ),
                  ]),
                ],
              ),
            ),
            second: Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.lightbulb_outline,
                        color: context.colors.primary,
                        size: 22,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          s.reportTips,
                          style: context.type.titleLarge,
                        ),
                      ),
                    ],
                  ),
                  for (final tip in report.tips)
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Text(_tip(s, tip), style: context.type.bodyMedium),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Panel(
            child: _Trend(
              key: ValueKey(project?.id),
              rated: report.rated,
              projectNames: project == null && projects.length > 1
                  ? {for (final item in projects) item.id: item.name}
                  : const {},
            ),
          ),
          const SizedBox(height: 16),
          Panel(
            padding: EdgeInsets.zero,
            child: ExpansionTile(
              key: ValueKey(project?.id),
              title: Text(s.reportDetails, style: context.type.titleMedium),
              childrenPadding: const EdgeInsetsDirectional.fromSTEB(
                20,
                6,
                20,
                20,
              ),
              children: [
                _Stats([
                  (
                    s.sessions,
                    context.number(report.planned),
                    Icons.event_note_outlined,
                  ),
                  (
                    s.plannedHours,
                    context.number(report.minutes / 60),
                    Icons.schedule,
                  ),
                  (
                    s.zero,
                    context.number(report.zero),
                    Icons.remove_circle_outline,
                  ),
                  (
                    s.achieved,
                    context.number(report.achieved),
                    Icons.flag_outlined,
                  ),
                  (s.alternate, context.number(report.moved), Icons.swap_horiz),
                  (
                    s.best,
                    context.number(report.best),
                    Icons.emoji_events_outlined,
                  ),
                  if (shown != null) ...[
                    (
                      s.duration,
                      context.number(shown.project.days),
                      Icons.date_range_outlined,
                    ),
                    (
                      s.remaining,
                      context.number(shown.remainingDays),
                      Icons.hourglass_bottom,
                    ),
                    (
                      s.streak,
                      context.number(shown.current),
                      Icons.bolt_outlined,
                    ),
                    (
                      s.achievementStreak,
                      context.number(shown.achievement),
                      Icons.trending_up,
                    ),
                  ],
                ]),
                const SizedBox(height: 12),
                Text(s.reportMethod, style: methodStyle),
              ],
            ),
          ),
        ],
      ],
    );
  }

  String _percentage(BuildContext context, double? value) =>
      value == null ? '—' : context.percentage(value);

  String _tip(Strings strings, ReportTip tip) => switch (tip) {
    ReportTip.firstLog => strings.reportTipFirst,
    ReportTip.logRecent => strings.reportTipMissed,
    ReportTip.addRating => strings.reportTipRate,
    ReportTip.smallerGoal => strings.reportTipSmaller,
    ReportTip.keepRoutine => strings.reportTipKeep,
  };
}

class _Stats extends StatelessWidget {
  const _Stats(this.values);
  final List<(String, String, IconData)> values;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final columns = box.maxWidth >= 560 ? 4 : 2;
      const gap = 10.0;
      final width = (box.maxWidth - gap * (columns - 1)) / columns;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          for (final (label, value, icon) in values)
            SizedBox(
              width: width,
              child: Panel(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(icon, size: 18, color: context.colors.primary),
                    const SizedBox(height: 6),
                    Text(
                      value,
                      style: context.type.titleLarge,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(label, style: context.type.bodySmall),
                  ],
                ),
              ),
            ),
        ],
      );
    },
  );
}

class _Trend extends StatefulWidget {
  const _Trend({super.key, required this.rated, required this.projectNames});
  final List<Session> rated;
  final Map<int, String> projectNames;
  @override
  State<_Trend> createState() => _TrendState();
}

class _TrendState extends State<_Trend> {
  int? page;
  static const size = 8;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final rated = widget.rated;
    final count = math.max(1, (rated.length / size).ceil());
    final current = math.min(page ?? count - 1, count - 1);
    final shown = rated.skip(current * size).take(size);
    final max = rated.fold<double>(
      100,
      (previous, item) => math.max(previous, item.percent!),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(s.trend, style: context.type.titleLarge),
        if (rated.isNotEmpty)
          Text(s.achievementTarget, style: context.type.bodySmall),
        const SizedBox(height: 12),
        if (rated.isEmpty) Text(s.noRatings),
        for (final item in shown)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  spacing: 8,
                  children: [
                    Text(
                      [
                        ?widget.projectNames[item.projectId],
                        context.date(item.effective.day),
                      ].join(' · '),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      context.percentage(item.percent!),
                      style: context.type.labelLarge,
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                LayoutBuilder(
                  builder: (context, box) => Stack(
                    children: [
                      LinearProgressIndicator(
                        value: item.percent! / max,
                        minHeight: 7,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      PositionedDirectional(
                        start: math.max(0, (box.maxWidth - 2) * (100 / max)),
                        top: 0,
                        bottom: 0,
                        child: SizedBox(
                          width: 2,
                          child: ColoredBox(color: context.colors.onSurface),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        if (count > 1)
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                IconButton(
                  tooltip: s.previousPage,
                  icon: const BackButtonIcon(),
                  onPressed: current == 0
                      ? null
                      : () => setState(() => page = current - 1),
                ),
                Text(
                  '${context.number(current + 1)} / ${context.number(count)}',
                ),
                IconButton(
                  tooltip: s.nextPage,
                  icon: const Icon(Icons.arrow_forward),
                  onPressed: current + 1 >= count
                      ? null
                      : () => setState(() => page = current + 1),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
