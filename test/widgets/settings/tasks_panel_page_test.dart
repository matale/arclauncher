import 'package:arclauncher/l10n/app_localizations.dart';
import 'package:arclauncher/providers/settings_service.dart';
import 'package:arclauncher/providers/upcoming_tasks_service.dart';
import 'package:arclauncher/widgets/settings/interface_settings_page.dart';
import 'package:arclauncher/widgets/settings/tasks_panel_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/mockito.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../mocks.mocks.dart';

void main() {
  late SettingsService settings;
  late MockUpcomingTasksService service;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    settings = SettingsService(await SharedPreferences.getInstance());
    service = MockUpcomingTasksService();
    when(service.status).thenReturn(UpcomingTasksStatus.keyRejected);
  });

  Future<void> pump(WidgetTester tester, Widget home) => tester.pumpWidget(MultiProvider(
        providers: [
          ChangeNotifierProvider<SettingsService>.value(value: settings),
          ChangeNotifierProvider<UpcomingTasksService>.value(value: service),
        ],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          routes: {TasksPanelPage.routeName: (_) => const Material(child: TasksPanelPage())},
          home: Material(child: home),
        ),
      ));

  Future<void> enter(WidgetTester tester, String tile, String value) async {
    await tester.tap(find.text(tile));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), value);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
  }

  testWidgets('saves the address and key, and masks the key', (tester) async {
    await pump(tester, const TasksPanelPage());
    expect(find.text('Not set'), findsNWidgets(2));

    await enter(tester, 'Server address', ' tasks.example ');
    await enter(tester, 'API key', ' cope_abc_secret1234 ');

    expect(settings.tasksServerUrl, 'tasks.example');
    expect(settings.tasksApiKey, 'cope_abc_secret1234');
    expect(find.text('tasks.example'), findsOneWidget);
    expect(find.text('••••1234'), findsOneWidget);
    expect(find.textContaining('secret'), findsNothing);
  });

  testWidgets('shows the status and refreshes once switched on', (tester) async {
    await pump(tester, const TasksPanelPage());
    expect(find.text('Refresh tasks'), findsNothing);

    await tester.tap(find.text('Show Tasks section'));
    await tester.pumpAndSettle();
    expect(settings.showTasksSection, isTrue);
    expect(find.text('The server rejected the API key'), findsOneWidget);

    await tester.tap(find.text('Refresh tasks'));
    verify(service.refresh()).called(1);
  });

  testWidgets('opens from the interface settings', (tester) async {
    await pump(tester, const InterfaceSettingsPage());
    await tester.tap(find.text('Tasks'));
    await tester.pumpAndSettle();
    expect(find.byType(TasksPanelPage), findsOneWidget);
  });
}
