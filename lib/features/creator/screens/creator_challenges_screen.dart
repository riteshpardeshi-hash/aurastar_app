import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/services/category_store.dart';
import '../../../core/services/creator_challenges_service.dart';
import '../../../shared/theme/app_colors.dart';
import '../../leaderboard/widgets/leaderboard_widgets.dart';
import '../widgets/create_challenge_fab.dart';
import 'creator_challenge_status_screen.dart';
import '../../../shared/widgets/app_network_image.dart';

/// The filters endpoint returns each status as an object
/// (`{value: draft, label: draft}`), not a bare string, and in lowercase.
/// Calling `toString()` on that rendered the raw map as the chip text.
/// Normalise to the upper-case status strings the rest of this screen
/// (labels, counts, card styling, the fallback list) already uses.
@visibleForTesting
List<String> parseStatusOptions(List<dynamic> raw) => [
  for (final e in raw)
    if ((e is Map ? e['value'] : e)?.toString().trim() case final v?
        when v.isNotEmpty)
      v.toUpperCase(),
];

/// My Challenges' sorts: (value, label, emoji, subtitle). Server-side.
const myChallengeSorts = [
  ('recently_updated', 'Recently updated', '🕒', 'What you touched last'),
  ('newest', 'Newest', '✨', 'Latest drops first'),
  ('oldest', 'Oldest', '📜', 'Where it all started'),
  ('name_asc', 'Name A–Z', '🔤', 'Alphabetical'),
  ('name_desc', 'Name Z–A', '🔡', 'Reverse alphabetical'),
  ('most_players', 'Most players', '🔥', 'Your biggest hits'),
  ('most_viewed', 'Most viewed', '👀', 'The most eyes on it'),
  ('ending_soon', 'Ending soon', '⏳', 'Running out of time'),
];

/// My Challenges (client, 30 Nov 2026): search, status chips, category and
/// sort filters that all combine (on the server, the list is paged), richer
/// cards with players / views / time left, and the shared create button.
class CreatorChallengesScreen extends StatefulWidget {
  const CreatorChallengesScreen({super.key});

  @override
  State<CreatorChallengesScreen> createState() =>
      _CreatorChallengesScreenState();
}

class _CreatorChallengesScreenState extends State<CreatorChallengesScreen> {
  static const _bg = Color(0xFF080810);
  static const _card = Color(0xFF12101E);
  static const _lilac = Color(0xFFD4A8FF);
  static const _pageSize = 20;

  static const _allStatuses = [
    'DRAFT',
    'PENDING_REVIEW',
    'APPROVED',
    'CHANGES_REQUESTED',
    'REJECTED',
    'LIVE',
    'PAUSED',
    'ARCHIVED',
  ];

  final _service = CreatorChallengesService();
  final _searchCtrl = TextEditingController();
  final _scroll = ScrollController();
  Timer? _debounce;

  bool _loading = true;
  bool _loadingMore = false;
  String? _error;
  final List<Map<String, dynamic>> _challenges = [];
  int _total = 0;
  int _page = 1;
  int _request = 0;

  List<String> _statusOptions = _allStatuses;
  Map<String, int> _statusCounts = {};
  int _totalCount = 0;
  List<Map<String, dynamic>> _categories = const [];

  String? _statusFilter;
  String _search = '';
  String _sort = 'recently_updated';
  String? _categoryId;

  bool get _hasMore => _challenges.length < _total;
  bool get _filtered =>
      _search.isNotEmpty || _statusFilter != null || _categoryId != null;

  @override
  void initState() {
    super.initState();
    _loadFilters();
    _loadStatusSummary();
    _loadCategories();
    _load();
    _scroll.addListener(() {
      if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 300) {
        _loadMore();
      }
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchCtrl.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _loadFilters() async {
    final filters = await _service.fetchChallengeFilters();
    final statuses = pickField(filters, [
      'statuses',
      'status',
      'submissionStatuses',
    ]);
    if (!mounted || statuses is! List || statuses.isEmpty) return;
    final options = parseStatusOptions(statuses);
    if (options.isEmpty) return;
    setState(() => _statusOptions = options);
  }

  Future<void> _loadStatusSummary() async {
    final summary = await _service.fetchStatusSummary();
    if (!mounted) return;
    final byStatus = summary['byStatus'] as Map<String, dynamic>? ?? {};
    setState(() {
      _statusCounts = byStatus.map(
        (k, v) => MapEntry(k, (v as num?)?.toInt() ?? 0),
      );
      _totalCount = (summary['total'] as num?)?.toInt() ?? 0;
    });
  }

  Future<void> _loadCategories() async {
    try {
      final list = await CategoryStore.instance.load();
      if (mounted) setState(() => _categories = list);
    } catch (_) {}
  }

  Future<void> _load() async {
    final request = ++_request;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await _service.fetchMyChallengesPage(
        submissionStatus: _statusFilter,
        search: _search,
        sort: _sort,
        categoryId: _categoryId,
        limit: _pageSize,
      );
      if (!mounted || request != _request) return;
      setState(() {
        _challenges
          ..clear()
          ..addAll(res.items.map(normaliseCreatorChallenge));
        _total = res.total;
        _page = 2;
        _loading = false;
      });
    } catch (e) {
      if (!mounted || request != _request) return;
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _loading = false;
      });
    }
  }

  Future<void> _loadMore() async {
    if (_loading || _loadingMore || !_hasMore) return;
    final request = _request;
    setState(() => _loadingMore = true);
    try {
      final res = await _service.fetchMyChallengesPage(
        submissionStatus: _statusFilter,
        search: _search,
        sort: _sort,
        categoryId: _categoryId,
        page: _page,
        limit: _pageSize,
      );
      if (!mounted || request != _request) return;
      setState(() {
        _challenges.addAll(res.items.map(normaliseCreatorChallenge));
        _total = res.total;
        _page += 1;
        _loadingMore = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  /// Reloads the list AND the per-status chip counts. Reloading only the list
  /// left the chips stale ("Draft (2)" above three drafts) after creating a
  /// challenge or changing one on its status screen.
  void _refresh() {
    _load();
    _loadStatusSummary();
  }

  void _onSearch(String v) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      if (v.trim() == _search) return;
      _search = v.trim();
      _load();
    });
  }

  void _clearSearch() {
    _debounce?.cancel();
    _searchCtrl.clear();
    if (_search.isEmpty) return;
    _search = '';
    _load();
  }

  void _clearAll() {
    _debounce?.cancel();
    _searchCtrl.clear();
    setState(() {
      _search = '';
      _statusFilter = null;
      _categoryId = null;
    });
    _load();
  }

  Future<void> _pickSort() async {
    final picked = await showLbOptionSheet<String>(
      context,
      title: 'Sort your challenges',
      options: [
        for (final s in myChallengeSorts) LbOption(s.$1, s.$3, s.$2, s.$4),
      ],
      current: _sort,
    );
    if (picked != null && picked != _sort) {
      setState(() => _sort = picked);
      _load();
    }
  }

  Future<void> _pickCategory() async {
    final picked = await showLbOptionSheet<String>(
      context,
      title: 'Pick a category',
      options: [
        const LbOption('', '🗂️', 'All categories', 'Every challenge you made'),
        for (final c in _categories)
          LbOption(
            '${c['_id'] ?? c['id'] ?? ''}',
            '🏷️',
            (c['name'] as String?) ?? '',
            '',
          ),
      ],
      current: _categoryId ?? '',
    );
    if (picked == null) return;
    final next = picked.isEmpty ? null : picked;
    if (next == _categoryId) return;
    setState(() => _categoryId = next);
    _load();
  }

  String get _sortLabel => myChallengeSorts.firstWhere((s) => s.$1 == _sort).$2;
  String get _categoryLabel {
    if (_categoryId == null) return 'All categories';
    final c = _categories.firstWhere(
      (c) => '${c['_id'] ?? c['id']}' == _categoryId,
      orElse: () => const {},
    );
    return (c['name'] as String?) ?? 'Category';
  }

  Future<void> _openChallenge(String id) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CreatorChallengeStatusScreen(challengeId: id),
      ),
    );
    _refresh();
  }

  void _snack(String msg) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(msg),
          backgroundColor: const Color(0xFF1A0A2E),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      );
  }

  Future<void> _archive(String id) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (_) => AlertDialog(
            backgroundColor: const Color(0xFF12102A),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
            title: const Text(
              'Archive Challenge',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
            content: const Text(
              'This hides the challenge from player feeds. Your data is preserved and this can be reviewed later.',
              style: TextStyle(color: AppColors.textMuted),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text(
                  'Cancel',
                  style: TextStyle(color: AppColors.textMuted),
                ),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text(
                  'Archive',
                  style: TextStyle(
                    color: Color(0xFFEF4444),
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
    );
    if (confirmed != true) return;
    try {
      await _service.archive(id);
      _snack('Challenge archived');
      _refresh();
    } catch (e) {
      _snack(e.toString());
    }
  }

  Future<void> _unarchive(String id) async {
    try {
      final status = await _service.unarchive(id);
      _snack(status == 'PAUSED'
          ? 'Unarchived — it\'s paused, resume it to go live'
          : 'Unarchived — ready to publish');
      _refresh();
    } catch (e) {
      _snack(e.toString());
    }
  }

  Future<void> _duplicate(String id) async {
    try {
      await _service.duplicate(id);
      _snack('Duplicated as a new draft');
      _refresh();
    } catch (e) {
      _snack(e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      floatingActionButton: CreateChallengeFab(onCreated: _refresh),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 16, 4),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(
                      Icons.arrow_back_rounded,
                      color: Colors.white,
                    ),
                  ),
                  const Expanded(
                    child: Text(
                      'My Challenges',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.w600,
                        fontFamily: 'ClashDisplay',
                        wordSpacing: 5,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: LbSearchField(
                key: const Key('my-challenges-search'),
                controller: _searchCtrl,
                hint: 'Search your challenges',
                onChanged: _onSearch,
                onClear: _clearSearch,
              ),
            ),
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  Expanded(
                    child: LbSelectorPill(
                      key: const Key('my-challenges-category'),
                      emoji: '🏷️',
                      label: _categoryLabel,
                      onTap: _pickCategory,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: LbSelectorPill(
                      key: const Key('my-challenges-sort'),
                      emoji: '↕️',
                      label: _sortLabel,
                      onTap: _pickSort,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 36,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: [
                  _statusChip(
                    'all',
                    _totalCount > 0 ? 'All $_totalCount' : 'All',
                    _statusFilter == null,
                    () {
                      setState(() => _statusFilter = null);
                      _load();
                    },
                  ),
                  for (final s in _statusOptions)
                    _statusChip(
                      s,
                      _statusCounts[s] != null
                          ? '${_statusLabel(s)} ${_statusCounts[s]}'
                          : _statusLabel(s),
                      _statusFilter == s,
                      () {
                        setState(() => _statusFilter = s);
                        _load();
                      },
                    ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            Expanded(child: _buildList()),
          ],
        ),
      ),
    );
  }

  Widget _buildList() {
    if (_loading && _challenges.isEmpty) {
      return const Center(child: CircularProgressIndicator(color: _lilac));
    }
    if (_error != null) return _buildError();
    if (_challenges.isEmpty) return _buildEmpty();
    return RefreshIndicator(
      color: _lilac,
      onRefresh: _load,
      child: ListView.builder(
        controller: _scroll,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
        itemCount: _challenges.length + 1 + (_loadingMore ? 1 : 0),
        itemBuilder: (_, i) {
          if (i == 0) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 8, left: 2),
              child: Text(
                '$_total challenge${_total == 1 ? '' : 's'}',
                key: const Key('my-challenges-count'),
                style: const TextStyle(
                  color: AppColors.textMuted,
                  fontSize: 12,
                ),
              ),
            );
          }
          i -= 1;
          if (i >= _challenges.length) {
            return const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Center(
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    color: _lilac,
                    strokeWidth: 2,
                  ),
                ),
              ),
            );
          }
          final c = _challenges[i];
          return _ChallengeCard(
            key: Key('my-challenge-${c['id']}'),
            challenge: c,
            onTap: () => _openChallenge(c['id'] as String),
            onArchive: () => _archive(c['id'] as String),
            onUnarchive: () => _unarchive(c['id'] as String),
            onDuplicate: () => _duplicate(c['id'] as String),
          );
        },
      ),
    );
  }

  String _statusLabel(String s) => switch (s) {
    'PENDING_REVIEW' => 'In Review',
    'CHANGES_REQUESTED' => 'Changes Requested',
    _ => s[0] + s.substring(1).toLowerCase(),
  };

  Widget _statusChip(
    String key,
    String label,
    bool selected,
    VoidCallback onTap,
  ) {
    return GestureDetector(
      key: Key('my-challenges-status-$key'),
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(right: 6),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFFF4F1FF) : _card,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? const Color(0xFF120C22) : Colors.white,
            fontSize: 12,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ),
    );
  }

  Widget _buildError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.cloud_off_rounded,
              color: Colors.white24,
              size: 52,
            ),
            const SizedBox(height: 16),
            const Text(
              "Couldn't load your challenges",
              style: TextStyle(
                color: AppColors.textMuted,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _error!,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white30,
                fontSize: 13,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 16),
            TextButton(
              key: const Key('my-challenges-retry'),
              onPressed: _load,
              child: const Text(
                'Retry',
                style: TextStyle(color: _lilac, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmpty() {
    final searching = _search.isNotEmpty;
    final title =
        searching
            ? 'No challenges match "$_search"'
            : _filtered
            ? 'Nothing here with these filters'
            : 'No challenges yet';
    final line =
        _filtered
            ? 'Try another word or clear the filters.'
            : 'Tap + to drop your first challenge — your era starts now ✦';
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        const SizedBox(height: 90),
        const Icon(Icons.videocam_outlined, color: Colors.white24, size: 52),
        const SizedBox(height: 16),
        Text(
          title,
          key: const Key('my-challenges-empty'),
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: AppColors.textMuted,
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          line,
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.white30, fontSize: 13),
        ),
        if (_filtered)
          Center(
            child: TextButton(
              key: const Key('my-challenges-clear'),
              onPressed: _clearAll,
              child: const Text(
                'Clear filters',
                style: TextStyle(color: _lilac, fontWeight: FontWeight.w700),
              ),
            ),
          ),
      ],
    );
  }
}

class _ChallengeCard extends StatelessWidget {
  final Map<String, dynamic> challenge;
  final VoidCallback onTap;
  final VoidCallback onArchive;
  final VoidCallback onUnarchive;
  final VoidCallback onDuplicate;

  const _ChallengeCard({
    super.key,
    required this.challenge,
    required this.onTap,
    required this.onArchive,
    required this.onUnarchive,
    required this.onDuplicate,
  });

  static const _statusMeta = {
    'DRAFT': (Color(0xFF9A94B8), Icons.edit_note_rounded, 'Draft'),
    'PENDING_REVIEW': (
      Color(0xFFF5C451),
      Icons.hourglass_top_rounded,
      'In Review',
    ),
    'APPROVED': (
      Color(0xFF4ADE80),
      Icons.check_circle_outline_rounded,
      'Approved',
    ),
    'REJECTED': (Color(0xFFFF6B7D), Icons.cancel_outlined, 'Rejected'),
    'CHANGES_REQUESTED': (
      Color(0xFFF5C451),
      Icons.rate_review_outlined,
      'Changes Requested',
    ),
    'ARCHIVED': (Color(0xFF9A94B8), Icons.archive_outlined, 'Archived'),
    'LIVE': (Color(0xFF4ADE80), Icons.bolt_rounded, 'Live'),
    'PAUSED': (Color(0xFF9A94B8), Icons.pause_circle_outline_rounded, 'Paused'),
    'SCHEDULED': (Color(0xFFD4A8FF), Icons.schedule_rounded, 'Scheduled'),
    'ENDED': (Color(0xFF9A94B8), Icons.flag_outlined, 'Ended'),
  };

  static String _fmt(int n) {
    if (n >= 1000000) return '${(n / 1000000).toStringAsFixed(1)}M';
    if (n >= 1000) return '${(n / 1000).toStringAsFixed(1)}K';
    return '$n';
  }

  /// "9d left" / "ends today" / "ended", from the end date; null without one.
  static String? _timeLeft(Object? raw) {
    final end = raw is String ? DateTime.tryParse(raw) : null;
    if (end == null) return null;
    final left = end.difference(DateTime.now());
    if (left.isNegative) return 'ended';
    if (left.inDays >= 1) return '${left.inDays}d left';
    return 'ends today';
  }

  @override
  Widget build(BuildContext context) {
    final title = challenge['title'] as String;
    final categoryName = challenge['categoryName'] as String;
    final status = challenge['submissionStatus'] as String;
    final auraScore = challenge['auraScore'] as int?;
    final thumb = challenge['thumbnailUrl'] as String? ?? '';
    final players = challenge['players'] as int? ?? 0;
    final views = challenge['views'] as int? ?? 0;
    final left = _timeLeft(challenge['endDate']);
    final meta = _statusMeta[status] ?? _statusMeta['DRAFT']!;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: const Color(0xFF12101E),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
        ),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: SizedBox(
                width: 54,
                height: 68,
                child:
                    thumb.isEmpty
                        ? DecoratedBox(
                          decoration: const BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [Color(0xFF5B3A8F), Color(0xFF1D1440)],
                            ),
                          ),
                          child: Icon(meta.$2, color: Colors.white54, size: 22),
                        )
                        : AppNetworkImage(
                          thumb,
                          fit: BoxFit.cover,
                          error: const ColoredBox(color: Color(0xFF1D1440)),
                        ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title.isEmpty ? 'Untitled Challenge' : title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: meta.$1.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          meta.$3,
                          style: TextStyle(
                            color: meta.$1,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (categoryName.isNotEmpty) ...[
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            categoryName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppColors.textFaint,
                              fontSize: 11,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 5),
                  Text(
                    [
                      '$players player${players == 1 ? '' : 's'}',
                      '${_fmt(views)} views',
                      if (left != null) left,
                    ].join(' · '),
                    style: const TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
            if (auraScore != null) ...[
              const Icon(
                Icons.auto_awesome,
                color: Color(0xFFF5C451),
                size: 14,
              ),
              const SizedBox(width: 3),
              Text(
                '$auraScore',
                style: const TextStyle(
                  color: Color(0xFFF5C451),
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
            ],
            PopupMenuButton<String>(
              icon: const Icon(
                Icons.more_vert_rounded,
                color: Colors.white38,
                size: 20,
              ),
              color: const Color(0xFF12102A),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              onSelected: (v) {
                if (v == 'archive') onArchive();
                if (v == 'unarchive') onUnarchive();
                if (v == 'duplicate') onDuplicate();
              },
              itemBuilder:
                  (_) => [
                    if (status == 'ARCHIVED')
                      const PopupMenuItem(
                        key: Key('my-challenge-unarchive'),
                        value: 'unarchive',
                        child: Text(
                          'Unarchive',
                          style: TextStyle(color: Colors.white),
                        ),
                      ),
                    const PopupMenuItem(
                      value: 'duplicate',
                      child: Text(
                        'Duplicate',
                        style: TextStyle(color: Colors.white),
                      ),
                    ),
                    if (status != 'ARCHIVED')
                      const PopupMenuItem(
                        value: 'archive',
                        child: Text(
                          'Archive',
                          style: TextStyle(color: Color(0xFFEF4444)),
                        ),
                      ),
                  ],
            ),
          ],
        ),
      ),
    );
  }
}
