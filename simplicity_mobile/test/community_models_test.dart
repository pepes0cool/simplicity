import 'package:flutter_test/flutter_test.dart';
import 'package:simplicity_mobile/models/community.dart';

void main() {
  group('CommunityPage parsing', () {
    test('uses explicit pagination fields and has_next from payload', () {
      final page = CommunityPage<int>.fromDataMap(
        {
          'page': '2',
          'page_size': 10,
          'total': 25,
          'total_pages': 3,
          'has_next': true,
        },
        items: const [1, 2, 3],
      );

      expect(page.page, 2);
      expect(page.pageSize, 10);
      expect(page.total, 25);
      expect(page.totalPages, 3);
      expect(page.hasNext, isTrue);
    });

    test('derives safe defaults when payload fields are missing/invalid', () {
      final page = CommunityPage<int>.fromDataMap(
        {'page': 0, 'page_size': 0, 'total': -1, 'total_pages': -2},
        items: const [10, 20],
      );

      expect(page.page, 1);
      expect(page.pageSize, 2);
      expect(page.total, 2);
      expect(page.totalPages, 0);
      expect(page.hasNext, isFalse);
    });
  });

  group('Reaction state mapping', () {
    test('maps nested and scalar reaction payloads', () {
      final state = CommunityReactionState.fromMap({
        'target_type': 'POST',
        'target_id': '12',
        'user_reaction': {'reaction_type': 'LIKE', 'valid': true},
        'like_count': '3',
        'dislike_count': 1,
      });

      expect(state.targetType, 'POST');
      expect(state.targetId, 12);
      expect(state.userReaction, CommunityReaction.like);
      expect(state.likeCount, 3);
      expect(state.dislikeCount, 1);
    });

    test('maps missing reaction to null', () {
      final state = CommunityReactionState.fromMap({
        'target_type': 'COMMENT',
        'target_id': 9,
        'user_reaction': '',
        'like_count': 0,
        'dislike_count': 0,
      });

      expect(state.userReaction, isNull);
    });
  });

  group('Nearby connection status mapping', () {
    NearbyUser buildNearby(String status) {
      return NearbyUser.fromMap({
        'id': 1,
        'first_name': 'A',
        'last_name': 'B',
        'email': 'a@example.com',
        'role': 'USER',
        'connection_status': status,
      });
    }

    test('maps ACTIVE, pending incoming/outgoing, and fallback NONE', () {
      expect(
        buildNearby('ACTIVE').connectionStatus,
        NearbyConnectionStatus.active,
      );
      expect(
        buildNearby('PENDING_OUTGOING').connectionStatus,
        NearbyConnectionStatus.pendingOutgoing,
      );
      expect(
        buildNearby('PENDING_INCOMING').connectionStatus,
        NearbyConnectionStatus.pendingIncoming,
      );
      expect(
        buildNearby('UNKNOWN').connectionStatus,
        NearbyConnectionStatus.none,
      );
      expect(buildNearby('').connectionStatus, NearbyConnectionStatus.none);
    });
  });
}
