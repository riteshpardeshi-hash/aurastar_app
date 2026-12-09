import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aura_app/features/arcade/retro/mini_screens.dart';
import 'package:aura_app/features/arcade/retro/pixel_font.dart';
import 'package:aura_app/features/arcade/retro/retro_widgets.dart';
import 'package:aura_app/features/arcade/screens/arcade_screen.dart';
import 'package:aura_app/features/arcade/services/arcade_progress_service.dart';
import 'package:aura_app/features/arcade/widgets/game_card.dart';

String _day(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

void main() {
  group('daily quests', () {
    test('a first score counts as a new game, not a beaten best', () {
      final p = const ArcadeProgress().withScore('dot-count', 40);
      expect(p.firstPlaysToday, ['dot-count']);
      expect(p.beatBestToday, isFalse);
      final quests = arcadeQuestsFor(p);
      expect(quests.map((q) => q.done), [true, false, false, true]);
      expect(quests[1].label, 'Play 3 games 1/3');
    });

    test('beating an earlier best ticks "beat one of your bests", a worse run does not', () {
      final start = ArcadeProgress(bestScores: const {'glow-hunt': 50}, lastPlayedDate: _day(DateTime(2020)));
      expect(start.withScore('glow-hunt', 45).beatBestToday, isFalse);
      final better = start.withScore('glow-hunt', 45).withScore('glow-hunt', 70);
      expect(better.beatBestToday, isTrue);
      expect(better.firstPlaysToday, isEmpty);
    });

    test('three games and a beaten best and a new game: all four, and they survive a save', () {
      var p = const ArcadeProgress(bestScores: {'glow-hunt': 50});
      p = p.withScore('glow-hunt', 60).withScore('unscramble', 30).withScore('odd-shade', 20);
      expect(arcadeQuestsFor(p).every((q) => q.done), isTrue);
      final back = ArcadeProgress.fromJson(p.toJson());
      expect(back.beatBestToday, isTrue);
      expect(back.firstPlaysToday, ['unscramble', 'odd-shade']);
    });

    test('a new day starts with no quests done', () {
      final old = ArcadeProgress(
        lastPlayedDate: _day(DateTime.now().subtract(const Duration(days: 1))),
        completedToday: const ['dot-count'],
        beatBestToday: true,
        firstPlaysToday: const ['dot-count'],
      ).normalized();
      expect(arcadeQuestsFor(old).any((q) => q.done), isFalse);
    });

    test('the streak shows 0 once a day was missed', () {
      final yesterday = _day(DateTime.now().subtract(const Duration(days: 1)));
      final twoDaysAgo = _day(DateTime.now().subtract(const Duration(days: 2)));
      expect(ArcadeProgress(streak: 4, lastPlayedDate: yesterday).currentStreak, 4);
      expect(ArcadeProgress(streak: 4, lastPlayedDate: twoDaysAgo).currentStreak, 0);
    });
  });

  group('arcade list', () {
    test('the daily pick is the same all day and changes between days', () {
      final a = arcadeGamesFor();
      final morning = ArcadeScreenPick.of(a, DateTime(2026, 12, 9, 8));
      expect(ArcadeScreenPick.of(a, DateTime(2026, 12, 9, 23)), morning);
      final week = {for (var d = 1; d <= 7; d++) ArcadeScreenPick.of(a, DateTime(2026, 12, d))};
      expect(week.length, greaterThan(1));
    });

    test('"New" shows for three weeks after a game was added, until it has a score', () {
      expect(isNewArcadeGame('dot-count', 0, now: DateTime(2026, 12, 9)), isTrue);
      expect(isNewArcadeGame('dot-count', 12, now: DateTime(2026, 12, 9)), isFalse);
      expect(isNewArcadeGame('dot-count', 0, now: DateTime(2027, 1, 5)), isFalse);
      expect(isNewArcadeGame('aura-flash-tap', 0, now: DateTime(2026, 12, 9)), isFalse);
    });

    test('every cabinet name fits its band at pixel size', () {
      for (final g in kArcadeGames) {
        expect(pixelTextWidth(GameCard.bandName(g)) * 2, lessThanOrEqualTo(150), reason: g.id);
      }
    });
  });

  test('every game\'s pixel screen and the quest road draw over a few seconds without errors', () {
    final time = ValueNotifier<double>(0);
    for (final g in kArcadeGames) {
      final painter = GameScreenPainter(gameId: g.id, accent: GameCard.accentOf(g), time: time);
      for (var t = 0.0; t < 6; t += .37) {
        time.value = t;
        final rec = ui.PictureRecorder();
        painter.paint(Canvas(rec), const Size(128, 80));
        rec.endRecording();
      }
    }
    for (var done = 0; done <= 4; done++) {
      final rec = ui.PictureRecorder();
      QuestRoadPainter(hero: done - .5, done: done, time: time).paint(Canvas(rec), const Size(288, 90));
      rec.endRecording();
    }
  });
}
