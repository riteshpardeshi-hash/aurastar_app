import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aura_app/core/services/offers_service.dart';
import 'package:aura_app/features/offers/screens/offers_screen.dart';

/// Records every list call and answers from a fixed catalog, filtering by search the way
/// the backend does (every word, offer or brand name, any case).
class _FakeOffers extends OffersService {
  _FakeOffers() : super.forTesting();
  final calls = <({String search, OfferSort sort, int page})>[];
  final viewed = <List<String>>[];

  static final all = [
    OfferCatalogItem(id: 'o1', name: 'Free coffee', level: 2, unlocked: true, won: true,
        brand: const OfferBrand(id: 'b1', name: 'Brew Co')),
    OfferCatalogItem(id: 'o2', name: 'Pizza slice', level: 5, unlocked: true,
        brand: const OfferBrand(id: 'b2', name: 'Slice Club'), voucherValue: '₹100 off'),
    OfferCatalogItem(id: 'o3', name: 'Sneaker drop', level: 12,
        brand: const OfferBrand(id: 'b3', name: 'Kicks')),
  ];

  @override
  Future<OfferCatalogPage> list({String search = '', OfferSort sort = OfferSort.levelAsc, int page = 1, int limit = 20}) async {
    calls.add((search: search, sort: sort, page: page));
    final words = search.toLowerCase().split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
    final items = all.where((o) {
      final text = '${o.name} ${o.brand?.name ?? ''}'.toLowerCase();
      return words.every(text.contains);
    }).toList();
    if (sort == OfferSort.levelDesc) items.sort((a, b) => b.level.compareTo(a.level));
    return OfferCatalogPage(items: items, page: 1, totalPages: 1, totalCount: items.length, myLevel: 6);
  }

  @override
  Future<void> recordViews(List<String> offerIds) async => viewed.add(offerIds);
}

void main() {
  late _FakeOffers fake;
  setUp(() {
    fake = _FakeOffers();
    OffersService.instance = fake;
  });

  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(home: OffersScreen(trackViews: false)));
    await tester.pumpAndSettle();
  }

  testWidgets('shows every offer with its unlock state and the player level', (tester) async {
    await open(tester);
    expect(find.text('Lv 6'), findsOneWidget);
    expect(find.text('In your rewards ✓'), findsOneWidget);
    expect(find.text('Unlocked ✦'), findsOneWidget);
    expect(find.text('🔒 6 levels to go'), findsOneWidget);
  });

  testWidgets('search goes to the server, matches the brand name and names an empty search', (tester) async {
    await open(tester);
    await tester.enterText(find.byKey(const Key('offers-search')), 'slice CLUB');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(fake.calls.last.search, 'slice CLUB');
    expect(find.text('Pizza slice'), findsOneWidget);
    expect(find.text('Free coffee'), findsNothing);

    await tester.enterText(find.byKey(const Key('offers-search')), 'nothing here');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(find.text('No offers match "nothing here".'), findsOneWidget);

    await tester.tap(find.byKey(const Key('offers-search-clear')));
    await tester.pumpAndSettle();
    expect(fake.calls.last.search, '');
    expect(find.text('Sneaker drop'), findsOneWidget);
  });

  testWidgets('sort and the Unlocked filter combine with the search', (tester) async {
    await open(tester);
    await tester.tap(find.byKey(const Key('offers-sort')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Level: high to low'));
    await tester.pumpAndSettle();
    expect(fake.calls.last.sort, OfferSort.levelDesc);
    expect(find.text('Level: high to low'), findsOneWidget);

    await tester.tap(find.byKey(const Key('offers-filter-unlocked')));
    await tester.pumpAndSettle();
    expect(find.text('Sneaker drop'), findsNothing);

    await tester.enterText(find.byKey(const Key('offers-search')), 'coffee');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(fake.calls.last, (search: 'coffee', sort: OfferSort.levelDesc, page: 1));
    expect(find.text('Free coffee'), findsOneWidget);
    expect(find.text('Pizza slice'), findsNothing);

    await tester.tap(find.byKey(const Key('offers-filter-locked')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('offers-empty')), findsOneWidget);
  });
}
