// AI contest gallery and the public "Most Liked" vote (backend ADR 183, decision 5).
// After a contest's deadline its ads go on a gallery for a few days and every signed-in player
// gets one vote per contest (changeable); creators can't vote for their own ad.
import 'package:flutter/foundation.dart';

import 'api_client.dart';

class AiVotesException implements Exception {
  final int statusCode;
  final String message;
  const AiVotesException(this.statusCode, this.message);
  @override
  String toString() => message;
}

class VotingContest {
  final String id;
  final String title;
  final String brandName;
  final DateTime? closesAt;
  final int entries;
  final bool voted;
  const VotingContest({
    required this.id,
    required this.title,
    this.brandName = '',
    this.closesAt,
    this.entries = 0,
    this.voted = false,
  });
  factory VotingContest.fromJson(Map j) => VotingContest(
        id: '${j['id'] ?? ''}',
        title: '${j['title'] ?? ''}',
        brandName: '${j['brandName'] ?? ''}',
        closesAt: DateTime.tryParse('${j['closesAt'] ?? ''}'),
        entries: (j['entries'] as num?)?.toInt() ?? 0,
        voted: j['voted'] == true,
      );
}

class GalleryEntry {
  final String participationId;
  final String creatorName;
  final String? creatorAvatarUrl;
  final String? videoUrl;
  final int votes;
  final bool isMine;
  const GalleryEntry({
    required this.participationId,
    this.creatorName = '',
    this.creatorAvatarUrl,
    this.videoUrl,
    this.votes = 0,
    this.isMine = false,
  });
  factory GalleryEntry.fromJson(Map j) {
    final c = j['creator'] is Map ? j['creator'] as Map : const {};
    return GalleryEntry(
      participationId: '${j['participationId'] ?? ''}',
      creatorName: '${c['name'] ?? ''}',
      creatorAvatarUrl: c['avatarUrl'] as String?,
      videoUrl: j['videoUrl'] as String?,
      votes: (j['votes'] as num?)?.toInt() ?? 0,
      isMine: j['isMine'] == true,
    );
  }
}

class Gallery {
  final String title;
  final bool open;
  final bool closed;
  final DateTime? closesAt;
  final String? myVote;
  final String? mostLikedId;
  final String? leadingId;
  final List<GalleryEntry> entries;
  const Gallery({
    required this.title,
    required this.entries,
    this.open = false,
    this.closed = false,
    this.closesAt,
    this.myVote,
    this.mostLikedId,
    this.leadingId,
  });
  factory Gallery.fromJson(Map j) {
    final v = j['voting'] is Map ? j['voting'] as Map : const {};
    final c = j['campaign'] is Map ? j['campaign'] as Map : const {};
    String? str(dynamic x) => x == null || '$x'.isEmpty ? null : '$x';
    return Gallery(
      title: '${c['title'] ?? ''}',
      open: v['open'] == true,
      closed: v['closed'] == true,
      closesAt: DateTime.tryParse('${v['closesAt'] ?? ''}'),
      myVote: str(j['myVote']),
      mostLikedId: str(j['mostLikedId']),
      leadingId: str(j['leadingId']),
      entries: [for (final e in (j['responses'] as List? ?? const [])) if (e is Map) GalleryEntry.fromJson(e)],
    );
  }
}

class AiVotesService {
  static AiVotesService _instance = AiVotesService._();
  factory AiVotesService() => _instance;
  AiVotesService._();

  @visibleForTesting
  static set instance(AiVotesService s) => _instance = s;

  @protected
  AiVotesService.forTesting();

  final _client = ApiClient();

  Future<dynamic> _call(String method, String path, {Map<String, dynamic>? body}) async {
    final res = await _client.send(method, path, body: body);
    if (!res.ok) throw AiVotesException(res.statusCode, res.message);
    return res.data;
  }

  /// Contests whose vote is open now; empty on any failure (Home hides the row).
  Future<List<VotingContest>> votingContests() async {
    try {
      final d = await _call('GET', '/ai-contests/voting');
      return [for (final c in ((d as Map)['contests'] as List? ?? const [])) if (c is Map) VotingContest.fromJson(c)];
    } catch (_) {
      return const [];
    }
  }

  Future<Gallery> gallery(String contestId, {String sort = 'votes'}) async =>
      Gallery.fromJson(await _call('GET', '/ai-contests/$contestId/gallery?sort=$sort&limit=50') as Map);

  Future<void> vote(String contestId, String participationId) =>
      _call('POST', '/ai-contests/$contestId/vote', body: {'participationId': participationId});

  Future<void> unvote(String contestId) => _call('DELETE', '/ai-contests/$contestId/vote');
}
