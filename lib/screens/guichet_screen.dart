import 'package:flutter/material.dart';

import '../app_colors.dart';
import '../guichet_service.dart';

/// Écran du guichet : ticket en cours de CE guichet, « Appeler le suivant », « Clôturer le ticket ».
class GuichetScreen extends StatefulWidget {
  const GuichetScreen({
    super.key,
    required this.estId,
    required this.estNom,
    required this.guichet,
    required this.serviceNames,
  });

  final String estId;
  final String estNom;
  final Guichet guichet; // services affectés : fixés pendant la session
  final Map<String, String> serviceNames;

  @override
  State<GuichetScreen> createState() => _GuichetScreenState();
}

class _GuichetScreenState extends State<GuichetScreen> {
  final _service = GuichetService();
  late final Stream<Guichet> _guichet = _service.guichet(widget.estId, widget.guichet.id);
  late final Stream<List<QueueTicket>> _tickets =
      _service.tickets(widget.estId, widget.guichet.serviceIds);
  late final Stream<Map<String, Map<String, dynamic>>> _queues = _service.queues(widget.estId);
  bool _busy = false;

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
    } on GuichetException catch (e) {
      _toast(e.message);
    } catch (_) {
      _toast('Erreur de connexion. Réessayez.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _toast(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('${widget.guichet.nom} · ${widget.estNom}',
            style: const TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: StreamBuilder<Guichet>(
            stream: _guichet,
            builder: (context, gSnap) {
              final g = gSnap.data ?? widget.guichet;
              return StreamBuilder<List<QueueTicket>>(
                stream: _tickets,
                builder: (context, snapshot) {
                  if (snapshot.hasError || gSnap.hasError) {
                    return const Center(
                        child: Text('Impossible de charger la file.', style: TextStyle(color: AppColors.danger)));
                  }
                  if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
                  final all = snapshot.data!;
                  final current = all.where((t) => t.id == g.ticketEnCoursId).toList();
                  final waiting = all.where((t) => t.enAttente).toList();
                  final cur = current.isEmpty ? null : current.first;
                  final resume = ServiceQueueSummary.parService(all);

                  return ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 12),
                        decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(18)),
                        child: Column(
                          children: [
                            Text(
                              current.isEmpty ? 'Aucun ticket en cours' : 'Ticket en cours · ${current.first.serviceNom}',
                              style: const TextStyle(color: Colors.white70),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 6),
                            Text(current.isEmpty ? '—' : current.first.label,
                                style: const TextStyle(color: Colors.white, fontSize: 56, fontWeight: FontWeight.w800)),
                            if (cur != null)
                              Text(cur.enService ? 'En service' : 'Appelé · en attente du citoyen',
                                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                            Text('${waiting.length} en attente', style: const TextStyle(color: Colors.white)),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.accent,
                          minimumSize: const Size.fromHeight(60),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                        onPressed: (_busy || waiting.isEmpty || !g.ouvert)
                            ? null
                            : () => _run(() => _service.appelerSuivant(widget.estId, g)),
                        child: _busy
                            ? const SizedBox(height: 22, width: 22, child: CircularProgressIndicator(strokeWidth: 3))
                            : const Text('Appeler le suivant',
                                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                      ),
                      const SizedBox(height: 10),
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.primary,
                          side: const BorderSide(color: AppColors.primary),
                          minimumSize: const Size.fromHeight(52),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                        onPressed: (_busy || g.ticketEnCoursId == null)
                            ? null
                            : () => _run(() => _service.cloturer(widget.estId, g.id)),
                        child: const Text('Clôturer le ticket', style: TextStyle(fontWeight: FontWeight.w700)),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                              icon: const Icon(Icons.how_to_reg),
                              label: const Text('Commencer le service'),
                              onPressed: (_busy || cur == null || !cur.appele)
                                  ? null
                                  : () => _run(() => _service.commencerService(widget.estId, g.id)),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppColors.danger,
                                minimumSize: const Size.fromHeight(48),
                              ),
                              icon: const Icon(Icons.person_off_outlined),
                              label: const Text('Absent'),
                              onPressed: (_busy || cur == null || !cur.appele)
                                  ? null
                                  : () => _run(() => _service.marquerAbsent(widget.estId, g.id)),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        activeThumbColor: AppColors.primary,
                        title: const Text('Guichet ouvert', style: TextStyle(fontWeight: FontWeight.w600)),
                        subtitle: Text(g.ouvert ? 'Vous pouvez appeler des tickets.' : 'Le guichet est fermé.'),
                        value: g.ouvert,
                        onChanged: _busy
                            ? null
                            : (v) => _run(() => v ? _service.ouvrir(widget.estId, g) : _service.fermer(widget.estId, g.id)),
                      ),
                      StreamBuilder<Map<String, Map<String, dynamic>>>(
                        stream: _queues,
                        builder: (context, q) {
                          final queues = q.data ?? const {};
                          return Column(
                            children: [
                              for (final sid in g.serviceIds)
                                SwitchListTile(
                                  contentPadding: EdgeInsets.zero,
                                  activeThumbColor: AppColors.primary,
                                  title: Text('File « ${widget.serviceNames[sid] ?? sid} »',
                                      style: const TextStyle(fontWeight: FontWeight.w600)),
                                  subtitle: Text(
                                      '${queues[sid]?['etat'] == 'fermee' ? 'Fermée aux nouveaux tickets.' : 'Ouverte aux citoyens.'}\n'
                                      '${(resume[sid] ?? const ServiceQueueSummary()).texte}'),
                                  value: queues[sid]?['etat'] != 'fermee',
                                  onChanged: _busy
                                      ? null
                                      : (v) => _run(() => _service.setOuverte(widget.estId, sid, v)),
                                ),
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: 8),
                      const Text('Prochains tickets', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                      const SizedBox(height: 8),
                      if (waiting.isEmpty)
                        const Text('Aucun ticket en attente.', style: TextStyle(color: AppColors.muted)),
                      // Toute la file est affichée : un ticket récent ne doit jamais être masqué
                      // derrière des tickets plus anciens.
                      for (final t in waiting)
                        Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: Row(
                            children: [
                              Text(t.label, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(t.serviceNom,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(color: AppColors.muted)),
                              ),
                            ],
                          ),
                        ),
                    ],
                  );
                },
              );
            },
          ),
        ),
      ),
    );
  }
}
