import 'package:budgetwise/features/notifications/data/notification_payload.dart';
import 'package:budgetwise/features/notifications/data/notification_tap_handler.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('routeForPayload', () {
    test('a null payload opens the dashboard', () {
      expect(routeForPayload(null), '/');
    });

    test('a bill reminder opens the upcoming-bills screen', () {
      const payload = NotificationPayload(
        type: NotificationPayloadType.billReminder,
        id: 'rule-id-123',
      );
      expect(routeForPayload(payload), '/bills');
    });

    test('a budget alert opens that budget\u2019s detail screen', () {
      const payload = NotificationPayload(
        type: NotificationPayloadType.budgetAlert,
        id: 'budget-id-456',
      );
      expect(routeForPayload(payload), '/budgets/budget-id-456');
    });

    test('a goal milestone opens that goal\u2019s detail screen', () {
      const payload = NotificationPayload(
        type: NotificationPayloadType.goalMilestone,
        id: 'goal-id-789',
      );
      expect(routeForPayload(payload), '/goals/goal-id-789');
    });

    test('a digest opens the dashboard', () {
      const payload = NotificationPayload(
        type: NotificationPayloadType.digest,
        id: '',
      );
      expect(routeForPayload(payload), '/');
    });

    test(
      'a recurring-posted batch notice (date id) opens the transactions list',
      () {
        const payload = NotificationPayload(
          type: NotificationPayloadType.recurringPosted,
          id: '2026-10-01',
        );
        expect(routeForPayload(payload), '/transactions');
      },
    );

    test('an ask-first summary (rule id) opens the upcoming-bills screen', () {
      const payload = NotificationPayload(
        type: NotificationPayloadType.recurringPosted,
        id: '9f3a2b1c-4d5e-4f6a-8b7c-1a2b3c4d5e6f',
      );
      expect(routeForPayload(payload), '/bills');
    });

    test('an unknown payload type opens the dashboard', () {
      const payload = NotificationPayload(
        type: 'someFutureType',
        id: 'whatever',
      );
      expect(routeForPayload(payload), '/');
    });

    test('a garbage payload decodes to null and opens the dashboard', () {
      expect(routeForPayload(NotificationPayload.decode('not-json{{{')), '/');
      expect(routeForPayload(NotificationPayload.decode(null)), '/');
    });

    test('encode/decode round-trips through the tap mapping', () {
      final payload = const NotificationPayload(
        type: NotificationPayloadType.budgetAlert,
        id: 'budget-abc',
      ).encode();
      expect(
        routeForPayload(NotificationPayload.decode(payload)),
        '/budgets/budget-abc',
      );
    });
  });
}
