import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/services/category_store.dart';
import '../../../core/services/creator_challenges_service.dart';
import '../../../shared/theme/app_colors.dart';
import '../../../shared/widgets/app_network_image.dart';
import '../../leaderboard/widgets/leaderboard_widgets.dart';
import '../widgets/create_challenge_fab.dart';
import 'creator_challenge_status_screen.dart';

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

/// My Challenges' sorts: (value, label, emoji). Server-side.
const myChallengeSorts = [
  ('recently_updated', 'Recently updated', '🕒'),
  ('most_players', 'Most players', '🔥'),
  ('newest', 'Newest', '✨'),
  ('oldest', 'Oldest', '📜'),
  ('name_asc', 'A–Z', '🔤'),
  ('name_desc', 'Z–A', '🔡'),
  ('most_viewed', 'Most viewed', '👀'),
  ('ending_soon', 'Ending soon', '⏳'),
];

/// How each status looks: sticker colour, emoji, label.
const _statusMeta = <String, (Color, String, String)>{
  'LIVE': (Color(0xFF4ADE80), '🟢', 'Live'),
  'PAUSED': (Color(0xFF8FB3FF), '⏸', 'Paused'),
  'DRAFT': (Color(0xFFD6D0EE), '✏️', 'Draft'),
  'PENDING_REVIEW': (Color(0xFFF5C451), '⏳', 'Review'),
  'CHANGES_REQUESTED': (Color(0xFFFF8A9C), '🛠', 'Changes'),
  'APPROVED': (Color(0xFF4ADE80), '✅', 'Approved'),
  'SCHEDULED': (Color(0xFFD4A8FF), '🗓', 'Scheduled'),
  'REJECTED': (Color(0xFFFF8A9C), '✕', 'Rejected'),
  'ENDED': (Color(0xFF9A94B8), '🏁', 'Ended'),
  'ARCHIVED': (Color(0xFF9A94B8), '📦', 'Archived'),
};

/// My Challenges, G4 (client's pick, 1 Dec 2026): a compact 3-up poster grid;
/// search on top with one Filter button, and status, category and sort all in
/// one Filter & sort sheet (no row of status chips on the screen). Archived
/// posters are dimmed with Unarchive right on them. Everything is filtered,
/// sorted and paged on the server.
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
  static const _magenta = Color(0xFFB62FD6);
  static const _blue = Color(0xFF2F7BFF);
  static const _pageSize = 24;

  static const _allStatuses = [
    'LIVE',
    'PAUSED',
    'DRAFT',
    'PENDING_REVIEW',
    'CHANGES_REQUESTED',
    'APPROVED',
    'REJECTED',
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

  /// How many sheet filters differ from the defaults (the Filter button's badge).
  int get _activeFilters =>
      (_statusFilter != null ? 1 : 0) +
      (_categoryId != null ? 1 : 0) +
      (_sort != 'recently_updated' ? 1 : 0);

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

  /// Reloads the grid AND the per-status counts. Reloading only the list
  /// left the counts stale ("Draft 2" above three drafts) after creating a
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
      _sort = 'recently_updated';
    });
    _load();
  }

  Future<void> _openFilters() async {
    final picked = await showModalBottomSheet<_Filters>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder:
          (_) => _FilterSheet(
            initial: _Filters(_statusFilter, _categoryId, _sort),
            statuses: _statusOptions,
            counts: _statusCounts,
            total: _totalCount,
            categories: _categories,
            countFor:
                (f) => _service
                    .fetchMyChallengesPage(
                      submissionStatus: f.status,
                      search: _search,
                      sort: f.sort,
                      categoryId: f.categoryId,
                      limit: 1,
                    )
                    .then((r) => r.total),
          ),
    );
    if (picked == null || !mounted) return;
    if (picked.status == _statusFilter &&
        picked.categoryId == _categoryId &&
        picked.sort == _sort) {
      return;
    }
    setState(() {
      _statusFilter = picked.status;
      _categoryId = picked.categoryId;
      _sort = picked.sort;
    });
    _load();
  }

  String get _sortLabel =>
      myChallengeSorts.firstWhere((s) => s.$1 == _sort).$2;

  String get _summary {
    final parts = <String>[
      '$_total challenge${_total == 1 ? '' : 's'}',
      if (_statusFilter != null) _statusMeta[_statusFilter]?.$3 ?? '',
      if (_categoryId != null) _categoryName(_categoryId!),
      _sortLabel,
    ];
    return parts.where((p) => p.isNotEmpty).join(' · ');
  }

  String _categoryName(String id) {
    final c = _categories.firstWhere(
      (c) => '${c['_id'] ?? c['id']}' == id,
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
              'This hides the challenge from player feeds. Your data is kept and you can unarchive it any time.',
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
      _snack(
        status == 'PAUSED'
            ? 'Unarchived — it\'s paused, resume it to go live'
            : 'Unarchived — ready to publish',
      );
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
                      'My Challenges ✦',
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
              child: Row(
                children: [
                  Expanded(
                    child: LbSearchField(
                      key: const Key('my-challenges-search'),
                      controller: _searchCtrl,
                      hint: 'Search your challenges',
                      onChanged: _onSearch,
                      onClear: _clearSearch,
                    ),
                  ),
                  const SizedBox(width: 8),
                  _filterButton(),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 10, 18, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      _summary,
                      key: const Key('my-challenges-count'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  if (_activeFilters > 0)
                    GestureDetector(
                      key: const Key('my-challenges-reset'),
                      onTap: _clearAll,
                      child: const Text(
                        'Clear',
                        style: TextStyle(
                          color: _lilac,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Expanded(child: _buildGrid()),
          ],
        ),
      ),
    );
  }

  Widget _filterButton() {
    final n = _activeFilters;
    return GestureDetector(
      key: const Key('my-challenges-filter'),
      onTap: _openFilters,
      child: Semantics(
        button: true,
        label: 'Filter and sort',
        child: SizedBox(
          width: 46,
          height: 46,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: _card,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.1),
                  ),
                ),
                child: const Icon(
                  Icons.tune_rounded,
                  color: Colors.white,
                  size: 20,
                ),
              ),
              if (n > 0)
                Positioned(
                  right: -2,
                  top: -2,
                  child: Container(
                    key: const Key('my-challenges-filter-badge'),
                    width: 18,
                    height: 18,
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(colors: [_magenta, _blue]),
                    ),
                    child: Text(
                      '$n',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildGrid() {
    if (_loading && _challenges.isEmpty) {
      return const Center(child: CircularProgressIndicator(color: _lilac));
    }
    if (_error != null) return _buildError();
    if (_challenges.isEmpty) return _buildEmpty();
    return RefreshIndicator(
      color: _lilac,
      onRefresh: () async => _refresh(),
      child: CustomScrollView(
        controller: _scroll,
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            sliver: SliverGrid(
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                childAspectRatio: 3 / 4.4,
              ),
              delegate: SliverChildBuilderDelegate((_, i) {
                final c = _challenges[i];
                final id = c['id'] as String;
                return _Poster(
                  key: Key('my-challenge-$id'),
                  challenge: c,
                  onTap: () => _openChallenge(id),
                  onArchive: () => _archive(id),
                  onUnarchive: () => _unarchive(id),
                  onDuplicate: () => _duplicate(id),
                );
              }, childCount: _challenges.length),
            ),
          ),
          if (_loadingMore)
            const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.only(bottom: 16),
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
              ),
            ),
          const SliverToBoxAdapter(child: SizedBox(height: 90)),
        ],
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

/// One poster in the grid: thumbnail, status sticker, ⋮ menu, title and
/// players / views. Archived posters are dimmed with Unarchive on them.
class _Poster extends StatelessWidget {
  final Map<String, dynamic> challenge;
  final VoidCallback onTap;
  final VoidCallback onArchive;
  final VoidCallback onUnarchive;
  final VoidCallback onDuplicate;

  const _Poster({
    super.key,
    required this.challenge,
    required this.onTap,
    required this.onArchive,
    required this.onUnarchive,
    required this.onDuplicate,
  });

  static String _fmt(int n) {
    if (n >= 1000000) return '${(n / 1000000).toStringAsFixed(1)}M';
    if (n >= 1000) return '${(n / 1000).toStringAsFixed(1)}K';
    return '$n';
  }

  /// The second line under the title, by status.
  String _meta(String status, int players, int views) => switch (status) {
    'DRAFT' => 'Finish & submit',
    'PENDING_REVIEW' => 'In review',
    'CHANGES_REQUESTED' => 'Fix & resubmit',
    'REJECTED' => 'Not approved',
    'APPROVED' => 'Ready to publish',
    _ => '$players players · ${_fmt(views)} 👀',
  };

  @override
  Widget build(BuildContext context) {
    final id = challenge['id'] as String;
    final title = challenge['title'] as String;
    final status = challenge['submissionStatus'] as String;
    final thumb = challenge['thumbnailUrl'] as String? ?? '';
    final players = challenge['players'] as int? ?? 0;
    final views = challenge['views'] as int? ?? 0;
    final meta = _statusMeta[status] ?? _statusMeta['DRAFT']!;
    final archived = status == 'ARCHIVED';

    final art =
        thumb.isEmpty
            ? DecoratedBox(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFF5B3A8F), Color(0xFF1D1440)],
                ),
              ),
              child: Center(
                child: Text(meta.$2, style: const TextStyle(fontSize: 26)),
              ),
            )
            : AppNetworkImage(
              thumb,
              fit: BoxFit.cover,
              error: const ColoredBox(color: Color(0xFF1D1440)),
            );

    return GestureDetector(
      onTap: onTap,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Stack(
          fit: StackFit.expand,
          children: [
            archived
                ? ColorFiltered(
                  colorFilter: const ColorFilter.matrix([
                    0.45, 0.35, 0.1, 0, 0, //
                    0.2, 0.6, 0.1, 0, 0, //
                    0.2, 0.35, 0.35, 0, 0, //
                    0, 0, 0, 1, 0,
                  ]),
                  child: Opacity(opacity: 0.75, child: art),
                )
                : art,
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: [0.45, 1],
                  colors: [Colors.transparent, Color(0xD9000000)],
                ),
              ),
            ),
            Positioned(
              left: 5,
              top: 5,
              right: 26,
              child: Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.55),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    meta.$3.toUpperCase(),
                    maxLines: 1,
                    style: TextStyle(
                      color: meta.$1,
                      fontSize: 8.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              right: 0,
              top: 0,
              child: SizedBox(
                width: 30,
                height: 30,
                child: PopupMenuButton<String>(
                  key: Key('my-challenge-menu-$id'),
                  padding: EdgeInsets.zero,
                  icon: const Icon(
                    Icons.more_vert_rounded,
                    color: Colors.white,
                    size: 18,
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
                        if (archived)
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
                        if (!archived)
                          const PopupMenuItem(
                            value: 'archive',
                            child: Text(
                              'Archive',
                              style: TextStyle(color: Color(0xFFEF4444)),
                            ),
                          ),
                      ],
                ),
              ),
            ),
            if (archived)
              Align(
                alignment: const Alignment(0, -0.25),
                child: GestureDetector(
                  key: Key('my-challenge-unarchive-$id'),
                  onTap: onUnarchive,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xD9140D2A),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: const Color(0x80D4A8FF)),
                    ),
                    child: const Text(
                      '↺ Unarchive',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
            Positioned(
              left: 7,
              right: 6,
              bottom: 6,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      height: 1.15,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _meta(status, players, views),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFFE4DCFF),
                      fontSize: 9,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// What the Filter & sort sheet picks.
class _Filters {
  final String? status;
  final String? categoryId;
  final String sort;
  const _Filters(this.status, this.categoryId, this.sort);
}

/// Filter & sort (G4): status tiles with counts, category chips, sort chips,
/// Reset, and "Show N challenges" with the live count for the picks.
class _FilterSheet extends StatefulWidget {
  final _Filters initial;
  final List<String> statuses;
  final Map<String, int> counts;
  final int total;
  final List<Map<String, dynamic>> categories;
  final Future<int> Function(_Filters) countFor;

  const _FilterSheet({
    required this.initial,
    required this.statuses,
    required this.counts,
    required this.total,
    required this.categories,
    required this.countFor,
  });

  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  static const _lilac = Color(0xFFD4A8FF);
  late String? _status = widget.initial.status;
  late String? _category = widget.initial.categoryId;
  late String _sort = widget.initial.sort;
  int? _count;
  int _ask = 0;

  _Filters get _picked => _Filters(_status, _category, _sort);

  @override
  void initState() {
    super.initState();
    _recount();
  }

  Future<void> _recount() async {
    final ask = ++_ask;
    setState(() => _count = null);
    try {
      final n = await widget.countFor(_picked);
      if (mounted && ask == _ask) setState(() => _count = n);
    } catch (_) {}
  }

  void _set(VoidCallback f) {
    setState(f);
    _recount();
  }

  Widget _label(String t) => Padding(
    padding: const EdgeInsets.fromLTRB(2, 14, 0, 8),
    child: Text(
      t.toUpperCase(),
      style: const TextStyle(
        color: AppColors.textMuted,
        fontSize: 10.5,
        letterSpacing: 1,
      ),
    ),
  );

  Widget _chip(Key key, String text, bool on, VoidCallback onTap) =>
      GestureDetector(
        key: key,
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: on ? const Color(0xFFF1ECFF) : const Color(0xFF1B1730),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color:
                  on ? Colors.transparent : Colors.white.withValues(alpha: 0.1),
            ),
          ),
          child: Text(
            text,
            style: TextStyle(
              color: on ? const Color(0xFF140D2A) : Colors.white,
              fontSize: 12,
              fontWeight: on ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
      );

  Widget _tile(String? value) {
    final on = _status == value;
    final meta = value == null ? null : _statusMeta[value];
    final count = value == null ? widget.total : widget.counts[value];
    return GestureDetector(
      key: Key('mc-status-${value ?? 'all'}'),
      onTap: () => _set(() => _status = value),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 9),
        decoration: BoxDecoration(
          color: on ? const Color(0xFFF1ECFF) : const Color(0xFF1B1730),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color:
                on ? Colors.transparent : Colors.white.withValues(alpha: 0.1),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(meta?.$2 ?? '✦', style: const TextStyle(fontSize: 16)),
            const SizedBox(height: 3),
            Text(
              meta?.$3 ?? 'All',
              style: TextStyle(
                color: on ? const Color(0xFF140D2A) : Colors.white,
                fontSize: 11.5,
                fontWeight: on ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
            if (count != null)
              Text(
                '$count',
                style: TextStyle(
                  color: on ? const Color(0xFF140D2A) : AppColors.textMuted,
                  fontSize: 10,
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final n = _count;
    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.85,
      ),
      decoration: const BoxDecoration(
        color: Color(0xFF151225),
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        border: Border(top: BorderSide(color: Color(0x4DD4A8FF))),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 10),
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white24,
                borderRadius: BorderRadius.circular(999),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 0),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Filter & sort',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                        fontFamily: 'ClashDisplay',
                        wordSpacing: 4,
                      ),
                    ),
                  ),
                  GestureDetector(
                    key: const Key('mc-reset'),
                    onTap:
                        () => _set(() {
                          _status = null;
                          _category = null;
                          _sort = 'recently_updated';
                        }),
                    child: const Text(
                      'Reset',
                      style: TextStyle(
                        color: _lilac,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _label('Status'),
                    GridView.count(
                      crossAxisCount: 3,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      mainAxisSpacing: 8,
                      crossAxisSpacing: 8,
                      childAspectRatio: 1.35,
                      children: [
                        _tile(null),
                        for (final s in widget.statuses) _tile(s),
                      ],
                    ),
                    _label('Category'),
                    Wrap(
                      spacing: 7,
                      runSpacing: 7,
                      children: [
                        _chip(
                          const Key('mc-cat-all'),
                          'All',
                          _category == null,
                          () => _set(() => _category = null),
                        ),
                        for (final c in widget.categories)
                          _chip(
                            Key('mc-cat-${c['_id'] ?? c['id']}'),
                            (c['name'] as String?) ?? '',
                            _category == '${c['_id'] ?? c['id']}',
                            () => _set(
                              () => _category = '${c['_id'] ?? c['id']}',
                            ),
                          ),
                      ],
                    ),
                    _label('Sort'),
                    Wrap(
                      spacing: 7,
                      runSpacing: 7,
                      children: [
                        for (final s in myChallengeSorts)
                          _chip(
                            Key('mc-sort-${s.$1}'),
                            '${s.$3} ${s.$2}',
                            _sort == s.$1,
                            () => _set(() => _sort = s.$1),
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 4, 18, 14),
              child: GestureDetector(
                key: const Key('mc-apply'),
                onTap: () => Navigator.pop(context, _picked),
                child: Container(
                  height: 48,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(999),
                    gradient: const LinearGradient(
                      colors: [Color(0xFFB62FD6), Color(0xFF2F7BFF)],
                    ),
                  ),
                  child: Text(
                    n == null
                        ? 'Show challenges'
                        : 'Show $n challenge${n == 1 ? '' : 's'}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
