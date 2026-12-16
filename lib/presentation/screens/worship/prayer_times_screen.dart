import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/l10n/worship_strings.dart';
import '../../../core/prayer/location_service.dart';
import '../../../core/prayer/prayer_times.dart';
import '../../../core/prayer/worship_controller.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/noor_icons.dart';
import '../../widgets/noor_ornaments.dart';
import 'worship_widgets.dart';

/// Today's prayer list, the monthly table and the calculation settings.
class PrayerTimesScreen extends StatefulWidget {
  const PrayerTimesScreen({super.key, required this.controller});

  final WorshipController controller;

  @override
  State<PrayerTimesScreen> createState() => _PrayerTimesScreenState();
}

class _PrayerTimesScreenState extends State<PrayerTimesScreen> {
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);

  WorshipController get _controller => widget.controller;

  void _shiftMonth(int delta) => setState(() => _month = DateTime(_month.year, _month.month + delta));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(context.worship('worship.prayerTimes.title')),
        actions: <Widget>[
          IconButton(
            tooltip: context.worship('worship.prayerTimes.settings'),
            icon: const Icon(Icons.tune_rounded),
            onPressed: () => showPrayerSettingsSheet(context, _controller),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: ListenableBuilder(
        listenable: _controller,
        builder: (context, _) {
          final today = _controller.today;
          return NoorPage(
            scrollable: true,
            maxWidth: 780,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                if (today == null)
                  _LocationPromptCard(controller: _controller)
                else ...<Widget>[
                  NextPrayerCard(controller: _controller, showLocationActions: false),
                  const SizedBox(height: 16),
                  _TodayCard(controller: _controller),
                  const SizedBox(height: 16),
                  _MonthCard(controller: _controller, month: _month, onShift: _shiftMonth),
                  const SizedBox(height: 12),
                  Text(
                    context.worship('worship.prayerTimes.highLatitudeNote'),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

class _LocationPromptCard extends StatelessWidget {
  const _LocationPromptCard({required this.controller});

  final WorshipController controller;

  Future<void> _locate(BuildContext context) async {
    final status = await controller.locate(label: context.worship('worship.hub.myLocation'));
    if (!context.mounted) return;
    final message = locationStatusMessage(context, status);
    if (message != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    return SoftCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(Icons.place_outlined, color: noor.goldInk),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  context.worship('worship.hub.setLocation'),
                  style: theme.textTheme.titleMedium,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(context.worship('worship.prayerTimes.noLocation'), style: theme.textTheme.bodySmall),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              FilledButton.icon(
                onPressed: controller.locating ? null : () => _locate(context),
                icon: const Icon(Icons.my_location_rounded, size: 18),
                label: Text(context.worship('worship.settings.useLocation')),
              ),
              OutlinedButton.icon(
                onPressed: () => showManualLocationDialog(context, controller),
                icon: const Icon(Icons.location_city_rounded, size: 18),
                label: Text(context.worship('worship.settings.manualLocation')),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TodayCard extends StatelessWidget {
  const _TodayCard({required this.controller});

  final WorshipController controller;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final times = controller.today!;
    final next = controller.nextPrayerAt(DateTime.now());
    final nextPrayer = next?.prayer;

    return SoftCard(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SectionHeader(
            title: context.worship('worship.prayerTimes.today'),
            subtitle:
                '${formatWorshipDate(context, DateTime.now())} · ${controller.location?.label ?? ''}',
          ),
          const SizedBox(height: 8),
          for (final entry in times.ordered)
            _PrayerRow(
              prayer: entry.key,
              time: entry.value,
              isNext: entry.key == nextPrayer,
              adhan: controller.settings.adhanFor(entry.key),
            ),
          const SizedBox(height: 4),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: () => showPrayerSettingsSheet(context, controller),
              icon: const Icon(Icons.tune_rounded, size: 17),
              label: Text(context.worship('worship.prayerTimes.settings')),
            ),
          ),
          Text(
            context.worship('worship.prayerTimes.disclaimer'),
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 6),
        ],
      ),
    );
  }
}

class _PrayerRow extends StatelessWidget {
  const _PrayerRow({
    required this.prayer,
    required this.time,
    required this.isNext,
    required this.adhan,
  });

  final Prayer prayer;
  final DateTime time;
  final bool isNext;
  final bool adhan;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final highlight = isNext ? noor.gold.withValues(alpha: 0.14) : Colors.transparent;
    return Container(
      margin: const EdgeInsets.only(bottom: 4),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
      decoration: BoxDecoration(
        color: highlight,
        borderRadius: BorderRadius.circular(NoorRadii.small + 2),
      ),
      child: Row(
        children: <Widget>[
          Icon(
            prayerIcon(prayer),
            size: 19,
            color: isNext ? noor.goldInk : theme.colorScheme.onSurfaceVariant,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Row(
              children: <Widget>[
                Flexible(
                  child: Text(
                    prayerLabel(context, prayer),
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: isNext ? noor.goldInk : theme.colorScheme.onSurface,
                    ),
                  ),
                ),
                if (isNext) ...<Widget>[
                  const SizedBox(width: 8),
                  NoorBadge(
                    label: context.worship('worship.prayerTimes.next'),
                    glyph: NoorGlyph.crescent,
                    tint: noor.goldInk,
                  ),
                ],
              ],
            ),
          ),
          if (adhan)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 6),
              child: Icon(Icons.notifications_active_outlined, size: 16, color: noor.accent),
            ),
          Text(
            formatPrayerClock(context, time),
            style: theme.textTheme.titleSmall?.copyWith(
              fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _MonthCard extends StatelessWidget {
  const _MonthCard({required this.controller, required this.month, required this.onShift});

  final WorshipController controller;
  final DateTime month;
  final ValueChanged<int> onShift;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final times = controller.monthTimes(year: month.year, month: month.month);
    final today = DateTime.now();
    return SoftCard(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SectionHeader(
            title: '${monthName(context, month.month)} ${month.year}',
            subtitle: context.worship('worship.prayerTimes.month'),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                IconButton(
                  visualDensity: VisualDensity.compact,
                  icon: Icon(Icons.chevron_left_rounded, color: theme.colorScheme.onSurfaceVariant),
                  onPressed: () => onShift(-1),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  icon: Icon(Icons.chevron_right_rounded, color: theme.colorScheme.onSurfaceVariant),
                  onPressed: () => onShift(1),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          if (times.isEmpty)
            Text(context.worship('worship.prayerTimes.noLocation'), style: theme.textTheme.bodyMedium)
          else
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                columnSpacing: 18,
                horizontalMargin: 4,
                headingRowHeight: 34,
                dataRowMinHeight: 30,
                dataRowMaxHeight: 34,
                headingTextStyle: theme.textTheme.labelSmall?.copyWith(fontWeight: FontWeight.w700),
                dataTextStyle: theme.textTheme.bodySmall,
                columns: <DataColumn>[
                  DataColumn(label: Text(context.worship('worship.prayerTimes.day'))),
                  for (final prayer in Prayer.values)
                    DataColumn(label: Text(prayerLabel(context, prayer))),
                ],
                rows: <DataRow>[
                  for (final day in times)
                    DataRow(
                      color: day.date.year == today.year &&
                              day.date.month == today.month &&
                              day.date.day == today.day
                          ? WidgetStatePropertyAll<Color>(noor.gold.withValues(alpha: 0.14))
                          : null,
                      cells: <DataCell>[
                        DataCell(
                          Text(
                            '${day.date.day}',
                            style: const TextStyle(
                              fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                        for (final prayer in Prayer.values)
                          DataCell(
                            Text(
                              formatTableTime(day.timeOf(prayer)),
                              style: const TextStyle(
                                fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
                              ),
                            ),
                          ),
                      ],
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Opens the calculation, Adhan and location settings as a bottom sheet.
Future<void> showPrayerSettingsSheet(BuildContext context, WorshipController controller) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (sheetContext) => ChangeNotifierProvider<WorshipController>.value(
      value: controller,
      child: const _PrayerSettingsSheet(),
    ),
  );
}

class _PrayerSettingsSheet extends StatelessWidget {
  const _PrayerSettingsSheet();

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<WorshipController>();
    final theme = Theme.of(context);
    final settings = controller.settings;
    final statusMessage = locationStatusMessage(context, controller.lastLocationStatus);

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(24, 4, 24, 32 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(context.worship('worship.settings.title'), style: theme.textTheme.titleLarge),
          const SizedBox(height: 16),
          Text(context.worship('worship.settings.location'), style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          SoftCard(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Icon(Icons.place_outlined, size: 20, color: theme.colorScheme.onSurfaceVariant),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            controller.location?.label ?? context.worship('worship.hub.setLocation'),
                            style: theme.textTheme.titleSmall,
                          ),
                          if (controller.location != null)
                            Text(
                              controller.location!.coordinates,
                              style: theme.textTheme.bodySmall,
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    FilledButton.tonalIcon(
                      onPressed: controller.locating
                          ? null
                          : () => controller.locate(label: context.worship('worship.hub.myLocation')),
                      icon: const Icon(Icons.my_location_rounded, size: 18),
                      label: Text(context.worship('worship.settings.useLocation')),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => showManualLocationDialog(context, controller),
                      icon: const Icon(Icons.location_city_rounded, size: 18),
                      label: Text(context.worship('worship.settings.manualLocation')),
                    ),
                    if (controller.lastLocationStatus == LocationStatus.permanentlyDenied)
                      TextButton(
                        onPressed: controller.openLocationSettings,
                        child: Text(context.worship('worship.settings.openSettings')),
                      ),
                  ],
                ),
                if (statusMessage != null) ...<Widget>[
                  const SizedBox(height: 8),
                  Text(
                    statusMessage,
                    style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.error),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 20),
          Text(context.worship('worship.settings.method'), style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          DropdownButtonFormField<PrayerCalculationMethod>(
            initialValue: settings.method,
            isExpanded: true,
            decoration: const InputDecoration(prefixIcon: Icon(Icons.calculate_outlined)),
            items: <DropdownMenuItem<PrayerCalculationMethod>>[
              for (final method in PrayerCalculationMethod.values)
                DropdownMenuItem<PrayerCalculationMethod>(
                  value: method,
                  child: Text(method.label, overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: (method) {
              if (method != null) controller.setMethod(method);
            },
          ),
          const SizedBox(height: 16),
          Text(context.worship('worship.settings.madhab'), style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: <Widget>[
              for (final madhab in AsrMadhab.values)
                ChoiceChip(
                  label: Text(
                    context.worship(
                      madhab == AsrMadhab.hanafi
                          ? 'worship.settings.madhabHanafi'
                          : 'worship.settings.madhabShafi',
                    ),
                  ),
                  selected: settings.madhab == madhab,
                  onSelected: (_) => controller.setMadhab(madhab),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Text(context.worship('worship.settings.highLatitude'), style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          DropdownButtonFormField<HighLatitudeRule>(
            initialValue: settings.highLatitudeRule,
            isExpanded: true,
            decoration: const InputDecoration(prefixIcon: Icon(Icons.landscape_outlined)),
            items: <DropdownMenuItem<HighLatitudeRule>>[
              for (final rule in HighLatitudeRule.values)
                DropdownMenuItem<HighLatitudeRule>(
                  value: rule,
                  child: Text(
                    context.worship('worship.settings.highLatitude.${rule.name}'),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: (rule) {
              if (rule != null) controller.setHighLatitudeRule(rule);
            },
          ),
          const SizedBox(height: 20),
          Text(context.worship('worship.settings.adhan'), style: theme.textTheme.titleSmall),
          const SizedBox(height: 2),
          Text(context.worship('worship.settings.adhanBody'), style: theme.textTheme.bodySmall),
          const SizedBox(height: 4),
          for (final prayer in Prayer.values.where((prayer) => prayer.isPrayer))
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              secondary: Icon(prayerIcon(prayer), size: 20),
              title: Text(prayerLabel(context, prayer), style: theme.textTheme.titleSmall),
              value: settings.adhanFor(prayer),
              onChanged: (_) => controller.toggleAdhan(prayer),
            ),
        ],
      ),
    );
  }
}
