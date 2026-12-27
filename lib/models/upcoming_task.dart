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

/// An open task from a Cope Tasks server, with the fields the home screen shows.
class UpcomingTask {
  final String id;
  final String title;

  /// Local calendar date as `YYYY-MM-DD`, which sorts and compares as text.
  final String date;

  /// Local time as `HH:mm`, or null for a task without a time.
  final String? time;

  /// 0 none, 1 low, 2 medium, 3 high.
  final int priority;
  final double sortOrder;

  const UpcomingTask({
    required this.id,
    required this.title,
    required this.date,
    this.time,
    this.priority = 0,
    this.sortOrder = 0,
  });

  /// Returns null for rows the home screen does not list: calendar events and
  /// tasks without a date. A repeating event is returned by the server under the
  /// first date of its series, so it would look overdue forever.
  static UpcomingTask? fromJson(Map<String, dynamic> json) {
    final schedule = json['schedule'] as Map<String, dynamic>?;
    if (json['kind'] != 'task' || schedule == null) return null;
    return UpcomingTask(
      id: json['id'] as String,
      title: json['title'] as String,
      date: schedule['date'] as String,
      time: schedule['time'] as String?,
      priority: json['priority'] as int,
      sortOrder: (json['sortOrder'] as num).toDouble(),
    );
  }

  bool isOverdue(DateTime now) => date.compareTo(formatTaskDate(now)) < 0;

  /// The order Cope Tasks uses in its own lists: by date, then timed tasks by
  /// time, then untimed ones, with the most important first among equals.
  static int compare(UpcomingTask a, UpcomingTask b) {
    int result = a.date.compareTo(b.date);
    if (result == 0) result = (a.time ?? '~').compareTo(b.time ?? '~');
    if (result == 0) result = b.priority.compareTo(a.priority);
    if (result == 0) result = a.sortOrder.compareTo(b.sortOrder);
    return result != 0 ? result : a.id.compareTo(b.id);
  }
}

/// Formats the calendar date of [date] as `YYYY-MM-DD`.
String formatTaskDate(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';
