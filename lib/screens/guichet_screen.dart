import 'package:flutter/material.dart';

import '../app_colors.dart';
import '../guichet_service.dart';

/// Écran du guichet : ticket en cours, « Appeler le suivant », « Clôturer le ticket ».
class GuichetScreen extends StatefulWidget {
  const GuichetScreen({
    super.key,
    required this.estId,
    required this.estNom,
    required this.serviceId,
    required this.serviceNom,
    required this.guichet,
  });

  final String estId;
  final String estNom;
  final String serviceId;
  final String serviceNom;
  final int guichet;

  @override
  State<GuichetScreen> createState() => _GuichetScreenState();
}

class _GuichetScreenState extends State<GuichetScreen> {
  final _service = GuichetService();
  late final Stream<List<QueueTicket>> _tickets = _service.tickets(widget.estId, widget.serviceId);
  late final Stream<Map<String, dynamic>> _queue = _service.queue(widget.estId, widget.serviceId);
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
        title: Text('Guichet ${widget.guichet} · ${widget.serviceNom}',
            style: const TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: StreamBuilder<List<QueueTicket>>(
            stream: _tickets,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return const Center(
                    child: Text('Impossible de charger la file.', style: TextStyle(color: AppColors.danger)));
              }
              if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
              final all = snapshot.data!;
              final current = all.where((t) => t.appele).toList();
              final waiting = all.where((t) => !t.appele).toList();

              return ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(18)),
                    child: Column(
                      children: [
                        Text('Ticket en cours · ${widget.serviceNom}',
                            style: const TextStyle(color: Colors.white70)),
                        const SizedBox(height: 6),
                        Text(current.isEmpty ? '—' : current.first.label,
                            style: const TextStyle(color: Colors.white, fontSize: 56, fontWeight: FontWeight.w800)),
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
                    onPressed: (_busy || waiting.isEmpty)
                        ? null
                        : () => _run(() => _service.appelerSuivant(widget.estId, widget.serviceId)),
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
                    onPressed: (_busy || current.isEmpty)
                        ? null
                        : () => _run(() => _service.cloturer(widget.estId, widget.serviceId)),
                    child: const Text('Clôturer le ticket', style: TextStyle(fontWeight: FontWeight.w700)),
                  ),
                  const SizedBox(height: 8),
                  StreamBuilder<Map<String, dynamic>>(
                    stream: _queue,
                    builder: (context, q) {
                      final ouverte = (q.data?['etat'] ?? 'ouverte') != 'fermee';
                      return SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        activeThumbColor: AppColors.primary,
                        title: const Text('File ouverte aux citoyens', style: TextStyle(fontWeight: FontWeight.w600)),
                        subtitle: Text(ouverte ? 'Les citoyens peuvent prendre un ticket.' : 'La file est fermée.'),
                        value: ouverte,
                        onChanged: _busy
                            ? null
                            : (v) => _run(() => _service.setOuverte(widget.estId, widget.serviceId, v)),
                      );
                    },
                  ),
                  const SizedBox(height: 8),
                  const Text('Prochains tickets', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                  const SizedBox(height: 8),
                  if (waiting.isEmpty)
                    const Text('Aucun ticket en attente.', style: TextStyle(color: AppColors.muted)),
                  for (final t in waiting.take(5))
                    Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Text(t.label, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}