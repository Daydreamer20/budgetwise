import 'package:budgetwise/features/notifications/data/notification_channels.dart';
import 'package:flutter_test/flutter_test.dart';

/// Pins the stable Android channel ids, payload type strings, and
/// time-sensitivity flags. The channel ids are part of the app's contract
/// with the OS: changing one orphans the user's per-channel settings.
void main() {
  group('NotificationChannelIdX', () {
    test('channel ids are stable', () {
      expect(
        NotificationChannelId.billReminders.channelId,
        equals('budgetwise_bill_reminders'),
      );
      expect(
        NotificationChannelId.budgetAlerts.channelId,
        equals('budgetwise_budget_alerts'),
      );
      expect(
        NotificationChannelId.digest.channelId,
        equals('budgetwise_digest'),
      );
      expect(
        NotificationChannelId.recurringPosted.channelId,
        equals('budgetwise_recurring_posted'),
      );
      expect(
        NotificationChannelId.goalMilestones.channelId,
        equals('budgetwise_goal_milestones'),
      );
      expect(
        NotificationChannelId.autoBackup.channelId,
        equals('budgetwise_auto_backup'),
      );
    });

    test('payload types match the tap handler contract', () {
      expect(NotificationChannelId.billReminders.payloadType, 'billReminder');
      expect(NotificationChannelId.budgetAlerts.payloadType, 'budgetAlert');
      expect(NotificationChannelId.digest.payloadType, 'digest');
      expect(
        NotificationChannelId.recurringPosted.payloadType,
        'recurringPosted',
      );
      expect(NotificationChannelId.goalMilestones.payloadType, 'goalMilestone');
      expect(NotificationChannelId.autoBackup.payloadType, 'autoBackup');
    });

    test('only bill reminders and budget alerts are time-sensitive', () {
      for (final channel in NotificationChannelId.values) {
        expect(
          channel.isTimeSensitive,
          equals(
            channel == NotificationChannelId.billReminders ||
                channel == NotificationChannelId.budgetAlerts,
          ),
          reason: 'channel $channel',
        );
      }
    });

    test('fallback texts are plain English data', () {
      const texts = NotificationChannelTexts.fallback();
      expect(texts.billRemindersName, equals('Bill reminders'));
      expect(texts.digestName, equals('Digest'));
      expect(texts.autoBackupName, equals('Automatic backups'));
    });

    test('nameFor and descriptionFor resolve every channel', () {
      const texts = NotificationChannelTexts.fallback();
      for (final channel in NotificationChannelId.values) {
        expect(texts.nameFor(channel), isNotEmpty, reason: 'name $channel');
        expect(
          texts.descriptionFor(channel),
          isNotEmpty,
          reason: 'description $channel',
        );
      }
      expect(
        texts.nameFor(NotificationChannelId.billReminders),
        equals('Bill reminders'),
      );
      expect(
        texts.descriptionFor(NotificationChannelId.digest),
        equals('Daily or weekly spending summary'),
      );
    });
  });
}
