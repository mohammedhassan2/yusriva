import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import 'domain.dart';
import 'l10n/generated/strings.dart';

const _numberLocale = 'en_US';

class EnglishNumberMaterialLocalizations
    extends LocalizationsDelegate<MaterialLocalizations> {
  const EnglishNumberMaterialLocalizations();

  @override
  bool isSupported(Locale locale) =>
      supportedLanguages.contains(locale.languageCode);

  @override
  Future<MaterialLocalizations> load(Locale locale) async {
    await GlobalMaterialLocalizations.delegate.load(locale);
    final tag = locale.languageCode;
    return getMaterialTranslation(
      locale,
      DateFormat.y(tag)..useNativeDigits = false,
      DateFormat.yMd(tag)..useNativeDigits = false,
      DateFormat.yMMMd(tag)..useNativeDigits = false,
      DateFormat.MMMEd(tag)..useNativeDigits = false,
      DateFormat.yMMMMEEEEd(tag)..useNativeDigits = false,
      DateFormat.yMMMM(tag)..useNativeDigits = false,
      DateFormat.MMMd(tag)..useNativeDigits = false,
      NumberFormat.decimalPattern(_numberLocale),
      NumberFormat('00', _numberLocale),
    )!;
  }

  @override
  bool shouldReload(EnglishNumberMaterialLocalizations old) => false;
}

extension ContextStrings on BuildContext {
  Strings get strings => Strings.of(this);
  ColorScheme get colors => Theme.of(this).colorScheme;
  TextTheme get type => Theme.of(this).textTheme;

  String number(num value) => NumberFormat.decimalPatternDigits(
    locale: _numberLocale,
    decimalDigits: value == value.roundToDouble() ? 0 : 1,
  ).format(value);

  String percentage(double value) {
    final format = NumberFormat.decimalPercentPattern(
      locale: _numberLocale,
      decimalDigits: value == value.roundToDouble() ? 0 : 1,
    );
    return format.format(value / 100);
  }

  String date(DateTime day) =>
      MaterialLocalizations.of(this).formatShortDate(day);
  String projectPeriod(Project project) =>
      '${date(project.schedule.day)} – ${date(project.lastDay)}';
  String sessionCount(int count) => strings.sessionCount(count, number(count));
  String clock(int minute) => MaterialLocalizations.of(this).formatTimeOfDay(
    TimeOfDay(hour: (minute ~/ 60) % 24, minute: minute % 60),
    alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(this),
  );

  String window(WorkWindow window) =>
      '${clock(window.start)} – ${clock(window.end)}'
      '${window.endOffset >= 1440 ? ' (+${number(1)})' : ''}';
}

String projectStatus(Strings s, ProjectStatus value) => switch (value) {
  ProjectStatus.active => s.active,
  ProjectStatus.paused => s.paused,
  ProjectStatus.finished => s.finished,
  ProjectStatus.archived => s.archived,
};

String reminderKind(Strings s, ReminderKind value) => switch (value) {
  ReminderKind.prepare => s.prepare,
  ReminderKind.start => s.startReminder,
  ReminderKind.end => s.endReminder,
  ReminderKind.review => s.reviewReminder,
  ReminderKind.followUp => s.followReminder,
};

const accents = {
  Accent.teal: Color(0xff166d60),
  Accent.blue: Color(0xff275ca4),
  Accent.violet: Color(0xff7853a0),
  Accent.coral: Color(0xffa74443),
  Accent.amber: Color(0xff875600),
};

ThemeData yusrivaTheme(Brightness brightness, Accent accent) {
  final colors = ColorScheme.fromSeed(
    seedColor: accents[accent]!,
    brightness: brightness,
    dynamicSchemeVariant: DynamicSchemeVariant.fidelity,
  );
  final base = ThemeData(
    colorScheme: colors,
    scaffoldBackgroundColor: colors.surface,
    useMaterial3: true,
  );
  return base.copyWith(
    textTheme: base.textTheme.copyWith(
      displaySmall: base.textTheme.displaySmall?.copyWith(
        fontWeight: FontWeight.w700,
        height: 1.08,
        letterSpacing: -1.15,
      ),
      headlineMedium: base.textTheme.headlineMedium?.copyWith(
        fontWeight: FontWeight.w700,
        letterSpacing: -.55,
      ),
      titleLarge: base.textTheme.titleLarge?.copyWith(
        fontWeight: FontWeight.w700,
        letterSpacing: -.25,
      ),
      titleMedium: base.textTheme.titleMedium?.copyWith(
        fontWeight: FontWeight.w700,
      ),
      bodyLarge: base.textTheme.bodyLarge?.copyWith(height: 1.5),
    ),
    inputDecorationTheme: InputDecorationTheme(
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      alignLabelWithHint: true,
    ),
    dialogTheme: DialogThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(minimumSize: const Size(48, 46)),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(minimumSize: const Size(48, 46)),
    ),
  );
}

class Mark extends StatelessWidget {
  const Mark({
    super.key,
    this.size = 42,
    this.level = 1,
    this.decorative = false,
  });
  final double size;
  final int level;
  final bool decorative;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(size),
    painter: _MarkPainter(
      ink: decorative
          ? context.colors.onPrimaryContainer
          : context.colors.onPrimary,
      background: decorative ? Colors.transparent : context.colors.primary,
      level: level,
    ),
  );
}

class _MarkPainter extends CustomPainter {
  const _MarkPainter({
    required this.ink,
    required this.background,
    required this.level,
  });
  final Color ink, background;
  final int level;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 100, size.height / 100);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(0, 0, 100, 100),
        const Radius.circular(29),
      ),
      Paint()..color = background,
    );
    final pen = Paint()
      ..color = ink
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final stem = Path()
      ..moveTo(37, 77)
      ..cubicTo(39, 63, 51, 49, 65, 36);
    canvas.drawPath(stem, pen);
    canvas.drawPath(
      Path()
        ..moveTo(50, 55)
        ..cubicTo(47, 39, 56, 29, 76, 24)
        ..cubicTo(73, 42, 66, 53, 50, 55)
        ..close(),
      Paint()..color = ink,
    );
    canvas.drawPath(
      Path()
        ..moveTo(43, 64)
        ..cubicTo(33, 62, 25, 53, 24, 39)
        ..cubicTo(39, 42, 46, 49, 43, 64)
        ..close(),
      Paint()..color = ink.withValues(alpha: level >= 2 ? 1 : .68),
    );
    if (level >= 3) {
      canvas.drawCircle(const Offset(79, 17), 3.5, Paint()..color = ink);
    }
  }

  @override
  bool shouldRepaint(_MarkPainter oldDelegate) =>
      oldDelegate.ink != ink ||
      oldDelegate.background != background ||
      oldDelegate.level != level;
}

class Panel extends StatelessWidget {
  const Panel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.color,
  });
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? color;

  @override
  Widget build(BuildContext context) => Material(
    color: color ?? context.colors.surfaceContainerLow,
    shape: RoundedRectangleBorder(
      side: BorderSide(
        color: context.colors.outlineVariant.withValues(alpha: .68),
      ),
      borderRadius: BorderRadius.circular(20),
    ),
    clipBehavior: Clip.antiAlias,
    child: Padding(padding: padding, child: child),
  );
}

class PageBody extends StatelessWidget {
  const PageBody({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => ListView(
      padding: EdgeInsetsDirectional.fromSTEB(
        box.maxWidth >= 700 ? 34 : 18,
        16,
        box.maxWidth >= 700 ? 34 : 18,
        32,
      ),
      children: [
        for (final child in children)
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1280),
              child: SizedBox(width: double.infinity, child: child),
            ),
          ),
      ],
    ),
  );
}

class PageTitle extends StatelessWidget {
  const PageTitle(this.title, {super.key, this.eyebrow, this.action});
  final String title;
  final String? eyebrow;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 20),
    child: Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      alignment: WrapAlignment.spaceBetween,
      spacing: 16,
      runSpacing: 12,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (eyebrow != null) ...[
              Text(
                eyebrow!,
                style: context.type.labelLarge?.copyWith(
                  color: context.colors.primary,
                ),
              ),
              const SizedBox(height: 5),
            ],
            Text(title, style: context.type.headlineMedium),
          ],
        ),
        ?action,
      ],
    ),
  );
}

class BlankPanel extends StatelessWidget {
  const BlankPanel({
    super.key,
    required this.icon,
    required this.title,
    this.body,
    this.action,
  });
  final IconData icon;
  final String title;
  final String? body;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Panel(
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 29, color: context.colors.primary),
          const SizedBox(height: 14),
          Text(title, style: context.type.titleLarge),
          if (body != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                body!,
                style: context.type.bodyLarge?.copyWith(
                  color: context.colors.onSurfaceVariant,
                ),
              ),
            ),
          if (action != null)
            Padding(padding: const EdgeInsets.only(top: 16), child: action),
        ],
      ),
    ),
  );
}

class AdaptiveColumns extends StatelessWidget {
  const AdaptiveColumns({
    super.key,
    required this.first,
    required this.second,
    this.breakpoint = 720,
    this.firstFlex = 3,
  });
  final Widget first, second;
  final int firstFlex;
  final double breakpoint;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      if (box.maxWidth < breakpoint) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [first, const SizedBox(height: 16), second],
        );
      }
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(flex: firstFlex, child: first),
          const SizedBox(width: 18),
          Expanded(flex: 2, child: second),
        ],
      );
    },
  );
}

class FormFrame extends StatelessWidget {
  const FormFrame({
    super.key,
    required this.title,
    required this.body,
    required this.onSave,
  });
  final String title;
  final Widget body;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    return AlertDialog(
      title: Text(title),
      constraints: BoxConstraints(
        maxWidth: math.min(610, MediaQuery.sizeOf(context).width - 28),
      ),
      insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      scrollable: true,
      content: SizedBox(width: 550, child: body),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(s.cancel),
        ),
        FilledButton(onPressed: onSave, child: Text(s.save)),
      ],
    );
  }
}

Future<bool> confirm(
  BuildContext context,
  String title,
  String body,
  String label,
) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(context.strings.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(label),
          ),
        ],
      ),
    ) ??
    false;

Future<int?> pickClock(BuildContext context, int initial) async {
  final time = await showTimePicker(
    context: context,
    initialTime: TimeOfDay(hour: initial ~/ 60, minute: initial % 60),
  );
  return time == null ? null : time.hour * 60 + time.minute;
}

Future<DateTime?> pickDay(BuildContext context, DateTime initial) async {
  final value = await showDatePicker(
    context: context,
    initialDate: initial,
    firstDate: DateTime(1900),
    lastDate: DateTime(9900, 12, 31),
  );
  return value == null ? null : dayOf(value);
}

class ChoiceTile extends StatelessWidget {
  const ChoiceTile({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    required this.onTap,
  });
  final String label, value;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: Icon(icon, color: context.colors.primary),
    title: Text(label),
    subtitle: Text(value),
    trailing: const Icon(Icons.edit_outlined, size: 17),
    onTap: onTap,
  );
}
