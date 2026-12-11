import 'package:flutter_test/flutter_test.dart';

import 'package:aura_app/core/services/ai_ads_service.dart';
import 'package:aura_app/features/arcade/widgets/game_card.dart';
import 'package:aura_app/features/explore/brand_page_lists.dart';

void main() {
  test('challenges: search any word order, every sort, stable ties', () {
    final all = [
      {'title': 'Crunch Dance Off', 'createdAt': '2026-12-10', 'submissionsCount': 4, 'endDate': null},
      {'title': 'Sing the Jingle', 'createdAt': '2026-12-08', 'submissionsCount': 9, 'endDate': '2026-12-12'},
      {'title': 'Act It Out', 'createdAt': '2026-12-09', 'submissionsCount': 4, 'endDate': '2026-12-11'},
    ];
    List<String> t(String q, String s) => [for (final c in brandChallenges(all, q, s)) '${c['title']}'];
    expect(t('', 'newest'), ['Crunch Dance Off', 'Act It Out', 'Sing the Jingle']);
    expect(t('', 'oldest'), ['Sing the Jingle', 'Act It Out', 'Crunch Dance Off']);
    expect(t('', 'popular'), ['Sing the Jingle', 'Crunch Dance Off', 'Act It Out']);
    expect(t('', 'ending'), ['Act It Out', 'Sing the Jingle', 'Crunch Dance Off']);
    expect(t('', 'az'), ['Act It Out', 'Crunch Dance Off', 'Sing the Jingle']);
    expect(t('', 'za'), ['Sing the Jingle', 'Crunch Dance Off', 'Act It Out']);
    expect(t('OFF dance', 'newest'), ['Crunch Dance Off']);
    expect(t('chess', 'newest'), isEmpty);
  });

  test('AI contests: ending soon by default, no deadline last', () {
    AiCampaignSummary c(String id, String title, String? deadline, String? liveAt) =>
        AiCampaignSummary.fromJson({'_id': id, 'title': title, 'deadline': deadline, 'liveAt': liveAt});
    final all = [c('1', 'Snack Dragon', null, '2026-12-01'), c('2', 'Chips in Space', '2026-12-20', '2026-12-05')];
    expect([for (final x in brandAiContests(all, '', 'ending')) x.id], ['2', '1']);
    expect([for (final x in brandAiContests(all, '', 'newest')) x.id], ['2', '1']);
    expect([for (final x in brandAiContests(all, '', 'az')) x.id], ['2', '1']);
    expect([for (final x in brandAiContests(all, 'dragon', 'za')) x.id], ['1']);
  });

  test('games: arcade order by default, my best, names, and category search', () {
    GameCardData g(String id) => kArcadeGames.firstWhere((x) => x.id == id);
    final all = <BrandGame>[
      (game: g('weme-flavour-catch'), bestScore: 40),
      (game: g('weme-pass-the-packet'), bestScore: 90),
      (game: g('weme-half-half'), bestScore: 40),
    ];
    List<String> ids(String q, String s) => [for (final x in brandGames(all, q, s)) x.game.id];
    expect(ids('', 'arcade'), ['weme-flavour-catch', 'weme-pass-the-packet', 'weme-half-half']);
    expect(ids('', 'best'), ['weme-pass-the-packet', 'weme-flavour-catch', 'weme-half-half']);
    expect(ids('', 'za'), ['weme-pass-the-packet', 'weme-half-half', 'weme-flavour-catch']);
    expect(ids('weme packet', 'az'), ['weme-pass-the-packet']);
  });
}
