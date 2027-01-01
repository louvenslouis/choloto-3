// Firestore doubles for the public query without a connection or user session.
// ignore_for_file: subtype_of_sealed_class

import 'package:choloto/autres/bingo/bingo/bingo_comment_service.dart';
import 'package:choloto/community/community_story_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/memory_firestore.dart';

typedef _Data = Map<String, dynamic>;

class _Comment extends MemorySnapshot<_Data>
    implements QueryDocumentSnapshot<_Data> {
  _Comment(super.id, _Data super.value);

  @override
  _Data data() => value!;
}

class _Snapshot extends Fake implements QuerySnapshot<_Data> {
  _Snapshot(this.docs);
  @override
  final List<_Comment> docs;
}

class _Count extends Fake implements AggregateQuerySnapshot {
  _Count(this.count);
  @override
  final int count;
}

class _CountQuery extends Fake implements AggregateQuery {
  _CountQuery(this.comments);
  final _Comments comments;
  @override
  Future<AggregateQuerySnapshot> get(
      {AggregateSource source = AggregateSource.server}) async {
    comments.operations.add('count');
    if (comments.failCount) throw StateError('offline');
    return _Count(comments.docs.length);
  }
}

class _Comments extends MemoryCollection {
  _Comments(this.docs, this.failCount) : super('bingo/public/comments');
  final List<_Comment> docs;
  final operations = <String>[];
  final bool failCount;
  @override
  AggregateQuery count() => _CountQuery(this);

  @override
  Query<_Data> orderBy(Object field, {bool descending = false}) {
    operations.add('orderBy($field, $descending)');
    return this;
  }

  @override
  Query<_Data> limit(int limit) {
    operations.add('limit($limit)');
    return this;
  }

  @override
  Future<QuerySnapshot<_Data>> get([GetOptions? options]) async {
    operations.add('get');
    return _Snapshot(docs);
  }
}

class _Bingo extends MemoryReference {
  _Bingo(List<_Comment> docs, {bool failCount = false})
      : comments = _Comments(docs, failCount),
        super('bingo/public');
  final _Comments comments;

  @override
  CollectionReference<_Data> collection(String name) {
    expect(name, 'comments');
    return comments;
  }
}

void main() {
  test('an empty Bingo story skips further queries only after a confirmed zero',
      () async {
    final bingo = _Bingo([]);
    final empty = await loadBingoStoryComments(bingo);
    expect(empty.count, 0);
    expect(empty.previews, isEmpty);
    expect(empty.statusLoaded, isTrue);
    expect(bingo.comments.operations, ['count']);

    bingo.comments.docs.add(_Comment('legacy', {'text': 'Bravo !'}));
    final populated = await loadBingoStoryComments(bingo);
    expect(populated.count, 1);
    expect(populated.previews!.single.text, 'Bravo !');
    final offline = await loadBingoStoryComments(
        _Bingo(bingo.comments.docs, failCount: true));
    expect(offline.count, isNull);
    expect(offline.previews!.single.id, 'legacy');
  });

  test('only a permission denial checks for a Bingo writing suspension',
      () async {
    var checks = 0;
    final suspension = CommunityStoryException('permission-denied',
        suspendedUntil: DateTime(2027, 1, 2), automaticSuspension: true);
    Future<void> check() async {
      checks++;
      throw suspension;
    }

    final denied =
        FirebaseException(plugin: 'cloud_firestore', code: 'permission-denied');
    for (final error in [
      StateError('offline'),
      FirebaseException(plugin: 'cloud_firestore', code: 'unavailable'),
    ]) {
      expect(
          await bingoCommentSuspensionForError(error,
              checkWritingAccess: check),
          isNull);
    }
    expect(checks, 0);
    expect(
        await bingoCommentSuspensionForError(denied, checkWritingAccess: check),
        same(suspension));
    expect(checks, 1);
    expect(
        await bingoCommentSuspensionForError(denied,
            checkWritingAccess: () async {}),
        isNull);
    expect(
        await bingoCommentSuspensionForError(denied,
            checkWritingAccess: () async =>
                throw const CommunityStoryException('unavailable')),
        isNull);
  });

  test('story keeps all three public comments in a single ordered read',
      () async {
    final bingo = _Bingo([
      _Comment('comment_a', {'user': 'other', 'text': '  Bravo !  '}),
      _Comment('comment_b', {'user': 'other', 'text': 'Merci !'}),
      _Comment('legacy', {'user': 'legacy', 'text': 'Bingo !'}),
    ]);

    final previews = await loadBingoCommentPreviews(bingoReference: bingo);
    expect(previews.map((c) => c.id), ['comment_a', 'comment_b', 'legacy']);
    expect(previews.map((c) => c.text), ['Bravo !', 'Merci !', 'Bingo !']);
    expect(bingo.comments.operations,
        ['orderBy(updatedAt, true)', 'limit(3)', 'get']);
  });

  test('skips invalid text without losing a valid older comment', () async {
    final bingo = _Bingo([
      _Comment('blank', {'text': '   '}),
      _Comment('invalid', {'text': 42}),
      _Comment('older', {'text': 'Bravo !'}),
    ]);

    final previews = await loadBingoCommentPreviews(bingoReference: bingo);
    expect(previews.single.id, 'older');
    expect((await loadBingoCommentPreview(bingoReference: bingo))?.id, 'older');
  });

  test('missing reference and empty publication have no previews', () async {
    expect(await loadBingoCommentPreviews(bingoReference: null), isEmpty);
    expect(await loadBingoCommentPreviews(bingoReference: _Bingo([])), isEmpty);
  });
}
