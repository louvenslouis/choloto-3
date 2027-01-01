import 'package:rxdart/rxdart.dart';

import '/backend/backend.dart';

Stream<List<BingoRecord>> _watch(Query query) =>
    query.snapshots().map((snapshot) => snapshot.docs
        .map((doc) => safeGet(() => BingoRecord.fromSnapshot(doc)))
        .whereType<BingoRecord>()
        .toList());

// Home keeps the latest publication for VIP and reactions even when it has
// expired or predates the expiration field. Stories can have custom lifetimes.
// Wait for both snapshots before deciding whether to open the initial dialog.
Stream<List<BingoRecord>> watchHomeBingos(
  DateTime now, {
  Stream<List<BingoRecord>> Function(Query) watch = _watch,
}) {
  final collection = BingoRecord.collection;
  return Rx.combineLatest2(
    watch(collection.orderBy('date', descending: true).limit(1)),
    watch(collection.where('expiration', isGreaterThanOrEqualTo: now)),
    (List<BingoRecord> latest, List<BingoRecord> stories) {
      final byId = {
        for (final row in [...stories, ...latest])
          if (row.hasDate()) row.reference.id: row,
      };
      // Restore the original date DESC, document ID DESC order locally.
      return byId.values.toList()
        ..sort((a, b) {
          final date = b.date!.compareTo(a.date!);
          return date != 0 ? date : b.reference.id.compareTo(a.reference.id);
        });
    },
  );
}
