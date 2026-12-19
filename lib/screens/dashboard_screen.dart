import 'package:flutter/material.dart';

import '../app_colors.dart';
import '../guichet_service.dart';
import '../l10n.dart';
import 'footer.dart';

/// Tableau de bord de l'établissement, en direct :
/// personnes en attente, attente moyenne, guichets ouverts, état de chaque file et de chaque guichet.
class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key, required this.estId, required this.estNom});

  final String estId;
  final String estNom;

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final _service = GuichetService();
  // Services, files, guichets et tickets suivis en direct.
  late final Stream<Map<String, (String, int)>> _services = _service.services(widget.estId);
  late final Stream<Map<String, Map<String, dynamic>>> _queues = _service.queues(widget.estId);
  late final Stream<List<Guichet>> _guichets = _service.guichets(widget.estId);
  late final Stream<List<QueueTicket>> _tickets = _service.tickets(widget.estId);

  @override
  void initState() {
    super.initState();
    // Tickets des jours précédents : passés « absent », guichets libérés.
    _service.expirerAnciensTickets(widget.estId).catchError((_) {});
  }

  @override
  Widget build(BuildContext context) {
    final t = AppText.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(t.dashboardTitle(widget.estNom))),
      bottomNavigationBar: const GuichetFooter(),
      body: StreamBuilder<Map<String, (String, int)>>(
        stream: _services,
        builder: (context, sSnap) {
          if (sSnap.hasError) return const _Error();
          if (!sSnap.hasData) return const Center(child: CircularProgressIndicator());
          final services = sSnap.data!;
          return StreamBuilder<Map<String, Map<String, dynamic>>>(
            stream: _queues,
            builder: (context, qSnap) => StreamBuilder<List<Guichet>>(
              stream: _guichets,
              builder: (context, gSnap) => StreamBuilder<List<QueueTicket>>(
                stream: _tickets,
                builder: (context, tSnap) {
                  if (qSnap.hasError || gSnap.hasError || tSnap.hasError) return const _Error();
                  if (!qSnap.hasData || !gSnap.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  return _body(t, services, qSnap.data!, gSnap.data!, tSnap.data ?? const []);
                },
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _body(
    AppText t,
    Map<String, (String, int)> services,
    Map<String, Map<String, dynamic>> queues,
    List<Guichet> guichets,
    List<QueueTicket> tickets,
  ) {
    // Par service : personnes en attente et ticket en cours, lus dans les tickets réels
    // (même source que l'écran du guichet), et attente estimée (même règle que l'application citoyen).
    final resume = ServiceQueueSummary.parService(tickets);
    final rows = [
      for (final e in services.entries)
        (
          nom: e.value.$1,
          enFile: resume[e.key]?.enAttente ?? 0,
          enCours: resume[e.key]?.enCoursLabel,
          tempsMoyen: e.value.$2,
          ouverte: queues[e.key]?['etat'] != 'fermee',
        ),
    ]..sort((a, b) => b.enFile.compareTo(a.enFile));
    final totalAttente = rows.fold<int>(0, (s, r) => s + r.enFile);
    final avecFile = rows.where((r) => r.enFile > 0).toList();
    final attenteMoyenne = avecFile.isEmpty
        ? 0
        : (avecFile.fold<int>(0, (s, r) => s + r.enFile * r.tempsMoyen) / avecFile.length).round();
    final ouverts = guichets.where((g) => g.ouvert).length;
    final labels = {for (final t in tickets) t.id: t};

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            Expanded(child: _Kpi(value: '$totalAttente', label: t.kpiWaiting)),
            const SizedBox(width: 10),
            Expanded(child: _Kpi(value: t.minutes(attenteMoyenne), label: t.kpiAverageWait)),
            const SizedBox(width: 10),
            Expanded(child: _Kpi(value: '$ouverts/${guichets.length}', label: t.kpiOpenGuichets)),
          ],
        ),
        const SizedBox(height: 22),
        Text(t.queuesByService, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
        const SizedBox(height: 8),
        for (final r in rows)
          _Line(
            title: r.nom,
            subtitle: '${r.ouverte ? t.queueOpen : t.queueClosed} · '
                '${r.enCours == null ? t.noTicketInProgress : t.nowServing(r.enCours!)}',
            trailing: '${t.waiting(r.enFile)} · ${t.minutes(r.enFile * r.tempsMoyen)}',
            color: r.ouverte ? AppColors.ink : AppColors.muted,
          ),
        const SizedBox(height: 22),
        Text(t.guichets, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
        const SizedBox(height: 8),
        if (guichets.isEmpty) Text(t.noGuichet, style: const TextStyle(color: AppColors.muted)),
        for (final g in guichets)
          _Line(
            title: g.nom,
            subtitle: '${g.serviceIds.map((id) => services[id]?.$1 ?? '?').join(', ')}'
                ' · ${t.waiting(ServiceQueueSummary.pour(resume, g.serviceIds).enAttente)}',
            trailing: !g.ouvert ? t.closed : t.nowServing(labels[g.ticketEnCoursId]?.label ?? '—'),
            color: !g.ouvert
                ? AppColors.muted
                : (g.ticketEnCoursId != null ? AppColors.accentDark : AppColors.primary),
          ),
      ],
    );
  }
}

class _Kpi extends StatelessWidget {
  const _Kpi({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
      decoration: BoxDecoration(color: AppColors.primaryLight, borderRadius: BorderRadius.circular(14)),
      child: Column(
        children: [
          FittedBox(
            child: Text(value,
                style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.ink)),
          ),
          const SizedBox(height: 2),
          Text(label, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.muted, fontSize: 12)),
        ],
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({required this.title, required this.subtitle, required this.trailing, required this.color});

  final String title;
  final String subtitle;
  final String trailing;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
                Text(subtitle, style: const TextStyle(color: AppColors.muted, fontSize: 12)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(trailing, style: TextStyle(color: color, fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}

class _Error extends StatelessWidget {
  const _Error();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Text(AppText.of(context).errLoadDashboard, style: const TextStyle(color: AppColors.danger)),
    );
  }
}
