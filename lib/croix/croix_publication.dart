import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '/backend/schema/croix_record.dart';

enum CroixPeriod {
  midday('home_draw_midday'),
  evening('home_draw_evening');

  const CroixPeriod(this.labelKey);
  final String labelKey;
}

final _haiti = (() {
  tzdata.initializeTimeZones();
  return tz.getLocation('America/Port-au-Prince');
})();

DateTime croixDateInHaiti(DateTime instant) =>
    tz.TZDateTime.from(instant, _haiti);

CroixPeriod croixPublicationPeriod(DateTime date,
    {DateTime? older, DateTime? newer}) {
  final local = croixDateInHaiti(date);
  bool sameDay(DateTime? other) {
    if (other == null) return false;
    final neighbor = croixDateInHaiti(other);
    return local.year == neighbor.year &&
        local.month == neighbor.month &&
        local.day == neighbor.day;
  }

  if (sameDay(older)) return CroixPeriod.evening;
  if (sameDay(newer)) return CroixPeriod.midday;
  // Legacy publications have no period field. A lone late publication can
  // still be the evening edition when the midday edition was skipped.
  return local.hour >= 15 ? CroixPeriod.evening : CroixPeriod.midday;
}

Stream<List<CroixRecord>> watchLatestCroix() => CroixRecord.collection
    .orderBy('date', descending: true)
    .limit(2)
    .snapshots()
    .map((snapshot) => snapshot.docs.map(CroixRecord.fromSnapshot).toList());

CroixPeriod? latestCroixPeriod(List<CroixRecord> records) {
  final date = records.firstOrNull?.date;
  return date == null
      ? null
      : croixPublicationPeriod(date,
          older: records.length > 1 ? records[1].date : null);
}
