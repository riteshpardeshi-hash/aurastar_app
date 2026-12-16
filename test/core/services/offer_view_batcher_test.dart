import 'package:flutter_test/flutter_test.dart';
import 'package:aura_app/core/services/offers_service.dart';

// testWidgets runs in fake time, so the batch delay is controlled with tester.pump.
void main() {
  testWidgets('sends what was seen in one request after the delay', (tester) async {
    final sent = <List<String>>[];
    final b = OfferViewBatcher(send: (ids) async => sent.add(ids), delay: const Duration(seconds: 3));
    b.add('o1');
    b.add('o2');
    await tester.pump(const Duration(seconds: 2));
    expect(sent, isEmpty);
    await tester.pump(const Duration(seconds: 1));
    expect(sent, [
      ['o1', 'o2'],
    ]);
  });

  testWidgets('never de-dupes: the same offer seen twice is reported twice', (tester) async {
    final sent = <List<String>>[];
    final b = OfferViewBatcher(send: (ids) async => sent.add(ids));
    b.add('o1');
    b.add('o1');
    b.flush();
    expect(sent, [
      ['o1', 'o1'],
    ]);
  });

  testWidgets('sends at once when the batch reaches the backend limit', (tester) async {
    final sent = <List<String>>[];
    final b = OfferViewBatcher(send: (ids) async => sent.add(ids), maxBatch: 2);
    b.add('a');
    b.add('b');
    expect(sent, [
      ['a', 'b'],
    ]);
    b.add('c');
    b.flush();
    expect(sent.last, ['c']);
  });
}
