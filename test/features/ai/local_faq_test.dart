import 'package:budgetwise/features/ai/domain/local_faq_assistant.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('answerLocalFaq', () {
    test('add-transaction topic', () {
      expect(
        answerLocalFaq('How do I add an expense?'),
        LocalFaqAnswers.addTransaction,
      );
      expect(
        answerLocalFaq('record income from salary'),
        LocalFaqAnswers.addTransaction,
      );
    });

    test('budgets topic', () {
      expect(answerLocalFaq('How do budgets work?'), LocalFaqAnswers.budgets);
    });

    test('bills topic', () {
      expect(answerLocalFaq('set up a recurring bill'), LocalFaqAnswers.bills);
      expect(
        answerLocalFaq('where are my subscriptions?'),
        LocalFaqAnswers.bills,
      );
    });

    test('backup topic wins over generic import/export wording', () {
      expect(
        answerLocalFaq('how do I back up my data?'),
        LocalFaqAnswers.backup,
      );
      expect(
        answerLocalFaq('restore from a backup file'),
        LocalFaqAnswers.backup,
      );
    });

    test('import/export topic', () {
      expect(answerLocalFaq('import a CSV file'), LocalFaqAnswers.importExport);
      expect(
        answerLocalFaq('export my transactions'),
        LocalFaqAnswers.importExport,
      );
    });

    test('privacy topic', () {
      expect(answerLocalFaq('how do I hide amounts?'), LocalFaqAnswers.privacy);
    });

    test('lock topic', () {
      expect(answerLocalFaq('set up the app lock PIN'), LocalFaqAnswers.lock);
      expect(answerLocalFaq('use biometrics to unlock'), LocalFaqAnswers.lock);
    });

    test('reports topic', () {
      expect(
        answerLocalFaq('show me a spending chart'),
        LocalFaqAnswers.reports,
      );
    });

    test('matching is case-insensitive', () {
      expect(answerLocalFaq('HOW DO BUDGETS WORK'), LocalFaqAnswers.budgets);
    });

    test('unknown falls back', () {
      expect(
        answerLocalFaq('what is the meaning of life?'),
        LocalFaqAnswers.unknown,
      );
      expect(answerLocalFaq(''), LocalFaqAnswers.unknown);
      expect(answerLocalFaq('   '), LocalFaqAnswers.unknown);
    });

    test('all answer keys are distinct', () {
      final keys = [
        LocalFaqAnswers.addTransaction,
        LocalFaqAnswers.budgets,
        LocalFaqAnswers.bills,
        LocalFaqAnswers.backup,
        LocalFaqAnswers.importExport,
        LocalFaqAnswers.privacy,
        LocalFaqAnswers.lock,
        LocalFaqAnswers.reports,
        LocalFaqAnswers.unknown,
      ];
      expect(keys.toSet(), hasLength(keys.length));
    });
  });
}
