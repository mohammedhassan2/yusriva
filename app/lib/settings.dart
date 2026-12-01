import 'dart:io';

import 'package:material_ui/material_ui.dart';

import 'domain.dart';
import 'ui.dart';

class SettingsView extends StatelessWidget {
  const SettingsView({
    super.key,
    required this.prefs,
    required this.change,
    required this.permission,
    required this.export,
    required this.restore,
    required this.retryReminders,
    required this.reminderError,
    required this.showTitle,
  });
  final Preferences prefs;
  final void Function(Record) change;
  final void Function(bool exact) permission;
  final VoidCallback export, restore, retryReminders;
  final bool reminderError;
  final bool showTitle;

  static const languages = {
    'ar': 'العربية',
    'en': 'English',
    'es': 'Español',
    'fr': 'Français',
    'zh': '简体中文',
    'hi': 'हिन्दी',
  };

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final modes = {
      Appearance.system: s.system,
      Appearance.light: s.light,
      Appearance.dark: s.dark,
    };
    final names = {
      Accent.teal: s.teal,
      Accent.blue: s.blue,
      Accent.violet: s.violet,
      Accent.coral: s.coral,
      Accent.amber: s.amber,
    };
    return PageBody(
      children: [
        if (showTitle) PageTitle(s.settings),
        AdaptiveColumns(
          breakpoint: 865,
          firstFlex: 2,
          first: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Panel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _Heading(icon: Icons.palette_outlined, label: s.appearance),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        for (final mode in Appearance.values)
                          ChoiceChip(
                            label: Text(modes[mode]!),
                            selected: prefs.appearance == mode,
                            onSelected: (_) =>
                                change({'appearance': mode.name}),
                          ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Text(s.primaryColor, style: context.type.titleSmall),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final accent in Accent.values)
                          Tooltip(
                            message: names[accent]!,
                            child: Semantics(
                              selected: prefs.accent == accent,
                              label: names[accent],
                              button: true,
                              child: InkResponse(
                                onTap: () => change({'accent': accent.name}),
                                radius: 25,
                                child: Container(
                                  width: 46,
                                  height: 46,
                                  padding: const EdgeInsets.all(4),
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: prefs.accent == accent
                                          ? context.colors.primary
                                          : Colors.transparent,
                                      width: 2,
                                    ),
                                  ),
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: accents[accent],
                                    ),
                                    child: prefs.accent == accent
                                        ? const Icon(
                                            Icons.check,
                                            color: Colors.white,
                                            size: 19,
                                          )
                                        : null,
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: TextButton(
                        onPressed:
                            prefs.appearance == Appearance.system &&
                                prefs.accent == Accent.teal
                            ? null
                            : () => change({
                                'appearance': Appearance.system.name,
                                'accent': Accent.teal.name,
                              }),
                        child: Text(s.resetAppearance),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Panel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _Heading(icon: Icons.language, label: s.language),
                    const SizedBox(height: 12),
                    DropdownMenu<String>(
                      expandedInsets: EdgeInsets.zero,
                      initialSelection: prefs.language ?? '',
                      key: ValueKey(prefs.language),
                      dropdownMenuEntries: [
                        DropdownMenuEntry(value: '', label: s.system),
                        for (final item in languages.entries)
                          DropdownMenuEntry(value: item.key, label: item.value),
                      ],
                      onSelected: (value) {
                        if (value != null) {
                          change({'language': value.isEmpty ? null : value});
                        }
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Panel(
                child: _switch(
                  s.motivation,
                  prefs.motivation,
                  (value) => change({'motivation': value}),
                  icon: Icons.spa_outlined,
                ),
              ),
              const SizedBox(height: 16),
              Panel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _Heading(icon: Icons.storage_outlined, label: s.data),
                    const SizedBox(height: 6),
                    Text(s.privacy),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 10,
                      runSpacing: 8,
                      children: [
                        OutlinedButton.icon(
                          onPressed: export,
                          icon: const Icon(Icons.file_upload_outlined),
                          label: Text(s.backup),
                        ),
                        OutlinedButton.icon(
                          onPressed: restore,
                          icon: const Icon(Icons.file_download_outlined),
                          label: Text(s.restore),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          second: Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _Heading(
                  icon: Icons.notifications_outlined,
                  label: s.notifications,
                ),
                const SizedBox(height: 8),
                _switch(
                  s.allNotifications,
                  prefs.notifications,
                  (value) => change({'notifications': value}),
                ),
                if (prefs.notifications) ...[
                  if (Platform.isAndroid || Platform.isIOS || Platform.isMacOS)
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: TextButton(
                        onPressed: () => permission(false),
                        child: Text(s.permission),
                      ),
                    ),
                  if (Platform.isAndroid)
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: TextButton(
                        onPressed: () => permission(true),
                        child: Text(s.exactPermission),
                      ),
                    ),
                  if (Platform.isLinux)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(s.linuxNotifications),
                    ),
                  for (final kind in ReminderKind.values) ...[
                    _switch(reminderKind(s, kind), prefs.kinds.contains(kind), (
                      value,
                    ) {
                      final set = {...prefs.kinds};
                      if (value) {
                        set.add(kind);
                      } else {
                        set.remove(kind);
                      }
                      change({'kinds': set.map((kind) => kind.name).toList()});
                    }),
                    if (kind == ReminderKind.prepare &&
                        prefs.kinds.contains(kind))
                      _number(
                        context,
                        s.leadMinutes,
                        prefs.lead,
                        1,
                        120,
                        (value) => change({'lead': value}),
                      ),
                    if (kind == ReminderKind.followUp &&
                        prefs.kinds.contains(kind))
                      _number(
                        context,
                        s.frequency,
                        prefs.frequency,
                        1,
                        7,
                        (value) => change({'frequency': value}),
                      ),
                  ],
                  const Divider(height: 20),
                  _switch(
                    s.sound,
                    prefs.sound,
                    (value) => change({'sound': value}),
                  ),
                  if (Platform.isAndroid)
                    _switch(
                      s.vibration,
                      prefs.vibration,
                      (value) => change({'vibration': value}),
                    ),
                  _switch(
                    s.quietHours,
                    prefs.quiet,
                    (value) => change({'quiet': value}),
                  ),
                  if (prefs.quiet) ...[
                    ChoiceTile(
                      label: s.startTime,
                      value: context.clock(prefs.quietStart),
                      icon: Icons.bedtime_outlined,
                      onTap: () async {
                        final value = await pickClock(
                          context,
                          prefs.quietStart,
                        );
                        if (value != null && context.mounted) {
                          change({'quietStart': value});
                        }
                      },
                    ),
                    ChoiceTile(
                      label: s.endTime,
                      value: context.clock(prefs.quietEnd),
                      icon: Icons.wb_sunny_outlined,
                      onTap: () async {
                        final value = await pickClock(context, prefs.quietEnd);
                        if (value != null && context.mounted) {
                          change({'quietEnd': value});
                        }
                      },
                    ),
                  ],
                ],
                if (reminderError) ...[
                  const SizedBox(height: 8),
                  Text(
                    s.notificationFailure,
                    style: TextStyle(color: context.colors.error),
                  ),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: TextButton(
                      onPressed: retryReminders,
                      child: Text(s.retry),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _switch(
    String title,
    bool value,
    ValueChanged<bool> changed, {
    IconData? icon,
  }) => SwitchListTile(
    contentPadding: EdgeInsets.zero,
    secondary: icon == null ? null : Icon(icon),
    value: value,
    onChanged: changed,
    title: Text(title),
  );

  Widget _number(
    BuildContext context,
    String title,
    int value,
    int min,
    int max,
    ValueChanged<int> onChanged,
  ) => Padding(
    padding: const EdgeInsetsDirectional.only(start: 9, bottom: 4),
    child: Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(title),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              tooltip: context.strings.decrease,
              onPressed: value > min ? () => onChanged(value - 1) : null,
              icon: const Icon(Icons.remove),
            ),
            Text(context.number(value), style: context.type.labelLarge),
            IconButton(
              tooltip: context.strings.increase,
              onPressed: value < max ? () => onChanged(value + 1) : null,
              icon: const Icon(Icons.add),
            ),
          ],
        ),
      ],
    ),
  );
}

class _Heading extends StatelessWidget {
  const _Heading({required this.icon, required this.label});
  final IconData icon;
  final String label;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(icon, color: context.colors.primary),
      const SizedBox(width: 10),
      Expanded(child: Text(label, style: context.type.titleLarge)),
    ],
  );
}
