import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'domain.dart';
import 'ui.dart';

enum SessionAction { plan, log, move, original }

enum ProjectAction {
  report,
  edit,
  extend,
  pause,
  resume,
  finish,
  archive,
  delete,
}

class Dashboard extends StatelessWidget {
  const Dashboard({
    super.key,
    required this.state,
    required this.now,
    required this.create,
    required this.openProject,
    required this.sessionAction,
  });
  final Workspace state;
  final DateTime now;
  final VoidCallback create;
  final ValueChanged<int> openProject;
  final void Function(Session, SessionAction) sessionAction;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final today = dayOf(now);
    final active =
        state.sessions.values
            .where(
              (item) =>
                  state.projects[item.projectId]?.status ==
                  ProjectStatus.active,
            )
            .toList()
          ..sort(
            (a, b) => a.effective.startsAt.compareTo(b.effective.startsAt),
          );
    final ongoing = active
        .where((item) => item.effective.phaseAt(now) == SessionPhase.ongoing)
        .toList();
    final due = active
        .where(
          (item) =>
              item.loggedAt == null &&
              item.effective.phaseAt(now) == SessionPhase.elapsed,
        )
        .toList()
        .reversed;
    final todays = active
        .where(
          (item) =>
              item.effective.phaseAt(now) != SessionPhase.ongoing &&
              (item.effective.day == today ||
                  (item.effective.day.isBefore(today) &&
                      item.effective.endsAt.isAfter(
                        DateTime(now.year, now.month, now.day),
                      ))),
        )
        .toList();
    final next = active
        .where((item) => item.effective.phaseAt(now) == SessionPhase.upcoming)
        .firstOrNull;
    final latest = active
        .where((item) => item.loggedAt != null)
        .fold<Session?>(
          null,
          (last, item) => last == null || item.loggedAt!.isAfter(last.loggedAt!)
              ? item
              : last,
        );
    final percent = latest?.percent;
    final encouragement = percent == null || percent < 100
        ? s.motivationBase
        : percent > 100
        ? s.motivationExceed
        : s.motivationAchieve;
    return PageBody(
      children: [
        PageTitle(
          s.today,
          eyebrow: MaterialLocalizations.of(context).formatFullDate(now),
          action: state.projects.isEmpty
              ? null
              : FilledButton.icon(
                  onPressed: create,
                  icon: const Icon(Icons.add),
                  label: Text(s.newProject),
                ),
        ),
        _Hero(
          title: s.todayTitle,
          subtitle: state.prefs.motivation ? s.todayBody : s.tagline,
          level: state.prefs.motivation && latest != null
              ? (latest.percent ?? 0) >= 100
                    ? 3
                    : 2
              : 1,
        ),
        const SizedBox(height: 20),
        if (state.projects.isEmpty)
          BlankPanel(
            icon: Icons.auto_awesome_outlined,
            title: s.noProjects,
            body: s.noProjectsBody,
            action: FilledButton.icon(
              onPressed: create,
              icon: const Icon(Icons.add),
              label: Text(s.newProject),
            ),
          )
        else
          AdaptiveColumns(
            first: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (ongoing.isNotEmpty) ...[
                  Text(s.ongoingSessions, style: context.type.titleLarge),
                  const SizedBox(height: 10),
                  for (final item in ongoing)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _dashboardSession(item, featured: true),
                    ),
                ],
                if (todays.isNotEmpty || ongoing.isEmpty) ...[
                  Text(s.todaySchedule, style: context.type.titleLarge),
                  const SizedBox(height: 10),
                  if (todays.isEmpty)
                    BlankPanel(
                      icon: Icons.event_available_outlined,
                      title: s.noToday,
                    ),
                  for (final item in todays)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: _dashboardSession(item),
                    ),
                ],
                if (due.isNotEmpty) ...[
                  const SizedBox(height: 18),
                  Text(
                    '${s.needsLog} · ${context.number(due.length)}',
                    style: context.type.titleLarge,
                  ),
                  const SizedBox(height: 10),
                  for (final item in due.take(5))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: _dashboardSession(item),
                    ),
                ],
              ],
            ),
            second: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(s.upNext, style: context.type.titleLarge),
                const SizedBox(height: 10),
                if (next == null)
                  BlankPanel(icon: Icons.schedule_outlined, title: s.noUpcoming)
                else
                  _dashboardSession(next),
                if (state.prefs.motivation) ...[
                  const SizedBox(height: 16),
                  Panel(
                    child: Row(
                      children: [
                        Mark(
                          size: 34,
                          level: percent != null && percent >= 100 ? 3 : 2,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            encouragement,
                            style: context.type.bodyLarge,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }

  Widget _dashboardSession(Session item, {bool featured = false}) =>
      SessionCard(
        session: item,
        now: now,
        project: state.projects[item.projectId]!,
        featured: featured,
        goToProject: () => openProject(item.projectId),
        action: (action) => sessionAction(item, action),
      );
}

class _Hero extends StatelessWidget {
  const _Hero({
    required this.title,
    required this.subtitle,
    required this.level,
  });
  final String title, subtitle;
  final int level;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final compact = box.maxWidth < 580;
      final colors = context.colors;
      return ClipRRect(
        borderRadius: BorderRadius.circular(27),
        child: Stack(
          children: [
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: AlignmentDirectional.topStart,
                    end: AlignmentDirectional.bottomEnd,
                    colors: [
                      colors.primaryContainer,
                      Color.lerp(
                        colors.primaryContainer,
                        colors.tertiaryContainer,
                        .34,
                      )!,
                    ],
                  ),
                ),
              ),
            ),
            PositionedDirectional(
              end: compact ? -55 : 20,
              bottom: -53,
              child: ExcludeSemantics(
                child: Opacity(
                  opacity: compact ? .12 : .30,
                  child: Mark(
                    size: compact ? 194 : 280,
                    level: level,
                    decorative: true,
                  ),
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.symmetric(
                vertical: compact ? 25 : 36,
                horizontal: compact ? 21 : 34,
              ),
              child: SizedBox(
                width: compact ? double.infinity : box.maxWidth * .55,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: context.type.displaySmall?.copyWith(
                        color: colors.onPrimaryContainer,
                        fontSize: compact ? 31 : 43,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      subtitle,
                      style: context.type.bodyLarge?.copyWith(
                        color: colors.onPrimaryContainer,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    },
  );
}

class _SessionStatus extends StatelessWidget {
  const _SessionStatus({
    required this.session,
    required this.project,
    required this.now,
  });

  final Session session;
  final Project project;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final window = session.effective;
    final phase = window.phaseAt(now);
    final active = project.status == ProjectStatus.active;
    final ongoing = active && phase == SessionPhase.ongoing;
    final recorded = session.progressState;
    final pausedAt = project.pausedAt;
    final result = switch (recorded) {
      ProgressState.unlogged when ongoing => null,
      ProgressState.unlogged
          when pausedAt != null && window.endsAt.isAfter(pausedAt) =>
        s.paused,
      ProgressState.unlogged when phase == SessionPhase.elapsed =>
        s.sessionAwaitingProgress,
      ProgressState.unlogged when active => s.planned,
      ProgressState.unlogged => s.notLogged,
      ProgressState.unrated => s.unrated,
      ProgressState.zero => s.sessionNoAchievement,
      ProgressState.rated when session.percent! < 100 =>
        s.sessionPartialAchievement,
      ProgressState.rated => s.sessionAchieved,
    };
    final style = context.type.labelMedium?.copyWith(
      color: context.colors.onSurfaceVariant,
    );
    return Wrap(
      spacing: 6,
      runSpacing: 3,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (ongoing)
          DecoratedBox(
            decoration: BoxDecoration(
              color: context.colors.primaryContainer,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              child: Text(
                s.sessionOngoing,
                style: style?.copyWith(
                  color: context.colors.onPrimaryContainer,
                ),
              ),
            ),
          ),
        if (result != null)
          Tooltip(
            message: result,
            child: Text(
              result,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: style,
            ),
          ),
        if (session.percent case final percent?)
          Text(context.percentage(percent), style: style),
      ],
    );
  }
}

class SessionMenu extends StatelessWidget {
  const SessionMenu({
    super.key,
    required this.session,
    required this.action,
    this.allowReschedule = true,
  });
  final Session session;
  final ValueChanged<SessionAction> action;
  final bool allowReschedule;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    return PopupMenuButton<SessionAction>(
      onSelected: action,
      itemBuilder: (_) => [
        PopupMenuItem(
          value: SessionAction.log,
          child: Text(session.loggedAt == null ? s.log : s.editLog),
        ),
        PopupMenuItem(value: SessionAction.plan, child: Text(s.plan)),
        if (allowReschedule) ...[
          PopupMenuItem(value: SessionAction.move, child: Text(s.reschedule)),
          if (session.alternate != null)
            PopupMenuItem(
              value: SessionAction.original,
              child: Text(s.restoreTime),
            ),
        ],
      ],
    );
  }
}

class SessionCard extends StatelessWidget {
  const SessionCard({
    super.key,
    required this.session,
    required this.now,
    required this.action,
    required this.project,
    this.goToProject,
    this.allowReschedule = true,
    this.featured = false,
  });
  final Session session;
  final DateTime now;
  final Project project;
  final VoidCallback? goToProject;
  final ValueChanged<SessionAction> action;
  final bool allowReschedule, featured;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final effective = session.effective;
    final hasNotes = session.expected.isNotEmpty || session.actual.isNotEmpty;
    final colors = context.colors;
    return Panel(
      color: featured
          ? Color.alphaBlend(
              colors.primary.withValues(alpha: .12),
              colors.surfaceContainerLow,
            )
          : null,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (goToProject != null)
                      Semantics(
                        button: true,
                        child: InkWell(
                          onTap: goToProject,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 3),
                            child: Text(
                              project.name,
                              style: context.type.titleMedium,
                            ),
                          ),
                        ),
                      ),
                    Text(
                      context.date(effective.day),
                      style: goToProject == null
                          ? context.type.titleMedium
                          : context.type.labelLarge,
                    ),
                    Text(
                      context.window(effective),
                      style: TextStyle(color: context.colors.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              SessionMenu(
                session: session,
                action: action,
                allowReschedule: allowReschedule,
              ),
            ],
          ),
          if (session.alternate != null)
            Padding(
              padding: const EdgeInsets.only(top: 5),
              child: Text(
                '${s.alternate} · ${s.original} ${context.date(session.original.day)} · ${context.window(session.original)}',
                style: context.type.bodySmall?.copyWith(
                  color: context.colors.onSurfaceVariant,
                ),
              ),
            ),
          if (hasNotes) ...[
            const SizedBox(height: 8),
            if (session.expected.isNotEmpty)
              _Note(s.expected, session.expected),
            if (session.actual.isNotEmpty) _Note(s.actual, session.actual),
          ],
          if (featured) ...[
            const SizedBox(height: 8),
            _SessionTimeRemaining(window: effective, now: now),
          ],
          const SizedBox(height: 6),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            children: [
              _SessionStatus(session: session, project: project, now: now),
              TextButton.icon(
                onPressed: () => action(SessionAction.log),
                icon: const Icon(Icons.edit_outlined, size: 17),
                label: Text(session.loggedAt == null ? s.log : s.editLog),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SessionTimeRemaining extends StatelessWidget {
  const _SessionTimeRemaining({required this.window, required this.now});

  final WorkWindow window;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final end = window.endsAt;
    final start = window.startsAt;
    final minutes =
        (end.difference(now).inMicroseconds / Duration.microsecondsPerMinute)
            .ceil();
    final fraction =
        now.difference(start).inMicroseconds /
        end.difference(start).inMicroseconds;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          context.strings.sessionTimeLeft(context.number(minutes)),
          style: context.type.labelMedium,
        ),
        const SizedBox(height: 6),
        ExcludeSemantics(
          child: LinearProgressIndicator(
            value: fraction,
            minHeight: 4,
            borderRadius: BorderRadius.circular(4),
          ),
        ),
      ],
    );
  }
}

class _Note extends StatelessWidget {
  const _Note(this.label, this.value);
  final String label, value;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: '$label  ',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          TextSpan(text: value),
        ],
      ),
      maxLines: 3,
      overflow: TextOverflow.ellipsis,
    ),
  );
}

class ProjectsView extends StatelessWidget {
  const ProjectsView({
    super.key,
    required this.state,
    required this.open,
    required this.create,
    required this.projectAction,
  });
  final Workspace state;
  final ValueChanged<int> open;
  final VoidCallback create;
  final void Function(Project, ProjectAction) projectAction;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final projects = state.projects.values.toList()
      ..sort((a, b) {
        final order = a.status.index.compareTo(b.status.index);
        return order != 0 ? order : b.id.compareTo(a.id);
      });
    return PageBody(
      children: [
        PageTitle(
          s.projects,
          action: FilledButton.icon(
            onPressed: create,
            icon: const Icon(Icons.add),
            label: Text(s.newProject),
          ),
        ),
        if (projects.isEmpty)
          BlankPanel(
            icon: Icons.folder_outlined,
            title: s.noProjects,
            body: s.noProjectsBody,
          ),
        LayoutBuilder(
          builder: (context, box) {
            final columns = box.maxWidth >= 940
                ? 3
                : box.maxWidth >= 630
                ? 2
                : 1;
            return Wrap(
              spacing: 14,
              runSpacing: 14,
              children: [
                for (final project in projects)
                  SizedBox(
                    key: ValueKey(project.id),
                    width: (box.maxWidth - 14 * (columns - 1)) / columns,
                    child: _ProjectCard(
                      project: project,
                      count: state.forProject(project.id).length,
                      tap: () => open(project.id),
                      onAction: (action) => projectAction(project, action),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _ProjectCard extends StatefulWidget {
  const _ProjectCard({
    required this.project,
    required this.count,
    required this.tap,
    required this.onAction,
  });
  final Project project;
  final int count;
  final VoidCallback tap;
  final ValueChanged<ProjectAction> onAction;

  @override
  State<_ProjectCard> createState() => _ProjectCardState();
}

class _ProjectCardState extends State<_ProjectCard> {
  final menu = MenuController();

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final project = widget.project;
    return Material(
      color: colors.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: colors.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: widget.tap,
        onLongPress: menu.open,
        onSecondaryTap: menu.open,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _ProjectStatus(project.status),
                        const SizedBox(height: 12),
                        Text(
                          project.name,
                          style: context.type.titleLarge,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  Column(
                    children: [
                      Icon(
                        Icons.arrow_forward,
                        textDirection: Directionality.of(context),
                        color: colors.primary,
                        size: 18,
                      ),
                      _ProjectActionsMenu(
                        project: project,
                        compact: true,
                        controller: menu,
                        onAction: widget.onAction,
                      ),
                    ],
                  ),
                ],
              ),
              if (project.description.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    project.description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              const SizedBox(height: 12),
              Text(
                context.sessionCount(widget.count),
                style: context.type.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
              Text(
                context.projectPeriod(project),
                style: context.type.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProjectStatus extends StatelessWidget {
  const _ProjectStatus(this.status);

  final ProjectStatus status;

  @override
  Widget build(BuildContext context) {
    final label = projectStatus(context.strings, status);
    return Tooltip(
      message: label,
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: context.type.labelMedium?.copyWith(
          color: context.colors.primary,
        ),
      ),
    );
  }
}

class ProjectHeader extends StatelessWidget implements PreferredSizeWidget {
  const ProjectHeader({
    super.key,
    required this.project,
    required this.back,
    required this.onAction,
    required this.compact,
    required this.primary,
    required this.toolbarHeight,
  });

  final Project project;
  final VoidCallback back;
  final ValueChanged<ProjectAction> onAction;
  final bool compact, primary;
  final double toolbarHeight;

  @override
  Size get preferredSize => Size.fromHeight(toolbarHeight);

  @override
  Widget build(BuildContext context) {
    final period = context.projectPeriod(project);
    return AppBar(
      primary: primary,
      toolbarHeight: toolbarHeight,
      leading: BackButton(onPressed: back),
      centerTitle: false,
      titleSpacing: 0,
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          LayoutBuilder(
            builder: (context, box) => Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Tooltip(
                    message: project.name,
                    child: Text(
                      project.name,
                      style: context.type.titleMedium,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: box.maxWidth * .36),
                  child: _ProjectStatus(project.status),
                ),
              ],
            ),
          ),
          Tooltip(
            message: period,
            child: Text(
              period,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.type.bodySmall?.copyWith(
                color: context.colors.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
      actions: [
        _ProjectActionsMenu(
          project: project,
          compact: compact,
          onAction: onAction,
        ),
        const SizedBox(width: 8),
      ],
    );
  }
}

class _ProjectActionsMenu extends StatelessWidget {
  const _ProjectActionsMenu({
    required this.project,
    required this.compact,
    required this.onAction,
    this.controller,
  });

  final Project project;
  final bool compact;
  final ValueChanged<ProjectAction> onAction;
  final MenuController? controller;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final live =
        project.status == ProjectStatus.active ||
        project.status == ProjectStatus.paused;
    return MenuAnchor(
      controller: controller,
      builder: (context, menu, child) {
        void toggle() => menu.isOpen ? menu.close() : menu.open();
        return compact
            ? IconButton(
                tooltip: s.projectActions,
                icon: const Icon(Icons.more_vert),
                onPressed: toggle,
              )
            : OutlinedButton.icon(
                icon: const Icon(Icons.more_horiz),
                label: Text(s.projectActions),
                onPressed: toggle,
              );
      },
      menuChildren: [
        _action(ProjectAction.report, s.report, Icons.insert_chart_outlined),
        if (live) ...[
          _action(ProjectAction.edit, s.editProject, Icons.edit_outlined),
          if (project.days < 3650)
            _action(
              ProjectAction.extend,
              s.extendProject,
              Icons.event_repeat_outlined,
            ),
          if (project.status == ProjectStatus.active)
            _action(
              ProjectAction.pause,
              s.pauseProject,
              Icons.pause_circle_outline,
            )
          else
            _action(
              ProjectAction.resume,
              s.resumeProject,
              Icons.play_circle_outline,
            ),
          _action(ProjectAction.finish, s.finishProject, Icons.flag_outlined),
        ],
        if (project.status != ProjectStatus.archived)
          _action(
            ProjectAction.archive,
            s.archiveProject,
            Icons.archive_outlined,
          ),
        _action(ProjectAction.delete, s.deleteProject, Icons.delete_outline),
      ],
    );
  }

  Widget _action(ProjectAction action, String label, IconData icon) =>
      MenuItemButton(
        onPressed: () => onAction(action),
        leadingIcon: Icon(icon),
        child: Text(label),
      );
}

enum _Filter { all, past, upcoming }

class ProjectView extends StatefulWidget {
  const ProjectView({
    super.key,
    required this.project,
    required this.sessions,
    required this.now,
    required this.sessionAction,
  });
  final Project project;
  final List<Session> sessions;
  final DateTime now;
  final void Function(Session, SessionAction) sessionAction;

  @override
  State<ProjectView> createState() => _ProjectViewState();
}

class _ProjectViewState extends State<ProjectView> {
  _Filter filter = _Filter.all;
  int page = 0;
  static const pageSize = 20;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final project = widget.project;
    final live =
        project.status == ProjectStatus.active ||
        project.status == ProjectStatus.paused;
    final results = widget.sessions
        .where(
          (item) => switch (filter) {
            _Filter.all => true,
            _Filter.past =>
              item.effective.phaseAt(widget.now) == SessionPhase.elapsed,
            _Filter.upcoming =>
              item.effective.phaseAt(widget.now) == SessionPhase.upcoming,
          },
        )
        .toList();
    final pageCount = math.max(1, (results.length / pageSize).ceil());
    final current = math.min(page, pageCount - 1);
    final visible = results.skip(current * pageSize).take(pageSize).toList();
    return PageBody(
      children: [
        if (project.description.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(project.description, style: context.type.bodyLarge),
          ),
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          children: [
            Text(s.sessions, style: context.type.titleLarge),
            Text(
              context.sessionCount(widget.sessions.length),
              style: context.type.bodySmall?.copyWith(
                color: context.colors.onSurfaceVariant,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            for (final (value, label) in [
              (_Filter.all, s.allSessions),
              (_Filter.past, s.past),
              (_Filter.upcoming, s.upcoming),
            ])
              FilterChip(
                label: Text(label),
                selected: value == filter,
                onSelected: (_) => setState(() {
                  filter = value;
                  page = 0;
                }),
              ),
          ],
        ),
        const SizedBox(height: 10),
        if (visible.isEmpty)
          BlankPanel(icon: Icons.event_busy_outlined, title: s.noSessions)
        else
          LayoutBuilder(
            builder: (context, box) {
              if (box.maxWidth >= 730) {
                return _SessionTable(
                  sessions: visible,
                  now: widget.now,
                  project: project,
                  action: widget.sessionAction,
                  allowReschedule: live,
                );
              }
              return Column(
                children: [
                  for (final session in visible)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: SessionCard(
                        session: session,
                        now: widget.now,
                        project: project,
                        action: (action) =>
                            widget.sessionAction(session, action),
                        allowReschedule: live,
                      ),
                    ),
                ],
              );
            },
          ),
        if (pageCount > 1)
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                IconButton(
                  tooltip: s.previousPage,
                  onPressed: current == 0
                      ? null
                      : () => setState(() => page = current - 1),
                  icon: const BackButtonIcon(),
                ),
                Text(
                  '${context.number(current + 1)} / ${context.number(pageCount)}',
                ),
                IconButton(
                  tooltip: s.nextPage,
                  onPressed: current + 1 >= pageCount
                      ? null
                      : () => setState(() => page = current + 1),
                  icon: const Icon(Icons.arrow_forward),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _SessionTable extends StatelessWidget {
  const _SessionTable({
    required this.sessions,
    required this.now,
    required this.project,
    required this.action,
    required this.allowReschedule,
  });
  final List<Session> sessions;
  final DateTime now;
  final Project project;
  final void Function(Session, SessionAction) action;
  final bool allowReschedule;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    return Panel(
      padding: const EdgeInsets.all(4),
      child: LayoutBuilder(
        builder: (context, box) {
          final noteWidth = ((box.maxWidth - 515) / 2).clamp(80.0, 240.0);
          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: ConstrainedBox(
              constraints: BoxConstraints(minWidth: box.maxWidth),
              child: DataTable(
                columnSpacing: 15,
                horizontalMargin: 12,
                dataRowMinHeight: 58,
                dataRowMaxHeight: 88,
                columns: [
                  for (final text in [
                    s.date,
                    s.time,
                    s.expected,
                    s.actual,
                    s.status,
                  ])
                    DataColumn(label: Text(text)),
                  const DataColumn(label: SizedBox.shrink()),
                ],
                rows: [
                  for (final item in sessions)
                    DataRow(
                      key: ValueKey(item.id),
                      cells: [
                        DataCell(
                          SizedBox(
                            width: 120,
                            child: Text(context.date(item.effective.day)),
                          ),
                        ),
                        DataCell(
                          SizedBox(
                            width: 142,
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  context.window(item.effective),
                                  maxLines: 2,
                                ),
                                if (item.alternate != null)
                                  Tooltip(
                                    message:
                                        '${s.original} · ${context.date(item.original.day)} · ${context.window(item.original)}',
                                    child: Text(
                                      s.alternate,
                                      style: context.type.labelSmall?.copyWith(
                                        color: context.colors.primary,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                        DataCell(
                          _tableText(item.expected, noteWidth),
                          onTap: () => action(item, SessionAction.plan),
                        ),
                        DataCell(
                          _tableText(item.actual, noteWidth),
                          onTap: () => action(item, SessionAction.log),
                        ),
                        DataCell(
                          SizedBox(
                            width: 105,
                            child: _SessionStatus(
                              session: item,
                              project: project,
                              now: now,
                            ),
                          ),
                          onTap: () => action(item, SessionAction.log),
                        ),
                        DataCell(
                          SessionMenu(
                            session: item,
                            action: (value) => action(item, value),
                            allowReschedule: allowReschedule,
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _tableText(String text, double width) => SizedBox(
    width: width,
    child: text.isEmpty
        ? const Text('—')
        : Tooltip(
            message: text,
            child: Text(text, maxLines: 3, overflow: TextOverflow.ellipsis),
          ),
  );
}
