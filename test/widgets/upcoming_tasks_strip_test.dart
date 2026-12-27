import 'package:arclauncher/l10n/app_localizations.dart';
import 'package:arclauncher/models/upcoming_task.dart';
import 'package:arclauncher/providers/settings_service.dart';
import 'package:arclauncher/providers/upcoming_tasks_service.dart';
import 'package:arclauncher/widgets/upcoming_tasks_strip.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:mockito/mockito.dart';
import 'package:provider/provider.dart';

import '../mocks.mocks.dart';

void main() {
  setUpAll(initializeDateFormatting);

  Future<void> pump(WidgetTester tester, List<UpcomingTask> tasks, {double textScale = 1, String timeFormat = 'H:mm'}) {
    tester.view.physicalSize = const Size(1920, 1080);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final service = MockUpcomingTasksService();
    when(service.tasks).thenReturn(tasks);
    final settings = MockSettingsService();
    when(settings.timeFormat).thenReturn(timeFormat);
    return tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<UpcomingTasksService>.value(value: service),
        ChangeNotifierProvider<SettingsService>.value(value: settings),
      ],
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: const Scaffold(body: Align(alignment: Alignment.topLeft, child: UpcomingTasksStrip())),
      ),
    ));
  }

  final now = DateTime.now();
  DateTime day(int offset) => DateTime(now.year, now.month, now.day + offset);
  UpcomingTask task(String title, int offset, [String? time]) =>
      UpcomingTask(id: title, title: title, date: formatTaskDate(day(offset)), time: time);

  testWidgets('shows when each task is due, without anything to focus', (tester) async {
    await pump(tester, [task('A', -1, '09:00'), task('B', 0, '20:00'), task('C', 1), task('D', 3, '08:05')]);

    expect(find.text('Tasks'), findsOneWidget);
    expect(find.text('Overdue'), findsOneWidget);
    expect(find.text('Today 20:00'), findsOneWidget);
    expect(find.text('Tomorrow'), findsOneWidget);
    expect(find.text('${DateFormat.E('en').format(day(3))} 8:05'), findsOneWidget);
    expect(find.textContaining('more'), findsNothing);
    expect(
      find.descendant(of: find.byType(UpcomingTasksStrip), matching: find.byType(Focus)),
      findsNothing,
    );
  });

  testWidgets('uses the time format of the launcher', (tester) async {
    await pump(tester, [task('A', 0, '20:00')], timeFormat: 'h:mm a');
    expect(find.text('Today 8:00 PM'), findsOneWidget);
  });

  testWidgets('counts the tasks that do not fit', (tester) async {
    await pump(tester, [for (int i = 1; i <= 9; i++) task('Task $i', 0)]);
    final shown = find.textContaining('Task ').evaluate().length;
    expect(shown, 4);
    expect(find.text('+5 more'), findsOneWidget);
  });

  testWidgets('keeps its height with long titles and large text', (tester) async {
    await pump(tester, [for (int i = 0; i < 9; i++) task('A very long title ' * 20, 0, '20:00')], textScale: 2);
    expect(tester.takeException(), isNull);
    expect(tester.getSize(find.byType(UpcomingTasksStrip)).height, kUpcomingTasksStripHeight);
  });

  testWidgets('is empty without tasks', (tester) async {
    await pump(tester, []);
    expect(tester.getSize(find.byType(UpcomingTasksStrip)), Size.zero);
  });
}
