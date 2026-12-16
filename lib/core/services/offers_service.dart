// Offers — brand offers that unlock at a level (backend ADR 180, decision 9 + 10).
//
// GET /offers lists every live level offer for the player, with whether their level unlocks
// it and whether they've already won it. POST /offers/views reports offers the player has
// actually seen: at least half the card on screen for a second (OfferViewTracker). The
// backend bills one view per player, offer and day; the app never de-dupes (mobile ADR 019).
import 'dart:async';

import 'package:flutter/foundation.dart';

import 'api_client.dart';

class OffersException implements Exception {
  final int statusCode;
  final String message;
  const OffersException(this.statusCode, this.message);
  @override
  String toString() => message;
}

/// How the backend sorts the list (GET /offers `sort`).
enum OfferSort {
  levelAsc('level_asc', 'Level: low to high'),
  levelDesc('level_desc', 'Level: high to low'),
  newest('newest', 'Newest'),
  nameAz('name_asc', 'Name A–Z'),
  nameZa('name_desc', 'Name Z–A');

  const OfferSort(this.api, this.label);
  final String api;
  final String label;
}

class OfferBrand {
  final String id;
  final String name;
  final String? logo;
  const OfferBrand({required this.id, required this.name, this.logo});
}

class OfferCatalogItem {
  final String id;
  final String name;
  final String? description;
  final int level;
  final String? voucherLabel;
  final String? voucherValue;
  final DateTime? endsAt;
  final bool unlocked;
  final bool won;
  final OfferBrand? brand;

  const OfferCatalogItem({
    required this.id,
    required this.name,
    required this.level,
    this.description,
    this.voucherLabel,
    this.voucherValue,
    this.endsAt,
    this.unlocked = false,
    this.won = false,
    this.brand,
  });

  factory OfferCatalogItem.fromJson(Map<String, dynamic> j) {
    final b = j['brand'];
    String? str(dynamic v) => v == null || '$v'.isEmpty ? null : '$v';
    return OfferCatalogItem(
      id: '${j['_id'] ?? ''}',
      name: '${j['name'] ?? ''}',
      description: str(j['description']),
      level: j['level'] is num ? (j['level'] as num).toInt() : int.tryParse('${j['level']}') ?? 1,
      voucherLabel: str(j['voucherLabel']),
      voucherValue: str(j['voucherValue']),
      endsAt: j['endsAt'] == null ? null : DateTime.tryParse('${j['endsAt']}'),
      unlocked: j['unlocked'] == true,
      won: j['won'] == true,
      brand: b is Map
          ? OfferBrand(id: '${b['id'] ?? ''}', name: '${b['name'] ?? ''}', logo: str(b['logo']))
          : null,
    );
  }
}

class OfferCatalogPage {
  final List<OfferCatalogItem> items;
  final int page;
  final int totalPages;
  final int totalCount;
  final int myLevel;
  const OfferCatalogPage({
    required this.items,
    required this.page,
    required this.totalPages,
    required this.totalCount,
    required this.myLevel,
  });
  bool get hasMore => page < totalPages;
}

class OffersService {
  static OffersService _instance = OffersService._();
  factory OffersService() => _instance;
  OffersService._();

  /// Tests swap in a fake.
  @visibleForTesting
  static set instance(OffersService s) => _instance = s;

  @protected
  OffersService.forTesting();

  final _client = ApiClient();

  Future<OfferCatalogPage> list({String search = '', OfferSort sort = OfferSort.levelAsc, int page = 1, int limit = 20}) async {
    final q = <String, String>{
      'sort': sort.api,
      'page': '$page',
      'limit': '$limit',
      if (search.trim().isNotEmpty) 'search': search.trim(),
    };
    final res = await _client.send('GET', '/offers?${Uri(queryParameters: q).query}');
    if (!res.ok) throw OffersException(res.statusCode, res.message);
    final d = Map<String, dynamic>.from(res.data as Map);
    final rows = (d['responses'] as List? ?? const [])
        .whereType<Map>()
        .map((m) => OfferCatalogItem.fromJson(Map<String, dynamic>.from(m)))
        .toList();
    int n(dynamic v, int fallback) => v is num ? v.toInt() : fallback;
    return OfferCatalogPage(
      items: rows,
      page: n(d['page'], page),
      totalPages: n(d['totalPages'], 1),
      totalCount: n(d['totalCount'], rows.length),
      myLevel: n(d['myLevel'], 1),
    );
  }

  /// Fire-and-forget: a lost report only means one uncounted view.
  Future<void> recordViews(List<String> offerIds) async {
    if (offerIds.isEmpty) return;
    try {
      await _client.send('POST', '/offers/views', body: {'offerIds': offerIds});
    } catch (e) {
      debugPrint('[Offers] view report failed: $e');
    }
  }
}

/// Collects seen offers and sends them in one request: [delay] after the first one, at once
/// when [maxBatch] (the backend's limit) is reached, and on [flush] (screen closing).
class OfferViewBatcher {
  OfferViewBatcher({
    required this.send,
    this.delay = const Duration(seconds: 3),
    this.maxBatch = 50,
  });

  final Future<void> Function(List<String> offerIds) send;
  final Duration delay;
  final int maxBatch;
  final _pending = <String>[];
  Timer? _timer;

  void add(String offerId) {
    _pending.add(offerId);
    if (_pending.length >= maxBatch) {
      flush();
    } else {
      _timer ??= Timer(delay, flush);
    }
  }

  void flush() {
    _timer?.cancel();
    _timer = null;
    while (_pending.isNotEmpty) {
      final take = _pending.length < maxBatch ? _pending.length : maxBatch;
      final batch = _pending.sublist(0, take);
      _pending.removeRange(0, take);
      unawaited(send(batch));
    }
  }
}
