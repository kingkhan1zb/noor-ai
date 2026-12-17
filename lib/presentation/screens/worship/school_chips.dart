import 'package:flutter/material.dart';

import '../../../core/l10n/phase3_strings.dart';
import '../../../core/prayer/prayer_school.dart';

/// The school-of-fiqh choice shared by Settings and the Wudu/Namaz guide.
class SchoolChips extends StatelessWidget {
  const SchoolChips({super.key, required this.value, required this.onChanged});

  final PrayerSchool value;
  final ValueChanged<PrayerSchool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: <Widget>[
        for (final school in PrayerSchool.values)
          ChoiceChip(
            label: Text(context.p3(school.labelKey)),
            selected: value == school,
            onSelected: (_) => onChanged(school),
          ),
      ],
    );
  }
}
