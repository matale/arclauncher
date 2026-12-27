/*
 * FLauncher
 * Copyright (C) 2026 LeanBitLab
 *
 * This program is free software: you can redistribute it and/or modify
 * it under the terms of the GNU General Public License as published by
 * the Free Software Foundation, either version 3 of the License, or
 * (at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the
 * GNU General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License
 * along with this program. If not, see <https://www.gnu.org/licenses/>.
 */

import 'dart:async';
import 'dart:convert';

import 'package:arclauncher/models/upcoming_task.dart';
import 'package:arclauncher/providers/settings_service.dart';
import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;

enum UpcomingTasksStatus { notSetUp, invalidAddress, loading, ok, keyRejected, unreachable }

class _KeyRejectedException implements Exception {}

/// Loads the open tasks that are overdue or due within a week from a Cope Tasks
/// server. It only reads, so a key with the `read` scope is enough.
class UpcomingTasksService extends ChangeNotifier {
  static const int daysShown = 7;
  static const Duration refreshInterval = Duration(minutes: 5);

  /// The network is often not up yet when the TV starts or wakes up.
  static const Duration retryInterval = Duration(seconds: 30);
  static const Duration _timeout = Duration(seconds: 15);
  static const int _pageSize = 100;
  static const int _maxPages = 5;

  final SettingsService _settingsService;
  final http.Client _client;
  final DateTime Function() _now;

  List<UpcomingTask> _tasks = const [];
  UpcomingTasksStatus _status = UpcomingTasksStatus.notSetUp;
  (bool, String, String)? _config;
  Future<void>? _pending;
  Timer? _timer;
  bool _disposed = false;

  /// In display order. Empty while the section is switched off.
  List<UpcomingTask> get tasks => _tasks;
  bool get hasTasks => _tasks.isNotEmpty;
  UpcomingTasksStatus get status => _status;

  UpcomingTasksService(this._settingsService, {http.Client? client, DateTime Function()? now})
      : _client = client ?? http.Client(),
        _now = now ?? DateTime.now {
    _settingsService.addListener(_onSettingsChanged);
    _onSettingsChanged();
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    _settingsService.removeListener(_onSettingsChanged);
    _client.close();
    super.dispose();
  }

  /// SettingsService notifies about every setting; only react to ours.
  void _onSettingsChanged() {
    final config = (_settingsService.showTasksSection, _settingsService.tasksServerUrl, _settingsService.tasksApiKey);
    if (config == _config) return;
    _config = config;
    _tasks = const [];
    _pending = null;
    unawaited(refresh());
  }

  /// Never throws; the outcome is in [status]. A failure keeps the tasks already loaded.
  Future<void> refresh() => _pending ??= _refresh(_config!);

  Future<void> _refresh((bool, String, String) config) async {
    // Lets refresh() store the future before _finish() clears it.
    await Future<void>.value();
    if (_disposed || config != _config) return;
    final (enabled, address, key) = config;
    if (!enabled || address.isEmpty || key.isEmpty) {
      return _finish(config, UpcomingTasksStatus.notSetUp);
    }
    final baseUrl = parseServerAddress(address);
    if (baseUrl == null) {
      return _finish(config, UpcomingTasksStatus.invalidAddress);
    }

    _status = UpcomingTasksStatus.loading;
    notifyListeners();

    try {
      final tasks = await _load(baseUrl, key);
      _finish(config, UpcomingTasksStatus.ok, tasks);
    } on _KeyRejectedException {
      _finish(config, UpcomingTasksStatus.keyRejected);
    } catch (e) {
      // Only the type: messages can quote the response, which holds task titles.
      debugPrint('Tasks: refresh failed (${e.runtimeType})');
      _finish(config, UpcomingTasksStatus.unreachable);
    }
  }

  void _finish((bool, String, String) config, UpcomingTasksStatus status, [List<UpcomingTask>? tasks]) {
    // The address or key changed meanwhile: a newer refresh is responsible now.
    if (_disposed || config != _config) return;
    _timer?.cancel();
    _pending = null;
    _status = status;
    if (tasks != null) _tasks = tasks;
    if (status != UpcomingTasksStatus.notSetUp && status != UpcomingTasksStatus.invalidAddress) {
      _timer = Timer(status == UpcomingTasksStatus.unreachable ? retryInterval : refreshInterval, _onTimer);
    }
    notifyListeners();
  }

  /// Stops while another app is in front; the home screen refreshes on resume.
  void _onTimer() {
    final lifecycleState = WidgetsBinding.instance.lifecycleState;
    if (lifecycleState == null || lifecycleState == AppLifecycleState.resumed) {
      unawaited(refresh());
    }
  }

  Future<List<UpcomingTask>> _load(Uri baseUrl, String key) async {
    final now = _now();
    final dueTo = formatTaskDate(DateTime(now.year, now.month, now.day + daysShown - 1));
    final tasks = <UpcomingTask>[];
    String? cursor;
    for (int page = 0; page < _maxPages; page++) {
      final request = http.Request(
        'GET',
        baseUrl.replace(
          path: '${baseUrl.path}/tasks',
          queryParameters: {'status': 'open', 'dueTo': dueTo, 'limit': '$_pageSize', 'cursor': ?cursor},
        ),
      )
        // Never hand the key to another address.
        ..followRedirects = false
        ..headers['Authorization'] = 'Bearer $key';
      final response = await _client.send(request).then(http.Response.fromStream).timeout(_timeout);
      if (response.statusCode == 401 || response.statusCode == 403) throw _KeyRejectedException();
      if (response.statusCode != 200) throw http.ClientException('HTTP ${response.statusCode}');

      final body = jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
      for (final json in body['tasks'] as List<dynamic>) {
        final task = UpcomingTask.fromJson(json as Map<String, dynamic>);
        if (task != null) tasks.add(task);
      }
      cursor = body['nextCursor'] as String?;
      if (cursor == null) break;
    }
    return tasks..sort(UpcomingTask.compare);
  }

  /// Turns what was typed ("example.web.app") into the API base URL, or returns
  /// null if it is not usable. Plain http would expose the key on the network,
  /// so it is only accepted for a server on this device or the emulator's host.
  @visibleForTesting
  static Uri? parseServerAddress(String address) {
    final text = address.trim();
    final uri = Uri.tryParse(text.contains('://') ? text : 'https://$text');
    if (uri == null || uri.host.isEmpty || uri.host.contains('%')) return null;
    const localHosts = {'localhost', '127.0.0.1', '10.0.2.2'};
    if (uri.scheme != 'https' && !(uri.scheme == 'http' && localHosts.contains(uri.host))) return null;
    final path = uri.path.replaceFirst(RegExp(r'/+$'), '');
    return Uri(
      scheme: uri.scheme,
      host: uri.host,
      port: uri.hasPort ? uri.port : null,
      path: path.endsWith('/api/v1') ? path : '$path/api/v1',
    );
  }
}
