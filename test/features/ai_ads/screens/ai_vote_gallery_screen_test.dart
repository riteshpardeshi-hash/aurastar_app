import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aura_app/core/services/ai_votes_service.dart';
import 'package:aura_app/features/ai_ads/screens/ai_vote_gallery_screen.dart';

// The Most Liked vote (backend ADR 183). Names are made up.
class _Fake extends AiVotesService {
  _Fake() : super.forTesting();
  String? myVote;
  final sorts = <String>[];
  final calls = <String>[];
  bool open = true;

  @override
  Future<Gallery> gallery(String contestId, {String sort = 'votes'}) async {
    sorts.add(sort);
    final entries = [
      GalleryEntry(participationId: 'p1', creatorName: 'Riya Moves', votes: myVote == 'p1' ? 5 : 4),
      GalleryEntry(participationId: 'p2', creatorName: 'Kabir', votes: myVote == 'p2' ? 3 : 2),
      const GalleryEntry(participationId: 'p3', creatorName: 'Me Myself', votes: 1, isMine: true),
    ];
    return Gallery(
      title: 'Mango ad',
      entries: sort == 'newest' ? entries.reversed.toList() : entries,
      open: open,
      closed: !open,
      closesAt: DateTime.now().add(const Duration(hours: 30)),
      myVote: myVote,
      leadingId: open ? 'p1' : null,
      mostLikedId: open ? null : 'p1',
    );
  }

  @override
  Future<void> vote(String contestId, String participationId) async {
    calls.add('vote $participationId');
    myVote = participationId;
  }

  @override
  Future<void> unvote(String contestId) async {
    calls.add('unvote');
    myVote = null;
  }
}

void main() {
  late _Fake fake;
  setUp(() {
    fake = _Fake();
    AiVotesService.instance = fake;
  });

  Future<void> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 3000);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: AiVoteGalleryScreen(contestId: 'c1')));
    await tester.pumpAndSettle();
  }

  testWidgets('votes, moves the vote, takes it back, and never offers a vote on your own ad', (tester) async {
    await open(tester);
    expect(find.text('Leading 🔥'), findsOneWidget);
    expect(find.text('Your ad ✦'), findsOneWidget);
    expect(find.byKey(const Key('vote-button-p3')), findsNothing);

    await tester.tap(find.byKey(const Key('vote-button-p2')));
    await tester.pumpAndSettle();
    expect(find.text('Your vote 💜'), findsOneWidget);
    expect(find.text('3 votes'), findsOneWidget);

    await tester.tap(find.byKey(const Key('vote-button-p1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('vote-button-p1')));
    await tester.pumpAndSettle();
    expect(fake.calls, ['vote p2', 'vote p1', 'unvote']);
    expect(find.text('Your vote 💜'), findsNothing);
  });

  testWidgets('search by creator and sort combine, and an empty search is named', (tester) async {
    await open(tester);
    await tester.tap(find.byKey(const Key('vote-sort-newest')));
    await tester.pumpAndSettle();
    expect(fake.sorts.last, 'newest');
    await tester.enterText(find.byKey(const Key('vote-search')), 'riya');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('vote-entry-p1')), findsOneWidget);
    expect(find.byKey(const Key('vote-entry-p2')), findsNothing);
    await tester.enterText(find.byKey(const Key('vote-search')), 'nobody');
    await tester.pumpAndSettle();
    expect(find.text('No ads match "nobody".'), findsOneWidget);
  });

  testWidgets('after voting closes: Most Liked is crowned and there are no vote buttons', (tester) async {
    fake.open = false;
    await open(tester);
    expect(find.text('Most Liked 👑'), findsOneWidget);
    expect(find.textContaining('Voting is over'), findsOneWidget);
    expect(find.byKey(const Key('vote-button-p1')), findsNothing);
  });
}
