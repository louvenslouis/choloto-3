import 'dart:async';

import 'package:choloto/community/community_visibility.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

void main() {
  test('only an absent setting defaults to the original visible feed', () {
    expect(communityVisibilityOf(null), CommunityVisibility.enabled);
    expect(
        communityVisibilityOf({'enabled': true}), CommunityVisibility.enabled);
    expect(communityVisibilityOf({'enabled': false}),
        CommunityVisibility.disabled);
    expect(communityVisibilityOf({'enabled': 'true'}),
        CommunityVisibility.disabled);
    expect(communityVisibilityOf({}), CommunityVisibility.disabled);
  });

  for (final initiallyEnabled in [false, true]) {
    testWidgets(
        'shared link waits for the switch and closes on OFF ($initiallyEnabled)',
        (tester) async {
      final states = StreamController<CommunityVisibility>();
      addTearDown(states.close);
      var loads = 0;
      var closed = 0;
      await tester.pumpWidget(StreamProvider<CommunityVisibility>(
        create: (_) => states.stream,
        initialData: CommunityVisibility.pending,
        child: MaterialApp(
          home: CommunityVisibilityGate(
            onDisabled: () => closed++,
            child: Builder(builder: (_) {
              loads++;
              return const Text('Reader');
            }),
          ),
        ),
      ));
      expect(loads, 0);
      expect(closed, 0);
      if (initiallyEnabled) {
        states.add(CommunityVisibility.enabled);
        await tester.pumpAndSettle();
        expect(find.text('Reader'), findsOneWidget);
      }
      states.add(CommunityVisibility.disabled);
      await tester.pumpAndSettle();
      expect(find.text('Reader'), findsNothing);
      expect(closed, 1);
      if (!initiallyEnabled) expect(loads, 0);
    });
  }
}
