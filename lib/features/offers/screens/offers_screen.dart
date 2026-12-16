import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/services/offers_service.dart';
import '../../../shared/theme/app_colors.dart';
import '../../../shared/widgets/app_network_image.dart';
import '../../../shared/widgets/offer_view_tracker.dart';

/// Which offers to show, on top of the search and sort.
enum _Filter { all, unlocked, locked }

const _bg = Color(0xFF000000);
const _card = Color(0xFF12101A);
const _gold = Color(0xFFF2C14E);
const _green = Color(0xFF36DCA2);

/// Brand offers that unlock at a level (backend ADR 180). Search (offer or brand name) and
/// sort run on the server; the All / Unlocked / Locked filter applies to what's loaded.
/// Every card reports a view once half of it has been on screen for a second.
class OffersScreen extends StatefulWidget {
  const OffersScreen({super.key, this.trackViews = true});

  /// Off in widget tests that don't exercise view reporting.
  final bool trackViews;

  @override
  State<OffersScreen> createState() => _OffersScreenState();
}

class _OffersScreenState extends State<OffersScreen> {
  final _service = OffersService();
  final _searchCtrl = TextEditingController();
  final _scroll = ScrollController();
  late final _views = OfferViewBatcher(send: _service.recordViews);
  Timer? _debounce;

  List<OfferCatalogItem> _items = [];
  OfferSort _sort = OfferSort.levelAsc;
  _Filter _filter = _Filter.all;
  String _search = '';
  int _page = 1;
  bool _hasMore = false;
  int _myLevel = 1;
  bool _loading = true;
  bool _loadingMore = false;
  String? _error;
  int _request = 0;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 400) _loadMore();
    });
    _load();
  }

  @override
  void dispose() {
    _views.flush();
    _debounce?.cancel();
    _searchCtrl.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final req = ++_request;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final p = await _service.list(search: _search, sort: _sort, page: 1);
      if (!mounted || req != _request) return;
      setState(() {
        _items = p.items;
        _page = p.page;
        _hasMore = p.hasMore;
        _myLevel = p.myLevel;
        _loading = false;
      });
    } catch (e) {
      if (!mounted || req != _request) return;
      setState(() {
        _loading = false;
        _error = e is OffersException ? e.message : "Couldn't load offers. Pull to retry.";
      });
    }
  }

  Future<void> _loadMore() async {
    if (_loading || _loadingMore || !_hasMore) return;
    final req = _request;
    setState(() => _loadingMore = true);
    try {
      final p = await _service.list(search: _search, sort: _sort, page: _page + 1);
      if (!mounted || req != _request) return;
      setState(() {
        _items = [..._items, ...p.items];
        _page = p.page;
        _hasMore = p.hasMore;
      });
    } catch (_) {
      // The next scroll tries again.
    } finally {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  void _onSearch(String v) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      if (v.trim() == _search) return;
      _search = v.trim();
      _load();
    });
    setState(() {});
  }

  void _clearSearch() {
    _debounce?.cancel();
    _searchCtrl.clear();
    if (_search.isEmpty) return setState(() {});
    _search = '';
    _load();
  }

  List<OfferCatalogItem> get _shown => switch (_filter) {
        _Filter.all => _items,
        _Filter.unlocked => _items.where((o) => o.unlocked).toList(),
        _Filter.locked => _items.where((o) => !o.unlocked).toList(),
      };

  Future<void> _pickSort() async {
    final picked = await showModalBottomSheet<OfferSort>(
      context: context,
      backgroundColor: _card,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (context) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 16, 20, 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text('Sort by', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700)),
            ),
          ),
          for (final o in OfferSort.values)
            ListTile(
              title: Text(o.label,
                  style: TextStyle(
                    color: o == _sort ? Colors.white : AppColors.textMuted,
                    fontWeight: o == _sort ? FontWeight.w700 : FontWeight.w500,
                  )),
              trailing: o == _sort ? const Icon(Icons.check_rounded, color: AppColors.accentLight) : null,
              onTap: () => Navigator.pop(context, o),
            ),
          const SizedBox(height: 8),
        ]),
      ),
    );
    if (picked != null && picked != _sort && mounted) {
      _sort = picked;
      _load();
    }
  }

  Widget _chip({Key? key, required String label, required bool selected, IconData? icon, required VoidCallback onTap}) {
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: GestureDetector(
        key: key,
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: selected ? AppColors.accent : Colors.transparent,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: selected ? AppColors.accent : Colors.white12),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (icon != null) ...[Icon(icon, size: 14, color: AppColors.textMuted), const SizedBox(width: 4)],
            Text(label,
                style: TextStyle(
                  color: selected ? Colors.white : AppColors.textMuted,
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                )),
          ]),
        ),
      ),
    );
  }

  Widget _searchBar() => TextField(
        key: const Key('offers-search'),
        controller: _searchCtrl,
        onChanged: _onSearch,
        textInputAction: TextInputAction.search,
        style: const TextStyle(color: Colors.white, fontSize: 14),
        cursorColor: AppColors.accentLight,
        decoration: InputDecoration(
          hintText: 'Search by offer or brand',
          hintStyle: const TextStyle(color: AppColors.textFaint, fontSize: 13.5),
          prefixIcon: const Icon(Icons.search, color: Colors.white38, size: 20),
          suffixIcon: _searchCtrl.text.isEmpty
              ? null
              : IconButton(
                  key: const Key('offers-search-clear'),
                  tooltip: 'Clear search',
                  icon: const Icon(Icons.close_rounded, color: Colors.white38, size: 18),
                  onPressed: _clearSearch,
                ),
          isDense: true,
          filled: true,
          fillColor: _card,
          contentPadding: const EdgeInsets.symmetric(vertical: 12),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: AppColors.accent, width: 1),
          ),
        ),
      );

  Widget _filters() {
    final unlocked = _items.where((o) => o.unlocked).length;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(children: [
        _chip(key: const Key('offers-sort'), label: _sort.label, icon: Icons.swap_vert_rounded, selected: false, onTap: _pickSort),
        _chip(label: 'All', selected: _filter == _Filter.all, onTap: () => setState(() => _filter = _Filter.all)),
        _chip(
          key: const Key('offers-filter-unlocked'),
          label: unlocked == 0 ? 'Unlocked' : 'Unlocked · $unlocked',
          selected: _filter == _Filter.unlocked,
          onTap: () => setState(() => _filter = _Filter.unlocked),
        ),
        _chip(
          key: const Key('offers-filter-locked'),
          label: 'Locked',
          selected: _filter == _Filter.locked,
          onTap: () => setState(() => _filter = _Filter.locked),
        ),
      ]),
    );
  }

  Widget _header() => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: const LinearGradient(colors: [Color(0xFF3B1470), Color(0xFF1B2A6B)]),
        ),
        child: Row(children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.35), borderRadius: BorderRadius.circular(14)),
            child: Text('Lv $_myLevel',
                key: const Key('offers-my-level'),
                style: const TextStyle(fontFamily: 'ClashDisplay', color: _gold, fontSize: 20, fontWeight: FontWeight.w700)),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Text(
              'Level up to unlock brand drops. Hit the level and it lands in your rewards, no Aura spent 🎁',
              style: TextStyle(color: Colors.white, fontSize: 13, height: 1.35),
            ),
          ),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final shown = _shown;
    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        backgroundColor: _bg,
        foregroundColor: Colors.white,
        title: const Text('Offers', style: TextStyle(fontFamily: 'ClashDisplay', fontWeight: FontWeight.w600)),
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        color: AppColors.accentLight,
        child: ListView(
          controller: _scroll,
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
          children: [
            _header(),
            const SizedBox(height: 14),
            _searchBar(),
            const SizedBox(height: 10),
            _filters(),
            const SizedBox(height: 14),
            if (_loading)
              const Padding(
                padding: EdgeInsets.only(top: 60),
                child: Center(child: CircularProgressIndicator(color: AppColors.accentLight)),
              )
            else if (_error != null)
              _empty(_error!, key: const Key('offers-error'))
            else if (shown.isEmpty)
              _empty(
                _search.isNotEmpty
                    ? 'No offers match "$_search".'
                    : _filter == _Filter.unlocked
                        ? 'Nothing unlocked yet. Farm some Aura and level up 🔥'
                        : _filter == _Filter.locked
                            ? "You've unlocked every offer here. Main character energy ✦"
                            : 'No brand drops right now. Check back soon 👀',
                key: const Key('offers-empty'),
              )
            else
              for (final o in shown) ...[
                OfferViewTracker(
                  detectorKey: ValueKey('offer-view-${o.id}'),
                  enabled: widget.trackViews,
                  onView: () => _views.add(o.id),
                  child: _OfferCard(offer: o, myLevel: _myLevel),
                ),
                const SizedBox(height: 10),
              ],
            if (_loadingMore)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Center(child: CircularProgressIndicator(color: AppColors.accentLight, strokeWidth: 2)),
              ),
          ],
        ),
      ),
    );
  }

  Widget _empty(String text, {Key? key}) => Padding(
        padding: const EdgeInsets.only(top: 50),
        child: Text(text,
            key: key,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.textMuted, fontSize: 13.5, height: 1.5)),
      );
}

class _OfferCard extends StatelessWidget {
  const _OfferCard({required this.offer, required this.myLevel});
  final OfferCatalogItem offer;
  final int myLevel;

  @override
  Widget build(BuildContext context) {
    final o = offer;
    final logo = o.brand?.logo;
    final (String status, Color color) = o.won
        ? ('In your rewards ✓', _green)
        : o.unlocked
            ? ('Unlocked ✦', _green)
            : ('🔒 ${o.level - myLevel} level${o.level - myLevel == 1 ? '' : 's'} to go', AppColors.textMuted);
    final value = [o.voucherValue, o.voucherLabel].whereType<String>().join(' · ');
    return Container(
      key: Key('offer-card-${o.id}'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: o.unlocked ? _gold.withValues(alpha: 0.45) : Colors.white10),
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: Container(
            width: 52,
            height: 52,
            color: const Color(0xFF1E1A2B),
            child: logo == null
                ? Center(
                    child: Text((o.brand?.name.isNotEmpty ?? false) ? o.brand!.name[0].toUpperCase() : '🎁',
                        style: const TextStyle(color: AppColors.accentLight, fontSize: 20, fontWeight: FontWeight.w700)),
                  )
                : AppNetworkImage(logo, width: 52, height: 52, fit: BoxFit.cover),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (o.brand != null)
              Text(o.brand!.name, style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
            Text(o.name,
                style: const TextStyle(fontFamily: 'ClashDisplay', color: Colors.white, fontSize: 16, fontWeight: FontWeight.w600)),
            if (value.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(value, style: const TextStyle(color: _gold, fontSize: 13, fontWeight: FontWeight.w600)),
            ],
            const SizedBox(height: 8),
            Wrap(spacing: 6, runSpacing: 6, children: [
              _pill('Level ${o.level}', AppColors.accentLight),
              _pill(status, color),
            ]),
          ]),
        ),
      ]),
    );
  }

  Widget _pill(String text, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: color.withValues(alpha: 0.5)),
        ),
        child: Text(text, style: TextStyle(color: color, fontSize: 11.5, fontWeight: FontWeight.w600)),
      );
}
