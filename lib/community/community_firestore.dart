part of 'community_story_service.dart';

String _hash(String value) => sha256.convert(utf8.encode(value)).toString();
String _digest(List<String> parts) => _hash(jsonEncode(parts));
typedef _Map = Map<String, dynamic>;
typedef _Actor = ({String key, String? secret});

class _CommunityDocument {
  _CommunityDocument(this.path, _Map? document, this.now)
      : version = document?['updateTime'] as String?,
        data = {
          for (final e in (document?['fields'] as Map? ?? {}).entries)
            e.key as String: (e.value as Map).values.single
        };
  final String path;
  final String? version;
  final _Map data;
  final DateTime Function() now;
  String get id => path.split('/').last;
  bool get exists => version != null;
  DateTime get created => DateTime.parse(data['createdAt'] as String);
  DateTime get expiry => created.add(const Duration(days: 1));
  bool get expired => !now().isBefore(expiry);
  bool visibleTo(String? uid) {
    if (!exists || data['removed'] == true || expired) return false;
    if (data['removed'] == false) return true;
    final until = data['suspendedUntil'];
    if (until is! String) return false;
    // Skip hidden content without looking up every author's private ban.
    // Firestore independently verifies ownership before serving the body.
    return !DateTime.parse(until).isAfter(now()) ||
        (uid != null && data['ownerTag'] == _hash('community-owner:$id:$uid'));
  }

  CommunityMedia? get media => switch (data['media']) {
        'image' => CommunityMedia.image,
        'voice' => CommunityMedia.voice,
        _ => null,
      };
  String get caption => media != null && data['text'] == data['mediaFallback']
      ? ''
      : data['text'] as String;
  CommunityComment get comment => CommunityComment(
      id: id,
      text: data['text'] as String,
      createdAt: created,
      publicUsername: PublicUsername.forUser(data['uid']));
}

/// Firestore's REST API returns readTime even for a missing document. Using
/// that timestamp keeps expiry independent of the phone clock, including for guests.
class _CommunityDb {
  _CommunityDb(this.client, this.endpoint, this.token, this.guest, this.cache);
  final _CommunityMediaCache cache;
  final http.Client client;
  final Uri endpoint;
  final String? token;
  final CommunityGuestIdentity guest;
  String get prefix =>
      endpoint.pathSegments.skipWhile((s) => s != 'projects').join('/');
  String root(String id) {
    if (!RegExp(r'^[a-f0-9]{64}$').hasMatch(id)) {
      throw const CommunityStoryException('invalid-argument');
    }
    return 'communityFeed/$id';
  }

  late final _Map claims = token == null
      ? {}
      : jsonDecode(utf8.decode(
          base64Url.decode(base64Url.normalize(token!.split('.')[1])))) as _Map;
  String? get uid => claims['sub'] as String?;
  bool get _isGuest =>
      uid == null || claims['firebase']?['sign_in_provider'] == 'anonymous';

  String member() {
    if (_isGuest) {
      throw const CommunityStoryException('unauthenticated');
    }
    return uid!;
  }

  static const _hiddenField = 'community_hidden_authors';
  static const _hiddenDates = 'community_hidden_at';
  static final _authorKey = RegExp(r'^[0-9a-f]{64}$');
  late final Future<String> reader = _reader();
  late final Future<Map<String, DateTime?>> _hidden =
      hiddenAuthorDates(withDates: false);

  Future<String> _reader() async => _isGuest
      ? _digest(['community-guest', await guest.key()])
      : _digest(['community-member', member()]);

  // One masked profile read per feed request, shared by every concurrent post
  // and by subsequent pages if a whole page is filtered out.
  Future<Map<String, DateTime?>> hiddenAuthorDates(
      {bool withDates = true}) async {
    if (_isGuest) return guest._hiddenAuthors(await reader);
    final profile = await read('user/${member()}', fields: [
      _hiddenField,
      if (withDates) _hiddenDates,
    ]);
    final stored = profile.data[_hiddenField];
    if (stored is! Map || stored['values'] is! List) return {};
    final dates = profile.data[_hiddenDates];
    DateTime? hiddenAt(String key) {
      if (dates is Map && dates['fields'] is Map) {
        final date = dates['fields']['h$key'];
        if (date case {'timestampValue': String time}) {
          return DateTime.tryParse(time);
        }
      }
      return null;
    }

    return {
      for (final value in stored['values'] as List)
        if (value case {'stringValue': String key}
            when _authorKey.hasMatch(key))
          key: hiddenAt(key),
    };
  }

  Future<void> restoreAuthors(Set<String> keys) async {
    if (_isGuest) return guest._updateHidden(await reader, restore: keys);
    if (!keys.every(_authorKey.hasMatch)) {
      throw const CommunityStoryException('invalid-argument');
    }
    // Delete only the selected timestamps and array entries. Keep choices
    // made on another device after this sheet was opened.
    await commit([
      {
        ...patch('user/${member()}', {}),
        'updateMask': {
          'fieldPaths': [for (final key in keys) '$_hiddenDates.h$key'],
        },
        'updateTransforms': [
          {
            'fieldPath': _hiddenField,
            'removeAllFromArray': {
              'values': [
                for (final key in keys) {'stringValue': key}
              ],
            },
          },
        ],
      }
    ]);
  }

  Future<void> hideAuthor(String key) async {
    if (_isGuest) return guest._updateHidden(await reader, hide: key);
    if (!_authorKey.hasMatch(key)) {
      throw const CommunityStoryException('invalid-argument');
    }
    // Merge concurrent choices without ever creating a partial login profile.
    try {
      await commit([
        {
          ...patch('user/${member()}', {}),
          'updateTransforms': [
            {
              'fieldPath': _hiddenField,
              'appendMissingElements': {
                'values': [
                  {'stringValue': key}
                ]
              },
            },
            {
              'fieldPath': '$_hiddenDates.h$key',
              'setToServerValue': 'REQUEST_TIME'
            },
          ],
        }
      ]);
    } on CommunityStoryException catch (error) {
      // A missing profile is not a removed story.
      if (error.code != 'not-found') rethrow;
      throw const CommunityStoryException('failed-precondition');
    }
  }

  Future<String> writer() async {
    final id = member();
    final ban = await read('communityBans/$id');
    final until = ban.data['until'];
    if (until is String && DateTime.parse(until).isAfter(ban.now())) {
      throw CommunityStoryException('permission-denied',
          suspendedUntil: DateTime.parse(until),
          automaticSuspension: ban.data['appliedBy'] == 'automatic');
    }
    return id;
  }

  Future<_Actor> actor(String id, String kind) async {
    if (uid != null) return (key: 'm${_hash('$id:$uid')}', secret: null);
    final secret = _digest([await guest.key(), id, kind]);
    return (key: 'g${_hash(secret)}', secret: secret);
  }

  List<_Map> proof(String path, _Actor actor) => [
        if (actor.secret != null)
          write('$path/proofs/${actor.key}', {'secret': actor.secret},
              times: const ['at'])
      ];

  Future<dynamic> _request(String rpc, _Map body) async {
    try {
      final uri = endpoint.replace(path: '${endpoint.path}$rpc');
      final response = await client
          .post(uri,
              headers: {
                'Content-Type': 'application/json',
                if (token != null) 'Authorization': 'Bearer $token',
              },
              body: jsonEncode(body))
          .timeout(const Duration(seconds: 25));
      final result = jsonDecode(utf8.decode(response.bodyBytes));
      if (response.statusCode != 200) {
        final error = result is Map ? result['error'] : null;
        final status = error is Map ? error['status'] : null;
        throw CommunityStoryException(status is String
            ? status.toLowerCase().replaceAll('_', '-')
            : 'unavailable');
      }
      return result;
    } on TimeoutException {
      throw const CommunityStoryException('unavailable');
    } on http.ClientException {
      throw const CommunityStoryException('unavailable');
    } on FormatException {
      throw const CommunityStoryException('unavailable');
    }
  }

  DateTime Function() _clock(String time, Stopwatch travel) {
    final base = DateTime.parse(time).add(travel.elapsed);
    cache.startCleanup(base);
    final received = DateTime.now().toUtc();
    final elapsed = Stopwatch()..start();
    return () {
      final wall = DateTime.now().toUtc().difference(received);
      return base.add(wall > elapsed.elapsed ? wall : elapsed.elapsed);
    };
  }

  Future<_CommunityDocument> read(String path, {List<String>? fields}) async {
    final timer = Stopwatch()..start();
    final result = await _request(':batchGet', {
      'documents': ['$prefix/$path'],
      if (fields != null) 'mask': {'fieldPaths': fields},
    }) as List;
    final row = result.single;
    return _CommunityDocument(
        path, row['found'] as _Map?, _clock(row['readTime'], timer));
  }

  _Map _fields(_Map fields) => fields.map((k, v) =>
      MapEntry(k, v is bool ? {'booleanValue': v} : {'stringValue': v}));
  _Map write(String path, _Map values,
          {bool create = false, List<String> times = const []}) =>
      {
        'update': {'name': '$prefix/$path', 'fields': _fields(values)},
        if (create) 'currentDocument': {'exists': false},
        if (times.isNotEmpty)
          'updateTransforms': [
            for (final time in times)
              {'fieldPath': time, 'setToServerValue': 'REQUEST_TIME'}
          ]
      };
  _Map patch(String path, _Map values, {String? version}) => {
        ...write(path, values),
        'updateMask': {'fieldPaths': values.keys.toList()},
        'currentDocument':
            version == null ? {'exists': true} : {'updateTime': version}
      };
  _Map delete(String path) => {'delete': '$prefix/$path'};
  Future<void> commit(List<_Map> writes) async {
    await _request(':commit', {'writes': writes});
  }

  Future<({List<_CommunityDocument> docs, String? cursor})> page(
      String path, String? cursor,
      {int pageSize = 30}) async {
    final segments = path.split('/');
    final parent = segments.take(segments.length - 1).join('/');
    final timer = Stopwatch()..start();
    final result =
        await _request('${parent.isEmpty ? '' : '/$parent'}:runQuery', {
      'structuredQuery': {
        'from': [
          {'collectionId': segments.last}
        ],
        'orderBy': [
          for (final key in ['createdAt', '__name__'])
            {
              'field': {'fieldPath': key},
              'direction': 'DESCENDING'
            }
        ],
        if (cursor != null)
          'startAt': {
            'before': false,
            'values': [
              {'timestampValue': cursor.split('|').first},
              {'referenceValue': '$prefix/$path/${cursor.split('|').last}'}
            ]
          },
        'limit': pageSize + 1
      }
    }) as List;
    if (result.isNotEmpty &&
        result.first['document'] == null &&
        result.first['readTime'] is String) {
      cache.startCleanup(DateTime.parse(result.first['readTime']));
    }
    final docs = <_CommunityDocument>[
      for (final row in result)
        if (row['document'] != null)
          _CommunityDocument(
              (row['document']['name'] as String).substring(prefix.length + 1),
              row['document'],
              _clock(row['readTime'], timer))
    ];
    final items = docs.take(pageSize).toList();
    // Stories are newest first. If the extra row has already expired at
    // Firestore read time, every later page is also past its 24-hour window.
    final hasNext = docs.length > pageSize &&
        (path != 'communityFeed' || !docs.last.expired);
    return (
      docs: items,
      cursor:
          hasNext ? '${items.last.data['createdAt']}|${items.last.id}' : null
    );
  }

  Future<int> count(String path, String collection,
      {required String field, required _Map value, String op = 'EQUAL'}) async {
    final result = await _request('/$path:runAggregationQuery', {
      'structuredAggregationQuery': {
        'structuredQuery': {
          'from': [
            {'collectionId': collection}
          ],
          'where': {
            'fieldFilter': {
              'field': {'fieldPath': field},
              'op': op,
              'value': value
            }
          }
        },
        'aggregations': [
          {'alias': 'total', 'count': {}}
        ]
      }
    }) as List;
    return int.parse(result.first['result']['aggregateFields']['total']
            ['integerValue']
        .toString());
  }

  // A replay can come from a page opened before a removal or suspension.
  // Check only the two immutable fields. As with the media GET, only the
  // author uses credentials. Firestore's active() rule checks the parent.
  Future<void> checkMedia(CommunityPost post) async {
    final db =
        post.isMine ? this : _CommunityDb(client, endpoint, null, guest, cache);
    final path = root(post.id);
    final body = await db.read('$path/body/post', fields: ['mediaId', 'media']);
    if (!body.exists ||
        body.media != post.media ||
        body.data['mediaId'] != post._mediaRef!.id ||
        !body.now().isBefore(post.expiresAt)) {
      throw const CommunityStoryException('not-found');
    }
  }

  Future<CommunityPost?> loadPost(_CommunityDocument doc,
      {bool filterHidden = true}) async {
    if (!doc.visibleTo(uid)) {
      if (!doc.exists || doc.data['removed'] == true || doc.expired) {
        cache.forget(doc.id);
      }
      return null;
    }
    final path = doc.path;
    try {
      // Discard unavailable stories and hidden authors before asking for
      // the reader's reaction and both totals. The profile is shared per page.
      final checkedAt = doc.now();
      final content = await Future.wait<Object>([
        read('$path/body/post'),
        if (filterHidden) _hidden,
      ]);
      final body = content.first as _CommunityDocument;
      if (!body.exists || doc.expired) {
        cache.forget(doc.id);
        return null;
      }
      final authorUid = body.data['uid'];
      final isMine = uid != null && authorUid == uid;
      ({String reader, String key})? author;
      if (!isMine && authorUid is String && authorUid.isNotEmpty) {
        final scope = await reader;
        final key = _digest(['community-author', scope, authorUid]);
        if (filterHidden) {
          if ((await _hidden).containsKey(key)) {
            cache.hiddenAuthors.add(key);
            return null;
          }
          // A restoration on another device is reflected by this feed read.
          cache.hiddenAuthors.remove(key);
        }
        author = (reader: scope, key: key);
      }
      final voter = await actor(doc.id, 'likes');
      final values = await Future.wait<Object>([
        read('$path/likes/${voter.key}'),
        count(path, 'likes', field: 'liked', value: {'booleanValue': true}),
        count(path, 'comments',
            field: 'createdAt',
            value: {'timestampValue': '1970-01-01T00:00:00Z'},
            op: 'GREATER_THAN'),
      ]);
      if (doc.expired) return null;
      final mediaId = body.data['mediaId'];
      return CommunityPost(
          id: doc.id,
          text: body.caption,
          media: body.media,
          mediaRef:
              body.media != null && mediaId is String && mediaId.isNotEmpty
                  ? (reader: await reader, id: mediaId, checkedAt: checkedAt)
                  : null,
          durationMs: int.tryParse(body.data['durationMs']?.toString() ?? ''),
          createdAt: doc.created,
          expiresAt: doc.expiry,
          likeCount: values[1] as int,
          commentCount: values[2] as int,
          liked: (values[0] as _CommunityDocument).data['liked'] == true,
          isMine: isMine,
          publicUsername: PublicUsername.forUser(authorUid),
          author: author,
          now: doc.now);
    } on CommunityStoryException catch (error) {
      // A concurrent removal or expiry can fall between the index and content reads.
      if (error.code == 'permission-denied' &&
          !(await read(path)).visibleTo(uid)) {
        return null;
      }
      rethrow;
    }
  }

  Future<CommunityPost> requirePost(String path) async =>
      (await loadPost(await read(path), filterHidden: false)) ??
      (throw const CommunityStoryException('not-found'));
}
