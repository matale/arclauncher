import 'dart:async';
import 'dart:convert';

import 'package:arclauncher/providers/settings_service.dart';
import 'package:arclauncher/providers/upcoming_tasks_service.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _key = 'cope_k7q2m4x5ab_secret';

Map<String, dynamic> _task(String title, String date, {String kind = 'task', String? time}) => {
      'id': title,
      'kind': kind,
      'title': title,
      'priority': 0,
      'sortOrder': 1,
      'schedule': {'date': date, 'time': time},
    };

http.Response _page(List<Map<String, dynamic>> tasks, {String? nextCursor}) => http.Response.bytes(
      utf8.encode(jsonEncode({'tasks': tasks, 'nextCursor': nextCursor})),
      200,
      headers: {'content-type': 'application/json'},
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<SettingsService> settingsWith({bool show = true, String url = 'tasks.example', String key = _key}) async {
    SharedPreferences.setMockInitialValues({
      'show_tasks_section': show,
      'tasks_server_url': url,
      'tasks_api_key': key,
    });
    return SettingsService(await SharedPreferences.getInstance());
  }

  UpcomingTasksService serviceWith(SettingsService settings, MockClientHandler handler) {
    final service = UpcomingTasksService(settings, client: MockClient(handler), now: () => DateTime(2026, 12, 28, 21));
    addTearDown(service.dispose);
    return service;
  }

  Iterable<String> titles(UpcomingTasksService service) => service.tasks.map((t) => t.title);

  test('asks for open tasks due within the week, with the key as bearer token', () async {
    late http.BaseRequest request;
    final service = serviceWith(await settingsWith(), (r) async {
      request = r;
      return _page([_task('Café ☕', '2026-12-28')]);
    });
    await service.refresh();

    expect(request.method, 'GET');
    expect(request.url.toString(), startsWith('https://tasks.example/api/v1/tasks?'));
    expect(request.url.queryParameters, {'status': 'open', 'dueTo': '2027-01-03', 'limit': '100'});
    expect(request.headers['Authorization'], 'Bearer $_key');
    expect(request.followRedirects, isFalse);
    expect(service.status, UpcomingTasksStatus.ok);
    expect(titles(service), ['Café ☕']);
  });

  test('sorts tasks from all pages and leaves out events', () async {
    final cursors = <String?>[];
    final service = serviceWith(await settingsWith(), (r) async {
      cursors.add(r.url.queryParameters['cursor']);
      return cursors.length == 1
          ? _page([
              _task('Choir', '2026-09-01', kind: 'event', time: '19:00'),
              _task('Untimed', '2026-12-28'),
            ], nextCursor: 'next')
          : _page([_task('Timed', '2026-12-28', time: '20:00'), _task('Overdue', '2026-12-01')]);
    });
    await service.refresh();

    expect(cursors, [null, 'next']);
    expect(titles(service), ['Overdue', 'Timed', 'Untimed']);
  });

  test('stops after five pages', () async {
    int requests = 0;
    final service = serviceWith(await settingsWith(), (r) async {
      requests++;
      return _page([_task('$requests', '2026-12-28')], nextCursor: 'more');
    });
    await service.refresh();
    expect(requests, 5);
    expect(service.tasks, hasLength(5));
  });

  test('makes no request when switched off, not set up, or given an unusable address', () async {
    for (final (settings, status) in [
      (await settingsWith(show: false), UpcomingTasksStatus.notSetUp),
      (await settingsWith(url: ''), UpcomingTasksStatus.notSetUp),
      (await settingsWith(key: ''), UpcomingTasksStatus.notSetUp),
      (await settingsWith(url: 'http://tasks.example'), UpcomingTasksStatus.invalidAddress),
    ]) {
      final service = serviceWith(settings, (_) async => fail('unexpected request'));
      await service.refresh();
      expect(service.status, status);
    }
  });

  test('loads once set up, reloads for a new key and clears when switched off', () async {
    final keys = <String?>[];
    final settings = await settingsWith(show: false);
    final service = serviceWith(settings, (r) async {
      keys.add(r.headers['Authorization']);
      return _page([_task('A', '2026-12-28')]);
    });
    await service.refresh();

    await settings.setShowTasksSection(true);
    await service.refresh();
    expect(titles(service), ['A']);

    await settings.setShowCategoryTitles(true); // unrelated setting
    expect(keys, ['Bearer $_key']);

    await settings.setTasksApiKey('other');
    await service.refresh();
    expect(keys, ['Bearer $_key', 'Bearer other']);

    await settings.setShowTasksSection(false);
    expect(service.tasks, isEmpty);
    await service.refresh();
    expect(service.status, UpcomingTasksStatus.notSetUp);
    expect(keys, hasLength(2));
  });

  test('a failed refresh keeps the tasks and logs neither key nor titles', () async {
    final logs = <String?>[];
    final original = debugPrint;
    debugPrint = (message, {wrapWidth}) => logs.add(message);
    addTearDown(() => debugPrint = original);

    var respond = () async => _page([_task('Private', '2026-12-28')]);
    final service = serviceWith(await settingsWith(), (_) => respond());
    await service.refresh();

    final failures = <(Future<http.Response> Function(), UpcomingTasksStatus)>[
      (() async => http.Response('{}', 401), UpcomingTasksStatus.keyRejected),
      (() async => http.Response('{}', 403), UpcomingTasksStatus.keyRejected),
      (() async => http.Response('{}', 500), UpcomingTasksStatus.unreachable),
      (() async => http.Response('', 302), UpcomingTasksStatus.unreachable),
      (() async => http.Response('<html>Private</html>', 200), UpcomingTasksStatus.unreachable),
      (() async => throw http.ClientException('offline $_key'), UpcomingTasksStatus.unreachable),
    ];
    for (final (failure, status) in failures) {
      respond = failure;
      await service.refresh();
      expect(service.status, status);
      expect(titles(service), ['Private']);
    }
    expect(logs, isNotEmpty);
    expect(logs.join(), isNot(contains('Private')));
    expect(logs.join(), isNot(contains(_key)));
  });

  test('ignores a response for a previous address', () async {
    final slow = Completer<http.Response>();
    final settings = await settingsWith(url: 'old.example');
    final service = serviceWith(
      settings,
      (r) => r.url.host == 'old.example' ? slow.future : Future.value(_page([_task('New', '2026-12-28')])),
    );
    final oldRefresh = service.refresh();
    await pumpEventQueue();
    await settings.setTasksServerUrl('new.example');
    await service.refresh();
    slow.complete(_page([_task('Old', '2026-12-28')]));
    await oldRefresh;

    expect(titles(service), ['New']);
    expect(service.status, UpcomingTasksStatus.ok);
  });

  testWidgets('refreshes every five minutes, sooner after a failure, and not in the background', (tester) async {
    int requests = 0;
    bool online = false;
    final settings = (await tester.runAsync(settingsWith))!;
    final service = UpcomingTasksService(settings, client: MockClient((_) async {
      requests++;
      return online ? _page([]) : http.Response('', 503);
    }));
    await tester.pump();
    await tester.pump();
    expect(requests, 1);

    online = true;
    await tester.pump(UpcomingTasksService.retryInterval);
    await tester.pump();
    expect(requests, 2);
    expect(service.status, UpcomingTasksStatus.ok);

    await tester.pump(UpcomingTasksService.retryInterval);
    expect(requests, 2);
    await tester.pump(UpcomingTasksService.refreshInterval);
    await tester.pump();
    expect(requests, 3);

    for (final state in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pump(UpcomingTasksService.refreshInterval * 3);
    expect(requests, 3);
    for (final state in [AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    service.dispose();
  });

  test('server address', () {
    String? parse(String address) => UpcomingTasksService.parseServerAddress(address)?.toString();
    expect(parse(' tasks.example '), 'https://tasks.example/api/v1');
    expect(parse('https://tasks.example/'), 'https://tasks.example/api/v1');
    expect(parse('https://tasks.example/api/v1/'), 'https://tasks.example/api/v1');
    expect(parse('https://tasks.example:8443/cope'), 'https://tasks.example:8443/cope/api/v1');
    expect(parse('http://127.0.0.1:5000'), 'http://127.0.0.1:5000/api/v1');
    expect(parse('http://10.0.2.2:5000/api/v1'), 'http://10.0.2.2:5000/api/v1');
    for (final bad in ['http://tasks.example', 'http://192.168.0.10:5000', 'ftp://tasks.example', 'https://', 'a b']) {
      expect(parse(bad), isNull, reason: bad);
    }
  });
}
