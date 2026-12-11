import '../../core/services/ai_ads_service.dart';
import '../arcade/widgets/game_card.dart';

/// The three tabs of a brand's page (ADR 046): its challenges, its AI contests and its arcade
/// games.
enum BrandTab { challenges, ai, games }

/// One sort option of a tab: its label and its key (for tests).
class BrandSort {
  final String key;
  final String label;
  const BrandSort(this.key, this.label);
}

/// The sort options each tab offers, the first one being the default.
const brandSorts = <BrandTab, List<BrandSort>>{
  BrandTab.challenges: [
    BrandSort('newest', 'Newest'),
    BrandSort('oldest', 'Oldest'),
    BrandSort('popular', 'Most played'),
    BrandSort('ending', 'Ending soon'),
    BrandSort('az', 'Name A–Z'),
    BrandSort('za', 'Name Z–A'),
  ],
  BrandTab.ai: [
    BrandSort('ending', 'Ending soon'),
    BrandSort('newest', 'Newest'),
    BrandSort('az', 'Name A–Z'),
    BrandSort('za', 'Name Z–A'),
  ],
  BrandTab.games: [
    BrandSort('arcade', 'Arcade order'),
    BrandSort('best', 'Your best'),
    BrandSort('az', 'Name A–Z'),
    BrandSort('za', 'Name Z–A'),
  ],
};

/// Every word of [search] (any case, any order) appears in [text].
bool brandSearchMatches(String text, String search) {
  final words = search.toLowerCase().split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
  final hay = text.toLowerCase();
  return words.every(hay.contains);
}

DateTime? _date(Object? v) => v is String ? DateTime.tryParse(v) : (v is DateTime ? v : null);

int _byDate(DateTime? a, DateTime? b, {required bool nullsLast}) {
  if (a == null && b == null) return 0;
  if (a == null) return nullsLast ? 1 : -1;
  if (b == null) return nullsLast ? -1 : 1;
  return a.compareTo(b);
}

/// The brand's challenges matching [search] (title), in [sort] order; ties keep the server's
/// order (newest first).
List<Map<String, dynamic>> brandChallenges(List<Map<String, dynamic>> all, String search, String sort) {
  final indexed = [
    for (var i = 0; i < all.length; i++)
      if (brandSearchMatches('${all[i]['title']}', search)) (i, all[i]),
  ];
  int title(Map<String, dynamic> a, Map<String, dynamic> b) =>
      '${a['title']}'.toLowerCase().compareTo('${b['title']}'.toLowerCase());
  indexed.sort((x, y) {
    final (ia, a) = x;
    final (ib, b) = y;
    final c = switch (sort) {
      'oldest' => _byDate(_date(a['createdAt']), _date(b['createdAt']), nullsLast: true),
      'popular' => ((b['submissionsCount'] as int?) ?? 0).compareTo((a['submissionsCount'] as int?) ?? 0),
      'ending' => _byDate(_date(a['endDate']), _date(b['endDate']), nullsLast: true),
      'az' => title(a, b),
      'za' => title(b, a),
      _ => _byDate(_date(b['createdAt']), _date(a['createdAt']), nullsLast: false),
    };
    return c != 0 ? c : ia.compareTo(ib);
  });
  return [for (final (_, c) in indexed) c];
}

/// The brand's AI contests matching [search] (title), in [sort] order; ties keep the server's
/// order.
List<AiCampaignSummary> brandAiContests(List<AiCampaignSummary> all, String search, String sort) {
  final indexed = [
    for (var i = 0; i < all.length; i++)
      if (brandSearchMatches(all[i].title, search)) (i, all[i]),
  ];
  indexed.sort((x, y) {
    final (ia, a) = x;
    final (ib, b) = y;
    final c = switch (sort) {
      'newest' => _byDate(b.liveAt, a.liveAt, nullsLast: false),
      'az' => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
      'za' => b.title.toLowerCase().compareTo(a.title.toLowerCase()),
      _ => _byDate(a.deadline, b.deadline, nullsLast: true),
    };
    return c != 0 ? c : ia.compareTo(ib);
  });
  return [for (final (_, c) in indexed) c];
}

/// One of the brand's arcade games, with my best in it.
typedef BrandGame = ({GameCardData game, int bestScore});

/// The brand's games matching [search] (name and category), in [sort] order; ties keep the
/// arcade's order.
List<BrandGame> brandGames(List<BrandGame> all, String search, String sort) {
  final indexed = [
    for (var i = 0; i < all.length; i++)
      if (brandSearchMatches('${all[i].game.title} ${all[i].game.category}', search)) (i, all[i]),
  ];
  indexed.sort((x, y) {
    final (ia, a) = x;
    final (ib, b) = y;
    final c = switch (sort) {
      'best' => b.bestScore.compareTo(a.bestScore),
      'az' => a.game.title.toLowerCase().compareTo(b.game.title.toLowerCase()),
      'za' => b.game.title.toLowerCase().compareTo(a.game.title.toLowerCase()),
      _ => 0,
    };
    return c != 0 ? c : ia.compareTo(ib);
  });
  return [for (final (_, g) in indexed) g];
}
