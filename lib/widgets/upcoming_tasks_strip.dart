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

import 'package:arclauncher/l10n/app_localizations.dart';
import 'package:arclauncher/models/upcoming_task.dart';
import 'package:arclauncher/providers/settings_service.dart';
import 'package:arclauncher/providers/upcoming_tasks_service.dart';
import 'package:arclauncher/widgets/app_card.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

/// Total height of [UpcomingTasksStrip]. It has to fit between the status bar and
/// Watch Next, which leaves 74dp on a 1080p TV.
const double kUpcomingTasksStripHeight = 68;

const double _kCardWidth = 190;
const double _kCardHeight = 42;
const double _kCardSpacing = 12;
const double _kMoreWidth = 80;
const Color _kOverdueColor = Color(0xFFFF8A80);
const List<Shadow> _kTextShadow = [Shadow(color: Colors.black54, offset: Offset(1, 1), blurRadius: 8)];

/// One line of upcoming tasks. Display only: it cannot be focused, so the remote
/// skips it, and tasks that do not fit are only counted.
class UpcomingTasksStrip extends StatelessWidget {
  const UpcomingTasksStrip({super.key});

  @override
  Widget build(BuildContext context) {
    final tasks = context.watch<UpcomingTasksService>().tasks;
    if (tasks.isEmpty) return const SizedBox.shrink();

    final localizations = AppLocalizations.of(context)!;
    final timeFormat = context.select<SettingsService, String>((s) => s.timeFormat);
    final now = DateTime.now();

    return RepaintBoundary(
      // The height is fixed, so larger system text would not fit.
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1,
        child: Container(
          height: kUpcomingTasksStripHeight,
          padding: const EdgeInsets.symmetric(horizontal: kLauncherSectionHorizontalPadding + kAppCardHorizontalPadding),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                localizations.tasksSectionTitle,
                maxLines: 1,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  height: 1.2,
                  fontWeight: FontWeight.w600,
                  shadows: _kTextShadow,
                ),
              ),
              const SizedBox(height: 4),
              SizedBox(
                height: _kCardHeight,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final visible = _visibleCount(constraints.maxWidth, tasks.length);
                    return Row(
                      children: [
                        for (final task in tasks.take(visible))
                          Padding(
                            padding: const EdgeInsets.only(right: _kCardSpacing),
                            child: _TaskCard(
                              title: task.title,
                              when: _whenLabel(task, now, localizations, timeFormat),
                              overdue: task.isOverdue(now),
                            ),
                          ),
                        if (visible < tasks.length)
                          Expanded(
                            child: Text(
                              localizations.tasksMore(tasks.length - visible),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: Colors.white, fontSize: 13, shadows: _kTextShadow),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static int _visibleCount(double width, int total) {
    const slot = _kCardWidth + _kCardSpacing;
    if (total * slot <= width) return total;
    return ((width - _kMoreWidth) / slot).floor().clamp(0, total);
  }

  static String _whenLabel(UpcomingTask task, DateTime now, AppLocalizations localizations, String timeFormat) {
    if (task.isOverdue(now)) return localizations.tasksOverdue;

    final String day;
    if (task.date == formatTaskDate(now)) {
      day = localizations.tasksToday;
    } else if (task.date == formatTaskDate(DateTime(now.year, now.month, now.day + 1))) {
      day = localizations.tasksTomorrow;
    } else {
      day = DateFormat.E(localizations.localeName).format(DateTime.parse(task.date));
    }
    final time = task.time;
    if (time == null) return day;
    return '$day ${DateFormat(timeFormat, localizations.localeName).format(DateTime.parse('${task.date} $time'))}';
  }
}

class _TaskCard extends StatelessWidget {
  final String title;
  final String when;
  final bool overdue;

  const _TaskCard({required this.title, required this.when, required this.overdue});

  @override
  Widget build(BuildContext context) => Container(
        width: _kCardWidth,
        height: _kCardHeight,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.5), borderRadius: BorderRadius.circular(8)),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white, fontSize: 13, height: 1.2, fontWeight: FontWeight.w600),
            ),
            Text(
              when,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: overdue ? _kOverdueColor : Colors.white70, fontSize: 11, height: 1.3),
            ),
          ],
        ),
      );
}
