import 'package:flutter/material.dart';

/// Réglages partagés par tous les écrans : langue (fr / ar / en).
/// Même approche que l'application citoyen (lib/core/l10n.dart). La langue choisie
/// est mémorisée dans users/{uid}.langue.
class AppSettings {
  static const supportedLocales = [Locale('fr'), Locale('ar'), Locale('en')];

  /// Nom de chaque langue, écrit dans cette langue (sélecteur de langue).
  static const languageNames = {'fr': 'Français', 'ar': 'العربية', 'en': 'English'};

  /// Langue affichée. Avant la connexion : langue du téléphone si arabe ou anglais, sinon français.
  static final locale = ValueNotifier<Locale>(const Locale('fr'));

  static void initFromDevice(Locale device) => setCode(device.languageCode);

  /// Applique un code de langue enregistré ; un code inconnu donne le français.
  static void setCode(Object? code) {
    locale.value = Locale(languageNames.containsKey(code) ? code as String : 'fr');
  }
}

/// Textes de l'application guichet. Une classe par langue : le compilateur signale tout texte manquant.
abstract class AppText {
  const AppText();

  static AppText of(BuildContext context) => forCode(Localizations.localeOf(context).languageCode);
  static AppText forCode(String code) => switch (code) {
        'ar' => const _Ar(),
        'en' => const _En(),
        _ => const _Fr(),
      };

  // Connexion
  String get appTitle;
  String get loginSubtitle;
  String get email;
  String get password;
  String get signIn;
  String get signOut;
  String get errGeneric;
  String authMessage(String code);
  String get notAgentAccount;
  String get errLoadProfile;

  // Choix du guichet
  String get chooseGuichet;
  String get establishment;
  String get guichet;
  String get establishmentNotFound;
  String get errLoadEstablishment;
  String get errDetectGuichets;
  String get errOpenGuichet;
  String get errLoadGuichets;
  String get noGuichetHere;
  String get openGuichet;
  String get dashboard;

  // États et files
  String get closed;
  String waiting(int n);
  String nowServing(String label);
  String get noTicketInProgress;
  String minutes(int n);

  // Tableau de bord
  String dashboardTitle(String est);
  String get errLoadDashboard;
  String get kpiWaiting;
  String get kpiAverageWait;
  String get kpiOpenGuichets;
  String get queuesByService;
  String get queueOpen;
  String get queueClosed;
  String get guichets;
  String get noGuichet;

  // Écran du guichet
  String get errLoadQueue;
  String ticketInProgress(String service);
  String get inService;
  String get calledWaiting;
  String get callNext;
  String get closeTicket;
  String get startService;
  String get absent;
  String get guichetOpen;
  String get guichetOpenHint;
  String get guichetClosedHint;
  String queueTitle(String service);
  String get queueClosedToNew;
  String get queueOpenToCitizens;
  String get nextTickets;
  String get noWaitingTicket;
  String get connectionError;
  String get confirmCloseTitle;
  String confirmCloseBody(String label);
  String get confirmAbsentTitle;
  String confirmAbsentBody(String label);
  String get cancel;
  String get confirm;

  /// Message d'une GuichetException (son code).
  String guichetError(String code);

  // Pied de page : langue et avis
  String get language;
  String get feedback;
  String get feedbackHint;
  String get send;
  String get feedbackThanks;
}

class _Fr extends AppText {
  const _Fr();

  @override String get appTitle => 'QLESS · Guichet';
  @override String get loginSubtitle => 'Connectez-vous avec votre compte guichet.';
  @override String get email => 'E-mail';
  @override String get password => 'Mot de passe';
  @override String get signIn => 'Se connecter';
  @override String get signOut => 'Se déconnecter';
  @override String get errGeneric => 'Une erreur est survenue. Réessayez.';
  @override
  String authMessage(String code) => switch (code) {
        'invalid-credential' || 'wrong-password' || 'user-not-found' => 'E-mail ou mot de passe incorrect.',
        'invalid-email' => 'Adresse e-mail invalide.',
        'network-request-failed' => 'Pas de connexion internet. Réessayez.',
        'too-many-requests' => 'Trop de tentatives. Patientez un instant.',
        _ => 'Une erreur est survenue ($code).',
      };
  @override String get notAgentAccount => 'Ce compte n\'est pas un compte guichet.';
  @override String get errLoadProfile => 'Impossible de charger votre profil.';

  @override String get chooseGuichet => 'Choisissez votre guichet.';
  @override String get establishment => 'Établissement';
  @override String get guichet => 'Guichet';
  @override String get establishmentNotFound => 'Établissement introuvable. Contactez votre responsable.';
  @override String get errLoadEstablishment => 'Impossible de charger votre établissement.';
  @override String get errDetectGuichets => 'Impossible de détecter les guichets.';
  @override String get errOpenGuichet => 'Impossible d\'ouvrir le guichet. Réessayez.';
  @override String get errLoadGuichets => 'Impossible de charger les guichets.';
  @override String get noGuichetHere => 'Aucun guichet pour cet établissement.';
  @override String get openGuichet => 'Ouvrir le guichet';
  @override String get dashboard => 'Tableau de bord';

  @override String get closed => 'Fermé';
  @override String waiting(int n) => '$n en attente';
  @override String nowServing(String label) => 'En cours : $label';
  @override String get noTicketInProgress => 'Aucun ticket en cours';
  @override String minutes(int n) => '~$n min';

  @override String dashboardTitle(String est) => 'Tableau de bord · $est';
  @override String get errLoadDashboard => 'Impossible de charger le tableau de bord.';
  @override String get kpiWaiting => 'en attente';
  @override String get kpiAverageWait => 'attente moyenne';
  @override String get kpiOpenGuichets => 'guichets ouverts';
  @override String get queuesByService => 'Files par service';
  @override String get queueOpen => 'File ouverte';
  @override String get queueClosed => 'File fermée';
  @override String get guichets => 'Guichets';
  @override String get noGuichet => 'Aucun guichet.';

  @override String get errLoadQueue => 'Impossible de charger la file.';
  @override String ticketInProgress(String service) => 'Ticket en cours · $service';
  @override String get inService => 'En service';
  @override String get calledWaiting => 'Appelé · en attente du citoyen';
  @override String get callNext => 'Appeler le suivant';
  @override String get closeTicket => 'Clôturer le ticket';
  @override String get startService => 'Commencer le service';
  @override String get absent => 'Absent';
  @override String get guichetOpen => 'Guichet ouvert';
  @override String get guichetOpenHint => 'Vous pouvez appeler des tickets.';
  @override String get guichetClosedHint => 'Le guichet est fermé.';
  @override String queueTitle(String service) => 'File « $service »';
  @override String get queueClosedToNew => 'Fermée aux nouveaux tickets.';
  @override String get queueOpenToCitizens => 'Ouverte aux citoyens.';
  @override String get nextTickets => 'Prochains tickets';
  @override String get noWaitingTicket => 'Aucun ticket en attente.';
  @override String get connectionError => 'Erreur de connexion. Réessayez.';
  @override String get confirmCloseTitle => 'Clôturer le ticket ?';
  @override String confirmCloseBody(String label) => 'Le ticket $label sera marqué terminé.';
  @override String get confirmAbsentTitle => 'Marquer absent ?';
  @override String confirmAbsentBody(String label) => 'Le citoyen du ticket $label ne s\'est pas présenté. Le ticket sera marqué absent.';
  @override String get cancel => 'Annuler';
  @override String get confirm => 'Confirmer';

  @override
  String guichetError(String code) => switch (code) {
        'no-service' => 'Aucun service affecté à ce guichet.',
        'no-waiting' => 'Aucun ticket en attente.',
        'guichet-closed' => 'Ce guichet est fermé.',
        'queue-changed' => 'La file vient de changer. Réessayez.',
        'queue-busy' => 'La file change trop vite. Réessayez.',
        'no-current' => 'Aucun ticket en cours.',
        'not-called' => 'Ce ticket n\'est plus à l\'état « appelé ».',
        'absent-only-called' => 'Seul un ticket appelé peut être marqué absent.',
        'close-current-first' => 'Clôturez d\'abord le ticket en cours.',
        _ => 'Une erreur est survenue.',
      };

  @override String get language => 'Langue';
  @override String get feedback => 'Donner votre avis';
  @override String get feedbackHint => 'Votre message…';
  @override String get send => 'Envoyer';
  @override String get feedbackThanks => 'Merci pour votre avis !';
}

class _Ar extends AppText {
  const _Ar();

  @override String get appTitle => 'QLESS · الشباك';
  @override String get loginSubtitle => 'سجّل الدخول بحساب الشباك.';
  @override String get email => 'البريد الإلكتروني';
  @override String get password => 'كلمة المرور';
  @override String get signIn => 'تسجيل الدخول';
  @override String get signOut => 'تسجيل الخروج';
  @override String get errGeneric => 'حدث خطأ. حاول مرة أخرى.';
  @override
  String authMessage(String code) => switch (code) {
        'invalid-credential' || 'wrong-password' || 'user-not-found' => 'البريد الإلكتروني أو كلمة المرور غير صحيحة.',
        'invalid-email' => 'عنوان البريد الإلكتروني غير صالح.',
        'network-request-failed' => 'لا يوجد اتصال بالإنترنت. حاول مرة أخرى.',
        'too-many-requests' => 'محاولات كثيرة. انتظر قليلًا.',
        _ => 'حدث خطأ ($code).',
      };
  @override String get notAgentAccount => 'هذا الحساب ليس حساب شباك.';
  @override String get errLoadProfile => 'تعذّر تحميل ملفك.';

  @override String get chooseGuichet => 'اختر شباكك.';
  @override String get establishment => 'المؤسسة';
  @override String get guichet => 'الشباك';
  @override String get establishmentNotFound => 'المؤسسة غير موجودة. اتصل بمسؤولك.';
  @override String get errLoadEstablishment => 'تعذّر تحميل مؤسستك.';
  @override String get errDetectGuichets => 'تعذّر العثور على الشبابيك.';
  @override String get errOpenGuichet => 'تعذّر فتح الشباك. حاول مرة أخرى.';
  @override String get errLoadGuichets => 'تعذّر تحميل الشبابيك.';
  @override String get noGuichetHere => 'لا يوجد شباك لهذه المؤسسة.';
  @override String get openGuichet => 'فتح الشباك';
  @override String get dashboard => 'لوحة المتابعة';

  @override String get closed => 'مغلق';
  @override String waiting(int n) => '$n في الانتظار';
  @override String nowServing(String label) => 'الرقم الحالي: $label';
  @override String get noTicketInProgress => 'لا توجد تذكرة حالية';
  @override String minutes(int n) => '~$n د';

  @override String dashboardTitle(String est) => 'لوحة المتابعة · $est';
  @override String get errLoadDashboard => 'تعذّر تحميل لوحة المتابعة.';
  @override String get kpiWaiting => 'في الانتظار';
  @override String get kpiAverageWait => 'متوسط الانتظار';
  @override String get kpiOpenGuichets => 'شبابيك مفتوحة';
  @override String get queuesByService => 'الطوابير حسب الخدمة';
  @override String get queueOpen => 'الطابور مفتوح';
  @override String get queueClosed => 'الطابور مغلق';
  @override String get guichets => 'الشبابيك';
  @override String get noGuichet => 'لا يوجد شباك.';

  @override String get errLoadQueue => 'تعذّر تحميل الطابور.';
  @override String ticketInProgress(String service) => 'التذكرة الحالية · $service';
  @override String get inService => 'قيد الخدمة';
  @override String get calledWaiting => 'تم النداء · في انتظار المواطن';
  @override String get callNext => 'نداء التالي';
  @override String get closeTicket => 'إنهاء التذكرة';
  @override String get startService => 'بدء الخدمة';
  @override String get absent => 'غائب';
  @override String get guichetOpen => 'الشباك مفتوح';
  @override String get guichetOpenHint => 'يمكنك نداء التذاكر.';
  @override String get guichetClosedHint => 'الشباك مغلق.';
  @override String queueTitle(String service) => 'طابور « $service »';
  @override String get queueClosedToNew => 'مغلق أمام التذاكر الجديدة.';
  @override String get queueOpenToCitizens => 'مفتوح للمواطنين.';
  @override String get nextTickets => 'التذاكر القادمة';
  @override String get noWaitingTicket => 'لا توجد تذاكر في الانتظار.';
  @override String get connectionError => 'خطأ في الاتصال. حاول مرة أخرى.';
  @override String get confirmCloseTitle => 'إنهاء التذكرة؟';
  @override String confirmCloseBody(String label) => 'سيتم وضع علامة «منتهية» على التذكرة $label.';
  @override String get confirmAbsentTitle => 'تسجيل غياب؟';
  @override String confirmAbsentBody(String label) => 'لم يحضر صاحب التذكرة $label. سيتم تسجيلها غائبة.';
  @override String get cancel => 'إلغاء';
  @override String get confirm => 'تأكيد';

  @override
  String guichetError(String code) => switch (code) {
        'no-service' => 'لا توجد خدمة مخصّصة لهذا الشباك.',
        'no-waiting' => 'لا توجد تذاكر في الانتظار.',
        'guichet-closed' => 'هذا الشباك مغلق.',
        'queue-changed' => 'تغيّر الطابور للتو. حاول مرة أخرى.',
        'queue-busy' => 'الطابور يتغيّر بسرعة. حاول مرة أخرى.',
        'no-current' => 'لا توجد تذكرة حالية.',
        'not-called' => 'لم تعد هذه التذكرة في حالة «تم النداء».',
        'absent-only-called' => 'لا يمكن تسجيل الغياب إلا لتذكرة تم نداؤها.',
        'close-current-first' => 'أنهِ التذكرة الحالية أولًا.',
        _ => 'حدث خطأ.',
      };

  @override String get language => 'اللغة';
  @override String get feedback => 'أرسل ملاحظاتك';
  @override String get feedbackHint => 'رسالتك…';
  @override String get send => 'إرسال';
  @override String get feedbackThanks => 'شكرًا على ملاحظاتك!';
}

class _En extends AppText {
  const _En();

  @override String get appTitle => 'QLESS · Counter';
  @override String get loginSubtitle => 'Sign in with your counter account.';
  @override String get email => 'Email';
  @override String get password => 'Password';
  @override String get signIn => 'Sign in';
  @override String get signOut => 'Sign out';
  @override String get errGeneric => 'Something went wrong. Try again.';
  @override
  String authMessage(String code) => switch (code) {
        'invalid-credential' || 'wrong-password' || 'user-not-found' => 'Incorrect email or password.',
        'invalid-email' => 'Invalid email address.',
        'network-request-failed' => 'No internet connection. Try again.',
        'too-many-requests' => 'Too many attempts. Please wait a moment.',
        _ => 'Something went wrong ($code).',
      };
  @override String get notAgentAccount => 'This account is not a counter account.';
  @override String get errLoadProfile => 'Could not load your profile.';

  @override String get chooseGuichet => 'Choose your counter.';
  @override String get establishment => 'Establishment';
  @override String get guichet => 'Counter';
  @override String get establishmentNotFound => 'Establishment not found. Contact your manager.';
  @override String get errLoadEstablishment => 'Could not load your establishment.';
  @override String get errDetectGuichets => 'Could not find the counters.';
  @override String get errOpenGuichet => 'Could not open the counter. Try again.';
  @override String get errLoadGuichets => 'Could not load the counters.';
  @override String get noGuichetHere => 'No counter for this establishment.';
  @override String get openGuichet => 'Open the counter';
  @override String get dashboard => 'Dashboard';

  @override String get closed => 'Closed';
  @override String waiting(int n) => '$n waiting';
  @override String nowServing(String label) => 'Now serving: $label';
  @override String get noTicketInProgress => 'No ticket in progress';
  @override String minutes(int n) => '~$n min';

  @override String dashboardTitle(String est) => 'Dashboard · $est';
  @override String get errLoadDashboard => 'Could not load the dashboard.';
  @override String get kpiWaiting => 'waiting';
  @override String get kpiAverageWait => 'average wait';
  @override String get kpiOpenGuichets => 'counters open';
  @override String get queuesByService => 'Queues by service';
  @override String get queueOpen => 'Queue open';
  @override String get queueClosed => 'Queue closed';
  @override String get guichets => 'Counters';
  @override String get noGuichet => 'No counter.';

  @override String get errLoadQueue => 'Could not load the queue.';
  @override String ticketInProgress(String service) => 'Current ticket · $service';
  @override String get inService => 'Being served';
  @override String get calledWaiting => 'Called · waiting for the citizen';
  @override String get callNext => 'Call next';
  @override String get closeTicket => 'Close the ticket';
  @override String get startService => 'Start service';
  @override String get absent => 'Absent';
  @override String get guichetOpen => 'Counter open';
  @override String get guichetOpenHint => 'You can call tickets.';
  @override String get guichetClosedHint => 'The counter is closed.';
  @override String queueTitle(String service) => '“$service” queue';
  @override String get queueClosedToNew => 'Closed to new tickets.';
  @override String get queueOpenToCitizens => 'Open to citizens.';
  @override String get nextTickets => 'Next tickets';
  @override String get noWaitingTicket => 'No ticket waiting.';
  @override String get connectionError => 'Connection error. Try again.';
  @override String get confirmCloseTitle => 'Close the ticket?';
  @override String confirmCloseBody(String label) => 'Ticket $label will be marked done.';
  @override String get confirmAbsentTitle => 'Mark as absent?';
  @override String confirmAbsentBody(String label) => 'The citizen with ticket $label did not show up. The ticket will be marked absent.';
  @override String get cancel => 'Cancel';
  @override String get confirm => 'Confirm';

  @override
  String guichetError(String code) => switch (code) {
        'no-service' => 'No service is assigned to this counter.',
        'no-waiting' => 'No ticket waiting.',
        'guichet-closed' => 'This counter is closed.',
        'queue-changed' => 'The queue just changed. Try again.',
        'queue-busy' => 'The queue is changing too fast. Try again.',
        'no-current' => 'No ticket in progress.',
        'not-called' => 'This ticket is no longer “called”.',
        'absent-only-called' => 'Only a called ticket can be marked absent.',
        'close-current-first' => 'Close the current ticket first.',
        _ => 'Something went wrong.',
      };

  @override String get language => 'Language';
  @override String get feedback => 'Give feedback';
  @override String get feedbackHint => 'Your message…';
  @override String get send => 'Send';
  @override String get feedbackThanks => 'Thanks for your feedback!';
}
