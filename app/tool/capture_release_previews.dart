import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import 'package:yusriva/domain.dart';
import 'package:yusriva/main.dart';
import 'package:yusriva/storage.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  const output = String.fromEnvironment('YUSRIVA_PREVIEW_DIR');
  if (output.isEmpty) throw StateError('YUSRIVA_PREVIEW_DIR is required');
  final samples = Directory(output)..createSync(recursive: true);
  final workspace = _sampleWorkspace(DateTime.now());
  for (final (label, size) in [
    ('desktop', const Size(1200, 680)),
    ('mobile', const Size(390, 780)),
  ]) {
    final boundary = GlobalKey();
    runApp(
      MediaQuery(
        data: MediaQueryData(size: size, devicePixelRatio: 1),
        child: OverflowBox(
          alignment: Alignment.topLeft,
          minWidth: size.width,
          maxWidth: size.width,
          minHeight: size.height,
          maxHeight: size.height,
          child: RepaintBoundary(
            key: boundary,
            child: MediaQuery(
              data: MediaQueryData(size: size, devicePixelRatio: 1),
              child: Yusriva(
                key: ValueKey(label),
                localStore: _PreviewStore(workspace),
                systemReminders: false,
              ),
            ),
          ),
        ),
      ),
    );
    // Allow initialization, locale resolution and the initial route to paint.
    await Future<void>.delayed(const Duration(milliseconds: 700));
    WidgetsBinding.instance.scheduleFrame();
    await WidgetsBinding.instance.endOfFrame;
    final render =
        boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await render.toImage(pixelRatio: label == 'mobile' ? 2 : 1);
    try {
      final bytes = (await image.toByteData(format: ui.ImageByteFormat.png))!;
      await File('${samples.path}${Platform.pathSeparator}$label.png')
          .writeAsBytes(bytes.buffer.asUint8List(), flush: true);
    } finally {
      image.dispose();
    }
  }
  exit(0);
}

Workspace _sampleWorkspace(DateTime now) {
  WorkWindow window(DateTime begin, Duration length) {
    final end = begin.add(length);
    return WorkWindow(
      dayOf(begin),
      begin.hour * 60 + begin.minute,
      end.hour * 60 + end.minute,
      null,
    );
  }

  final focus = window(
    now.subtract(const Duration(minutes: 22)),
    const Duration(hours: 1),
  );
  final next = window(
    now.add(const Duration(hours: 5)),
    const Duration(minutes: 45),
  );
  final past = window(
    now.subtract(const Duration(days: 2)),
    const Duration(minutes: 50),
  );
  return Workspace(
    nextId: 6,
    prefs: const Preferences(language: 'en', appearance: Appearance.light),
    projects: {
      1: Project(
        id: 1,
        name: 'Neighborhood field guide',
        description: 'A pocket guide to the trees on my walking route.',
        schedule: focus,
        days: 21,
        weekdays: {focus.day.weekday},
      ),
      2: Project(
        id: 2,
        name: 'Watercolor sketchbook',
        description: 'A little practice every week.',
        schedule: next,
        days: 14,
        weekdays: {next.day.weekday},
      ),
    },
    sessions: {
      3: Session(
        id: 3,
        projectId: 1,
        original: focus,
        expected: 'Sketch two leaf shapes and label their details.',
      ),
      4: Session(
        id: 4,
        projectId: 2,
        original: next,
        expected: 'Mix a palette for a rainy afternoon.',
      ),
      5: Session(
        id: 5,
        projectId: 1,
        original: past,
        expected: 'Walk the first route.',
        actual: 'Marked four trees on the map.',
        percent: 100,
        loggedAt: past.endsAt,
      ),
    },
  );
}

class _PreviewStore implements LocalStore {
  _PreviewStore(this.workspace);
  final Workspace workspace;

  @override
  Future<Workspace> load() async => workspace;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
