import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:rxdart/rxdart.dart';

import 'croix_publication.dart';

typedef CroixHistoryEntry = ({
  String id,
  DateTime date,
  CroixPeriod period,
  List<String> numbers
});
typedef CroixHistoryCursor = DocumentSnapshot<Map<String, dynamic>>;
typedef CroixHistoryPage = ({
  List<CroixHistoryEntry> entries,
  CroixHistoryCursor? cursor,
});

/// Invalidate the open archive on sign-out, account change or expiry, even
/// when no new publication or profile update arrives.
Stream<String?> watchCroixHistoryMember() =>
    FirebaseAuth.instance.userChanges().switchMap((user) {
      if (user == null || user.isAnonymous) return Stream<String?>.value(null);
      return FirebaseFirestore.instance
          .doc('user/${user.uid}')
          .snapshots(includeMetadataChanges: true)
          .switchMap((profile) {
        if (profile.metadata.isFromCache || profile.metadata.hasPendingWrites) {
          return Stream<String?>.error(StateError('Unconfirmed membership'));
        }
        return croixHistoryMemberForProfile(user.uid, profile.data());
      }).startWith(null);
    });

Stream<String?> croixHistoryMemberForProfile(
    String uid, Map<String, dynamic>? profile) {
  final expiry = profile?['end_sub'];
  if (expiry is! Timestamp ||
      (profile!.containsKey('uid') && profile['uid'] != uid)) {
    return Stream<String?>.value(null);
  }
  return _untilExpiry(uid, expiry.toDate());
}

// Browsers cap a single timer at roughly 24 days. Recheck long memberships
// before that limit, and near expiry use the exact remaining duration.
Stream<String?> _untilExpiry(String uid, DateTime end) {
  final remaining = end.difference(DateTime.now());
  if (remaining <= Duration.zero) return Stream<String?>.value(null);
  const day = Duration(days: 1);
  if (remaining <= day) {
    return TimerStream<String?>(null, remaining).startWith(uid);
  }
  return TimerStream(0, day)
      .switchMap((_) => _untilExpiry(uid, end))
      .startWith(uid);
}

class CroixHistoryAccessDenied implements Exception {
  const CroixHistoryAccessDenied();
}

Future<CroixHistoryPage> loadCroixHistory(
    String uid, CroixHistoryCursor? cursor,
    {String? sharedId}) async {
  final user = FirebaseAuth.instance.currentUser;
  if (user == null || user.isAnonymous || user.uid != uid) {
    throw const CroixHistoryAccessDenied();
  }

  var query = FirebaseFirestore.instance
      .collection('croix')
      .where('date',
          isGreaterThanOrEqualTo: Timestamp(-62135596800, 0),
          isLessThanOrEqualTo: Timestamp(253402300799, 999999999))
      .orderBy('date', descending: true);
  if (sharedId != null) {
    final target = await FirebaseFirestore.instance
        .collection('croix')
        .doc(sharedId)
        .get();
    if (!target.exists || target.data()?['date'] is! Timestamp) {
      return (entries: <CroixHistoryEntry>[], cursor: null);
    }
    final older = await query.startAfterDocument(target).limit(1).get();
    final page = croixHistoryPage([target, ...older.docs], firstPage: false);
    return (entries: [page.entries.first], cursor: null);
  }
  if (cursor != null) query = query.startAfterDocument(cursor);

  // The public page already shows the latest cross. Fetch one extra record
  // for that first page and one lookahead to decide whether to show more.
  final firstPage = cursor == null;
  final snapshot = await query.limit(_pageSize + (firstPage ? 2 : 1)).get();
  return croixHistoryPage(snapshot.docs,
      firstPage: firstPage,
      newer: (cursor?.data()?['date'] as Timestamp?)?.toDate());
}

const _pageSize = 12;

CroixHistoryPage croixHistoryPage(List<CroixHistoryCursor> documents,
    {required bool firstPage, DateTime? newer}) {
  final start = firstPage ? 1 : 0;
  DateTime dateAt(int i) =>
      (documents[i].data()!['date'] as Timestamp).toDate();
  final entries = <CroixHistoryEntry>[];
  for (var i = start; i < documents.length && entries.length < _pageSize; i++) {
    final date = dateAt(i);
    entries.add((
      id: documents[i].id,
      date: date,
      period: croixPublicationPeriod(date,
          newer: i > 0 ? dateAt(i - 1) : newer,
          older: i + 1 < documents.length ? dateAt(i + 1) : null),
      numbers: _numbers(documents[i].data()!['numeros']),
    ));
  }
  return (
    entries: entries,
    cursor: documents.length > start + _pageSize
        ? documents[start + _pageSize - 1]
        : null,
  );
}

List<String> _numbers(dynamic raw) => raw is List
    ? raw.take(9).map((number) => number?.toString() ?? '').toList()
    : const [];
