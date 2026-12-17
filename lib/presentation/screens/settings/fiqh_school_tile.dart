import 'package:flutter/material.dart';

import '../../../core/l10n/phase3_strings.dart';
import '../../../core/prayer/prayer_school.dart';
import '../worship/school_chips.dart';
import '../../widgets/noor_ornaments.dart';

/// Settings card for the school of fiqh used by the Wudu and Namaz guide.
///
/// The choice is stored locally (`noor_fiqh_school`); it never touches the
/// synced study settings or any existing data format.
class FiqhSchoolTile extends StatefulWidget {
  const FiqhSchoolTile({super.key});

  @override
  State<FiqhSchoolTile> createState() => _FiqhSchoolTileState();
}

class _FiqhSchoolTileState extends State<FiqhSchoolTile> {
  PrayerSchool _school = PrayerSchool.other;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final school = await loadPrayerSchool();
    if (!mounted) return;
    setState(() => _school = school);
  }

  Future<void> _set(PrayerSchool school) async {
    setState(() => _school = school);
    await savePrayerSchool(school);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(context.p3('settings.school'), style: theme.textTheme.titleSmall),
          const SizedBox(height: 4),
          Text(context.p3('settings.schoolBody'), style: theme.textTheme.bodySmall),
          const SizedBox(height: 10),
          SchoolChips(value: _school, onChanged: _set),
        ],
      ),
    );
  }
}
