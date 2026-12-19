import 'package:flutter_test/flutter_test.dart';
import 'package:qless_guichet/l10n.dart';

void main() {
  for (final code in ['fr', 'ar', 'en']) {
    test('textes $code non vides', () {
      final t = AppText.forCode(code);
      for (final s in [
        t.appTitle, t.signIn, t.callNext, t.closeTicket, t.absent, t.closed, t.language, t.feedback,
        t.waiting(2), t.nowServing('C-031'), t.confirmCloseBody('C-031'), t.confirmAbsentBody('C-031'),
      ]) {
        expect(s.trim(), isNotEmpty);
      }
      for (final c in ['no-service', 'no-waiting', 'guichet-closed', 'queue-changed', 'queue-busy',
          'no-current', 'not-called', 'absent-only-called', 'close-current-first']) {
        expect(t.guichetError(c), isNot(t.guichetError('code-inconnu')), reason: '$code $c');
      }
    });
  }

  test('code de langue inconnu : français', () {
    AppSettings.setCode('de');
    expect(AppSettings.locale.value.languageCode, 'fr');
    AppSettings.setCode('ar');
    expect(AppSettings.locale.value.languageCode, 'ar');
  });
}
