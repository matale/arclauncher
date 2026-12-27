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
import 'package:arclauncher/providers/settings_service.dart';
import 'package:arclauncher/providers/upcoming_tasks_service.dart';
import 'package:arclauncher/widgets/rounded_switch_list_tile.dart';
import 'package:arclauncher/widgets/settings/focusable_settings_tile.dart';
import 'package:arclauncher/widgets/settings/settings_theme.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class TasksPanelPage extends StatelessWidget {
  static const String routeName = "tasks_panel";

  const TasksPanelPage({super.key});

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context)!;
    final settings = context.watch<SettingsService>();
    final tasksService = context.watch<UpcomingTasksService>();
    final url = settings.tasksServerUrl;
    final key = settings.tasksApiKey;
    final bodyMedium = Theme.of(context).textTheme.bodyMedium;
    final bodySmall = Theme.of(context).textTheme.bodySmall;

    return Column(
      children: [
        SettingsPageHeader(title: localizations.tasksSectionTitle),
        Expanded(
          child: ListView(
            children: [
              RoundedSwitchListTile(
                autofocus: true,
                value: settings.showTasksSection,
                onChanged: settings.setShowTasksSection,
                title: Text(localizations.showTasksSection, style: bodyMedium),
                secondary: const Icon(Icons.task_alt),
              ),
              FocusableSettingsTile(
                leading: const Icon(Icons.dns_outlined),
                title: Text(localizations.tasksServerAddress, style: bodyMedium),
                subtitle: Text(
                  url.isEmpty ? localizations.unsplashNotSet : url,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: bodySmall,
                ),
                onPressed: () async {
                  final value = await _askText(
                    context,
                    localizations.tasksServerAddress,
                    url,
                    localizations.tasksServerAddressHelp,
                    TextInputType.url,
                  );
                  if (value != null) await settings.setTasksServerUrl(value);
                },
              ),
              FocusableSettingsTile(
                leading: const Icon(Icons.key),
                title: Text(localizations.tasksApiKey, style: bodyMedium),
                subtitle: Text(
                  key.isEmpty ? localizations.unsplashNotSet : "••••${key.length <= 4 ? "" : key.substring(key.length - 4)}",
                  style: bodySmall,
                ),
                onPressed: () async {
                  final value = await _askText(
                    context,
                    localizations.tasksApiKey,
                    key,
                    localizations.tasksApiKeyHelp,
                    TextInputType.text,
                  );
                  if (value != null) await settings.setTasksApiKey(value);
                },
              ),
              if (settings.showTasksSection)
                FocusableSettingsTile(
                  leading: const Icon(Icons.refresh),
                  title: Text(localizations.tasksRefresh, style: bodyMedium),
                  subtitle: Text(_statusLabel(localizations, tasksService.status), style: bodySmall),
                  onPressed: tasksService.refresh,
                ),
            ],
          ),
        ),
      ],
    );
  }

  static String _statusLabel(AppLocalizations localizations, UpcomingTasksStatus status) => switch (status) {
        UpcomingTasksStatus.notSetUp => localizations.tasksStatusNotSetUp,
        UpcomingTasksStatus.invalidAddress => localizations.tasksStatusInvalidAddress,
        UpcomingTasksStatus.loading => localizations.loading,
        UpcomingTasksStatus.ok => localizations.tasksStatusOk,
        UpcomingTasksStatus.keyRejected => localizations.tasksStatusKeyRejected,
        UpcomingTasksStatus.unreachable => localizations.tasksStatusUnreachable,
      };

  static Future<String?> _askText(
    BuildContext context,
    String title,
    String initialValue,
    String help,
    TextInputType keyboardType,
  ) =>
      showDialog<String>(
        context: context,
        builder: (context) => SimpleDialog(
          insetPadding: const EdgeInsets.only(bottom: 120),
          contentPadding: const EdgeInsets.all(24),
          title: Text(title),
          children: [
            Padding(padding: const EdgeInsets.only(bottom: 16), child: Text(help)),
            TextFormField(
              autofocus: true,
              initialValue: initialValue,
              keyboardType: keyboardType,
              autocorrect: false,
              enableSuggestions: false,
              onFieldSubmitted: (value) => Navigator.of(context).pop(value),
            ),
          ],
        ),
      );
}
