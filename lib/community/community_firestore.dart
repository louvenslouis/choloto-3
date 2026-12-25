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
  bool get active => exists && data['removed'] == false && !expired;
  CommunityMedia? get media => switch (data['media']) {
        'image' => CommunityMedia.image,
        'voice' => CommunityMedia.voice,
        _ => null,
      };
  String get caption => media != null && data['text'] == data['mediaFallback']
      ? ''
      : data['text'] as String;
  CommunityComment get comment => CommunityComment(
      id: id, text: data['text'] as String, createdAt: created);
}

/// Firestore's REST API returns readTime even for a missing document. Using
/// that timestamp keeps expiry independent of the phone clock, including for guests.
class _CommunityDb {
  _CommunityDb(this.client, this.endpoint, this.token, this.guest);
  final http.Client client;
  final Uri endpoint;
  final String? token;
  final CommunityGuestIdentity guest;
  static const pageSize = 30;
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
  String member() {
    if (uid == null || claims['firebase']?['sign_in_provider'] == 'anonymous') {
      throw const CommunityStoryException('unauthenticated');
    }
    return uid!;
  }

  Future<String> writer() async {
    final id = member();
    final ban = await read('communityBans/$id');
    final until = ban.data['until'];
    if (until is String && DateTime.parse(until).isAfter(ban.now())) {
      throw CommunityStoryException('permission-denied',
          suspendedUntil: DateTime.parse(until));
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
              time: 'at')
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
    final received = DateTime.now().toUtc();
    final elapsed = Stopwatch()..start();
    return () {
      final wall = DateTime.now().toUtc().difference(received);
      return base.add(wall > elapsed.elapsed ? wall : elapsed.elapsed);
    };
  }

  Future<_CommunityDocument> read(String path) async {
    final timer = Stopwatch()..start();
    final result = await _request(':batchGet', {
      'documents': ['$prefix/$path']
    }) as List;
    final row = result.single;
    return _CommunityDocument(
        path, row['found'] as _Map?, _clock(row['readTime'], timer));
  }

  _Map _fields(_Map fields) => fields.map((k, v) =>
      MapEntry(k, v is bool ? {'booleanValue': v} : {'stringValue': v}));
  _Map write(String path, _Map values, {bool create = false, String? time}) => {
        'update': {'name': '$prefix/$path', 'fields': _fields(values)},
        if (create) 'currentDocument': {'exists': false},
        if (time != null)
          'updateTransforms': [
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
      String path, String? cursor) async {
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
    final docs = <_CommunityDocument>[
      for (final row in result)
        if (row['document'] != null)
          _CommunityDocument(
              (row['document']['name'] as String).substring(prefix.length + 1),
              row['document'],
              _clock(row['readTime'], timer))
    ];
    final items = docs.take(pageSize).toList();
    return (
      docs: items,
      cursor: docs.length > pageSize
          ? '${items.last.data['createdAt']}|${items.last.id}'
          : null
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

  Future<CommunityPost?> loadPost(_CommunityDocument doc) async {
    if (!doc.active) return null;
    final path = doc.path;
    final key = await actor(doc.id, 'likes');
    try {
      final values = await Future.wait<Object>([
        read('$path/body/post'),
        read('$path/likes/${key.key}'),
        count(path, 'likes', field: 'liked', value: {'booleanValue': true}),
        count(path, 'comments',
            field: 'createdAt',
            value: {'timestampValue': '1970-01-01T00:00:00Z'},
            op: 'GREATER_THAN'),
      ]);
      final body = values[0] as _CommunityDocument;
      if (!body.exists || doc.expired) return null;
      return CommunityPost(
          id: doc.id,
          text: body.caption,
          media: body.media,
          durationMs: int.tryParse(body.data['durationMs']?.toString() ?? ''),
          createdAt: doc.created,
          expiresAt: doc.expiry,
          likeCount: values[2] as int,
          commentCount: values[3] as int,
          liked: (values[1] as _CommunityDocument).data['liked'] == true,
          isMine: uid != null && body.data['uid'] == uid,
          now: doc.now);
    } on CommunityStoryException catch (error) {
      // A concurrent removal or expiry can fall between the index and content reads.
      if (error.code == 'permission-denied' && !(await read(path)).active) {
        return null;
      }
      rethrow;
    }
  }

  Future<CommunityPost> requirePost(String path) async =>
      (await loadPost(await read(path))) ??
      (throw const CommunityStoryException('not-found'));
}
