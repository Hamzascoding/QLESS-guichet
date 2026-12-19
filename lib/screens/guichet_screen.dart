import 'package:flutter/material.dart';

import '../app_colors.dart';
import '../guichet_service.dart';
import '../l10n.dart';
import 'footer.dart';

/// Écran du guichet : ticket en cours de CE guichet, « Appeler le suivant », « Clôturer le ticket ».
class GuichetScreen extends StatefulWidget {
  const GuichetScreen({
    super.key,
    required this.estId,
    required this.estNom,
    required this.guichet,
  });

  final String estId;
  final String estNom;
  final Guichet guichet; // valeur initiale ; le guichet (services, état) est ensuite suivi en direct

  @override
  State<GuichetScreen> createState() => _GuichetScreenState();
}

class _GuichetScreenState extends State<GuichetScreen> {
  final _service = GuichetService();
  late final Stream<Guichet> _guichet = _service.guichet(widget.estId, widget.guichet.id);
  // Tous les tickets actifs de l'établissement : filtrés ici par les services ACTUELS du guichet.
  late final Stream<List<QueueTicket>> _tickets = _service.tickets(widget.estId);
  late final Stream<Map<String, Map<String, dynamic>>> _queues = _service.queues(widget.estId);
  late final Stream<Map<String, String>> _serviceNames = _service.serviceNames(widget.estId);
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    // Tickets des jours précédents : passés « absent », guichets libérés (voir GuichetService).
    _service.expirerAnciensTickets(widget.estId).catchError((_) {});
  }

  Future<void> _run(Future<void> Function() action) async {
    final t = AppText.of(context);
    setState(() => _busy = true);
    try {
      await action();
    } on GuichetException catch (e) {
      _toast(t.guichetError(e.code));
    } catch (_) {
      _toast(t.connectionError);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _toast(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  /// Confirmation avant une action qui termine le ticket (clôture, absence).
  Future<bool> _confirm(String title, String body) async {
    final t = AppText.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: Text(t.cancel)),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: Text(t.confirm)),
        ],
      ),
    );
    return ok == true;
  }

  @override
  Widget build(BuildContext context) {
    final t = AppText.of(context);
    return Scaffold(
      appBar: AppBar(
        title: StreamBuilder<Guichet>(
          stream: _guichet,
          builder: (context, g) => Text('${(g.data ?? widget.guichet).nom} · ${widget.estNom}',
              style: const TextStyle(fontWeight: FontWeight.w800)),
        ),
      ),
      bottomNavigationBar: const GuichetFooter(),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: StreamBuilder<Map<String, String>>(
            stream: _serviceNames,
            builder: (context, nSnap) {
              final serviceNames = nSnap.data ?? const <String, String>{};
              return StreamBuilder<Guichet>(
                stream: _guichet,
                builder: (context, gSnap) {
                  final g = gSnap.data ?? widget.guichet;
                  return StreamBuilder<List<QueueTicket>>(
                    stream: _tickets,
                    builder: (context, snapshot) {
                      if (snapshot.hasError || gSnap.hasError) {
                        return Center(
                            child: Text(t.errLoadQueue, style: const TextStyle(color: AppColors.danger)));
                      }
                      if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
                      final all = snapshot.data!.where((x) => g.serviceIds.contains(x.serviceId)).toList();
                      final current = all.where((x) => x.id == g.ticketEnCoursId).toList();
                      final waiting = all.where((x) => x.enAttente).toList();
                      final cur = current.isEmpty ? null : current.first;
                      final resume = ServiceQueueSummary.parService(all);
                      return _body(context, t, g, cur, waiting, resume, serviceNames);
                    },
                  );
                },
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _body(
    BuildContext context,
    AppText t,
    Guichet g,
    QueueTicket? cur,
    List<QueueTicket> waiting,
    Map<String, ServiceQueueSummary> resume,
    Map<String, String> serviceNames,
  ) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Semantics(
          liveRegion: true,
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 12),
            decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(18)),
            child: Column(
              children: [
                Text(
                  cur == null ? t.noTicketInProgress : t.ticketInProgress(cur.serviceNom),
                  style: const TextStyle(color: Colors.white),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 6),
                Text(cur == null ? '—' : cur.label,
                    style: const TextStyle(color: Colors.white, fontSize: 56, fontWeight: FontWeight.w800)),
                if (cur != null)
                  Text(cur.enService ? t.inService : t.calledWaiting,
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                Text(t.waiting(waiting.length), style: const TextStyle(color: Colors.white)),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.accentDark,
            minimumSize: const Size.fromHeight(60),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
          onPressed: (_busy || waiting.isEmpty || !g.ouvert)
              ? null
              : () => _run(() => _service.appelerSuivant(widget.estId, g)),
          icon: _busy ? const SizedBox.shrink() : const Icon(Icons.campaign),
          label: _busy
              ? const SizedBox(height: 22, width: 22, child: CircularProgressIndicator(strokeWidth: 3))
              : Text(t.callNext, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.primary,
            side: const BorderSide(color: AppColors.primary),
            minimumSize: const Size.fromHeight(52),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
          icon: const Icon(Icons.check_circle_outline),
          onPressed: (_busy || g.ticketEnCoursId == null)
              ? null
              : () async {
                  if (await _confirm(t.confirmCloseTitle, t.confirmCloseBody(cur?.label ?? '—'))) {
                    await _run(() => _service.cloturer(widget.estId, g.id));
                  }
                },
          label: Text(t.closeTicket, style: const TextStyle(fontWeight: FontWeight.w700)),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                icon: const Icon(Icons.how_to_reg),
                label: Text(t.startService),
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
                label: Text(t.absent),
                onPressed: (_busy || cur == null || !cur.appele)
                    ? null
                    : () async {
                        if (await _confirm(t.confirmAbsentTitle, t.confirmAbsentBody(cur.label))) {
                          await _run(() => _service.marquerAbsent(widget.estId, g.id));
                        }
                      },
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          activeThumbColor: AppColors.primary,
          title: Text(t.guichetOpen, style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: Text(g.ouvert ? t.guichetOpenHint : t.guichetClosedHint),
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
                    title: Text(t.queueTitle(serviceNames[sid] ?? '…'),
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text(
                      '${queues[sid]?['etat'] == 'fermee' ? t.queueClosedToNew : t.queueOpenToCitizens}\n'
                      '${t.waiting(resume[sid]?.enAttente ?? 0)} · '
                      '${resume[sid]?.enCoursLabel == null ? t.noTicketInProgress : t.nowServing(resume[sid]!.enCoursLabel!)}',
                    ),
                    value: queues[sid]?['etat'] != 'fermee',
                    onChanged: _busy ? null : (v) => _run(() => _service.setOuverte(widget.estId, sid, v)),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: 8),
        Text(t.nextTickets, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
        const SizedBox(height: 8),
        if (waiting.isEmpty) Text(t.noWaitingTicket, style: const TextStyle(color: AppColors.muted)),
        // Toute la file est affichée : un ticket récent ne doit jamais être masqué
        // derrière des tickets plus anciens.
        for (final w in waiting)
          Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              children: [
                Text(w.label, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(w.serviceNom,
                      overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.muted)),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
