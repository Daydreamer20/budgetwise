import 'package:budgetwise/features/notifications/data/notification_payload.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('NotificationPayload', () {
    test('encodes to the documented JSON shape', () {
      const payload = NotificationPayload(
        type: NotificationPayloadType.billReminder,
        id: 'rule-123',
      );
      expect(
        payload.encode(),
        equals('{"type":"billReminder","id":"rule-123"}'),
      );
    });

    test('decode restores an encoded payload', () {
      const payload = NotificationPayload(
        type: NotificationPayloadType.budgetAlert,
        id: 'budget-456',
      );
      expect(NotificationPayload.decode(payload.encode()), equals(payload));
    });

    test('decode returns null for null, garbage, and wrong shapes', () {
      expect(NotificationPayload.decode(null), isNull);
      expect(NotificationPayload.decode('not json'), isNull);
      expect(NotificationPayload.decode('{"type":1,"id":"x"}'), isNull);
      expect(NotificationPayload.decode('{"type":"digest"}'), isNull);
      expect(NotificationPayload.decode('[]'), isNull);
    });

    test('payload type constants match the channel payload types', () {
      expect(NotificationPayloadType.billReminder, equals('billReminder'));
      expect(NotificationPayloadType.budgetAlert, equals('budgetAlert'));
      expect(NotificationPayloadType.digest, equals('digest'));
      expect(
        NotificationPayloadType.recurringPosted,
        equals('recurringPosted'),
      );
    });

    test('value equality', () {
      const a = NotificationPayload(type: 'digest', id: '');
      const b = NotificationPayload(type: 'digest', id: '');
      const c = NotificationPayload(type: 'digest', id: 'other');
      expect(a, equals(b));
      expect(a, isNot(equals(c)));
      expect(a.hashCode, equals(b.hashCode));
    });
  });
}
