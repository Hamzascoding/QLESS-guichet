import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../app_colors.dart';
import '../auth_service.dart';
import '../guichet_service.dart';
import '../l10n.dart';

/// Petit pied de page commun : changer de langue et donner son avis (agent connecté).
class GuichetFooter extends StatelessWidget {
  const GuichetFooter({super.key});

  Future<void> _pickLanguage(BuildContext context) async {
    final t = AppText.of(context);
    final current = Localizations.localeOf(context).languageCode;
    final code = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(t.language, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
            for (final e in AppSettings.languageNames.entries)
              ListTile(
                title: Text(e.value),
                trailing: e.key == current ? const Icon(Icons.check, color: AppColors.primary) : null,
                onTap: () => Navigator.pop(context, e.key),
              ),
          ],
        ),
      ),
    );
    if (code == null) return;
    if (FirebaseAuth.instance.currentUser == null) {
      AppSettings.setCode(code);
    } else {
      // Mémorisée dans le profil ; si l'écriture échoue, la langue change quand même ici.
      await AuthService().setLanguage(code).catchError((_) => AppSettings.setCode(code));
    }
  }

  Future<void> _feedback(BuildContext context) async {
    final t = AppText.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final controller = TextEditingController();
    final message = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(t.feedback),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLines: 4,
          maxLength: 2000,
          decoration: InputDecoration(hintText: t.feedbackHint, border: const OutlineInputBorder()),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(t.cancel)),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, controller.text),
            child: Text(t.send),
          ),
        ],
      ),
    );
    controller.dispose();
    if (message == null || message.trim().isEmpty) return;
    try {
      await GuichetService().envoyerAvis(message, AppSettings.locale.value.languageCode);
      messenger.showSnackBar(SnackBar(content: Text(t.feedbackThanks)));
    } catch (_) {
      messenger.showSnackBar(SnackBar(content: Text(t.connectionError)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppText.of(context);
    final signedIn = FirebaseAuth.instance.currentUser != null;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            IconButton(
              tooltip: t.language,
              iconSize: 20,
              color: AppColors.muted,
              icon: const Icon(Icons.translate),
              onPressed: () => _pickLanguage(context),
            ),
            if (signedIn)
              IconButton(
                tooltip: t.feedback,
                iconSize: 20,
                color: AppColors.muted,
                icon: const Icon(Icons.feedback_outlined),
                onPressed: () => _feedback(context),
              ),
          ],
        ),
      ),
    );
  }
}
