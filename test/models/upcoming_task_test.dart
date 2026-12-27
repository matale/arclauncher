import 'package:arclauncher/models/upcoming_task.dart';
import 'package:flutter_test/flutter_test.dart';

UpcomingTask task(String id, String date, {String? time, int priority = 0, double sortOrder = 0}) =>
    UpcomingTask(id: id, title: id, date: date, time: time, priority: priority, sortOrder: sortOrder);

void main() {
  // The example response in cope_tasks/contract/openapi.yaml, plus an unknown field.
  Map<String, dynamic> json() => {
        'id': '0193c1e2-7b1c-7e7a-9d0e-3f2a5b6c7d8e',
        'kind': 'task',
        'title': 'Pickup package',
        'parentId': null,
        'sortOrder': 1797444245123,
        'priority': 2,
        'status': 'open',
        'schedule': {'date': '2026-12-16', 'time': '20:00', 'tz': null, 'durationMinutes': null},
        'recurrence': null,
        'somethingNew': true,
      };

  test('parses a task', () {
    final parsed = UpcomingTask.fromJson(json())!;
    expect(parsed.id, '0193c1e2-7b1c-7e7a-9d0e-3f2a5b6c7d8e');
    expect(parsed.title, 'Pickup package');
    expect(parsed.date, '2026-12-16');
    expect(parsed.time, '20:00');
    expect(parsed.priority, 2);
    expect(parsed.sortOrder, 1797444245123);
  });

  test('leaves out events and tasks without a date', () {
    expect(UpcomingTask.fromJson(json()..['kind'] = 'event'), isNull);
    expect(UpcomingTask.fromJson(json()..['schedule'] = null), isNull);
  });

  test('is overdue only before today, whatever the time', () {
    final now = DateTime(2027, 1, 1, 23, 59);
    expect(task('a', '2026-12-31').isOverdue(now), isTrue);
    expect(task('a', '2027-01-01', time: '08:00').isOverdue(now), isFalse);
    expect(task('a', '2027-01-02').isOverdue(now), isFalse);
  });

  test('sorts like Cope Tasks', () {
    final expected = [
      task('overdue', '2026-12-30', time: '23:00'),
      task('early', '2027-01-01', time: '08:00'),
      task('late-high', '2027-01-01', time: '20:00', priority: 3, sortOrder: 9),
      task('late-low', '2027-01-01', time: '20:00', priority: 1),
      task('untimed-high', '2027-01-01', priority: 3, sortOrder: 9),
      task('untimed-first', '2027-01-01', sortOrder: 1),
      task('untimed-second-a', '2027-01-01', sortOrder: 2),
      task('untimed-second-b', '2027-01-01', sortOrder: 2),
      task('tomorrow', '2027-01-02', time: '00:00', priority: 3),
    ];
    final sorted = expected.reversed.toList()..sort(UpcomingTask.compare);
    expect(sorted.map((t) => t.id), expected.map((t) => t.id));
  });
}
