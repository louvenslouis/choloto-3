import 'package:choloto/croix/croix_publication.dart';
import 'package:choloto/croix/croix_history_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/memory_firestore.dart';

void main() {
  test('only an active own profile, including a legacy one, opens history',
      () async {
    final now = DateTime.utc(2026, 11, 27);
    final active = Timestamp.fromDate(now.add(const Duration(days: 30)));
    final expired =
        Timestamp.fromDate(now.subtract(const Duration(seconds: 1)));
    String? access(Map<String, dynamic>? profile) {
      final member = croixHistoryMemberForProfile('vip', profile);
      return member != null && member.isActiveAt(now) ? member.uid : null;
    }

    for (final profile in [
      null,
      <String, dynamic>{},
      {'uid': 'vip', 'end_sub': expired},
      {'uid': 'other', 'end_sub': active},
    ]) {
      expect(access(profile), isNull);
    }
    for (final profile in [
      {'uid': 'vip', 'end_sub': active},
      {'end_sub': active},
    ]) {
      expect(access(profile), 'vip');
    }
  });

  test(
      'paired publications follow their Haiti day and keep their period across pages',
      () {
    final first = DateTime.utc(2026, 11, 27, 21);
    final second = DateTime.utc(2026, 11, 28, 1);
    final nextDay = DateTime.utc(2026, 11, 28, 14);
    final docs = [nextDay, second, first]
        .asMap()
        .entries
        .map((entry) => MemorySnapshot<Map<String, dynamic>>(
            '${entry.key}', {'date': Timestamp.fromDate(entry.value)}))
        .toList();
    final page = croixHistoryPage(docs, firstPage: true);
    expect(page.entries.map((entry) => entry.period),
        [CroixPeriod.evening, CroixPeriod.midday]);
    final continued =
        croixHistoryPage([docs.last], firstPage: false, newer: second);
    expect(continued.entries.single.period, CroixPeriod.midday);
    expect(croixDateInHaiti(second).day, 27);
    expect(croixPublicationPeriod(nextDay), CroixPeriod.midday);
    expect(croixPublicationPeriod(second), CroixPeriod.evening);
    expect(croixDateInHaiti(DateTime.utc(2026, 8, 4, 18)).hour, 14);
    expect(croixDateInHaiti(DateTime.utc(2026, 12, 4, 18)).hour, 13);
  });

  final date = Timestamp.fromDate(DateTime(2026, 11, 29));
  final docs = List.generate(16, (index) {
    return MemorySnapshot<Map<String, dynamic>>('cross-$index', {
      'date': date,
      'numeros': ['07', 8, null],
    });
  });

  test(
      'first page skips only the current publication and resumes at the lookahead',
      () {
    final first = croixHistoryPage(docs.take(14).toList(), firstPage: true);
    expect(first.entries.map((entry) => entry.id),
        docs.skip(1).take(12).map((doc) => doc.id));
    expect(first.cursor, same(docs[12]));
    expect(first.entries.first.date, date.toDate());
    expect(first.entries.first.numbers, ['07', '8', '']);

    final next = croixHistoryPage(docs.sublist(13), firstPage: false);
    expect(next.entries.map((entry) => entry.id),
        ['cross-13', 'cross-14', 'cross-15']);
    expect(next.cursor, isNull);
  });

  test('no previous publication or no further page', () {
    for (final count in [0, 1, 13]) {
      final page = croixHistoryPage(docs.take(count).toList(), firstPage: true);
      expect(page.entries, hasLength(count == 13 ? 12 : 0));
      expect(page.cursor, isNull);
    }
  });
}
