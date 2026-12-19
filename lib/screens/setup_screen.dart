import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../app_colors.dart';
import '../auth_service.dart';
import '../guichet_service.dart';
import 'dashboard_screen.dart';
import 'guichet_screen.dart';

/// Choix du guichet, dans l'établissement de l'agent connecté uniquement.
class SetupScreen extends StatefulWidget {
  const SetupScreen({super.key, required this.agent});

  final Agent agent;

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  final _db = FirebaseFirestore.instance;
  final _service = GuichetService();

  String? _estId;
  String _estNom = '';
  String? _guichetId;
  Stream<List<Guichet>>? _guichets;
  Stream<List<QueueTicket>>? _tickets;
  Map<String, String> _serviceNames = const {};
  bool _detecting = false;
  bool _opening = false;

  @override
  void initState() {
    super.initState();
    _loadEstablishment();
  }

  Future<void> _loadEstablishment() async {
    final id = widget.agent.etablissementId;
    try {
      final doc = await _db.collection('establishments').doc(id).get();
      if (!doc.exists) {
        _toast('Établissement introuvable. Contactez votre responsable.');
        return;
      }
      await _pickEstablishment(id, (doc.data()?['nom'] ?? '') as String);
    } catch (_) {
      _toast('Impossible de charger votre établissement.');
    }
  }

  Future<void> _pickEstablishment(String id, String nom) async {
    setState(() {
      _estId = id;
      _estNom = nom;
      _guichetId = null;
      _guichets = null;
      _tickets = null;
      _detecting = true;
    });
    try {
      await _service.detecterGuichets(id);
      final names = await _service.serviceNames(id);
      if (!mounted || _estId != id) return;
      setState(() {
        _serviceNames = names;
        _guichets = _service.guichets(id);
        _tickets = _service.tickets(id, names.keys.toList());
      });
    } catch (_) {
      _toast('Impossible de détecter les guichets.');
    } finally {
      if (mounted) setState(() => _detecting = false);
    }
  }

  Future<void> _open(Guichet g) async {
    setState(() => _opening = true);
    try {
      await _service.ouvrir(_estId!, g);
      if (!mounted) return;
      await Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => GuichetScreen(
          estId: _estId!,
          estNom: _estNom,
          guichet: g,
          serviceNames: _serviceNames,
        ),
      ));
    } catch (_) {
      _toast('Impossible d\'ouvrir le guichet. Réessayez.');
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  void _toast(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  String _services(Guichet g) =>
      g.serviceIds.map((id) => _serviceNames[id] ?? '?').join(', ');

  /// Fermé, ou personnes en attente et ticket en cours pour les services du guichet.
  String _etat(Guichet g, Map<String, ServiceQueueSummary> resume) {
    if (!g.ouvert) return 'Fermé';
    final s = ServiceQueueSummary.pour(resume, g.serviceIds);
    return '${s.enAttente} en attente\nEn cours : ${s.enCoursLabel ?? '—'}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: ListView(
              padding: const EdgeInsets.all(24),
              children: [
                Container(
                  height: 52,
                  width: 52,
                  decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(14)),
                  child: const Icon(Icons.support_agent, color: Colors.white),
                ),
                const SizedBox(height: 18),
                const Text('QLESS · Guichet',
                    style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: AppColors.ink)),
                const Text('Choisissez votre guichet.', style: TextStyle(color: AppColors.muted)),
                const SizedBox(height: 24),
                const Text('Établissement', style: TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: Text(_estNom.isEmpty ? '…' : _estNom,
                          style: const TextStyle(fontSize: 16, color: AppColors.ink)),
                    ),
                    TextButton(onPressed: AuthService().signOut, child: const Text('Se déconnecter')),
                  ],
                ),
                const SizedBox(height: 18),
                const Text('Guichet', style: TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                if (_estId == null)
                  const LinearProgressIndicator()
                else if (_detecting || _guichets == null)
                  const LinearProgressIndicator()
                else
                  StreamBuilder<List<Guichet>>(
                    stream: _guichets,
                    builder: (context, s) {
                      if (s.hasError) {
                        return const Text('Impossible de charger les guichets.',
                            style: TextStyle(color: AppColors.danger));
                      }
                      if (!s.hasData) return const LinearProgressIndicator();
                      final list = s.data!;
                      if (list.isEmpty) {
                        return const Text('Aucun guichet pour cet établissement.',
                            style: TextStyle(color: AppColors.muted));
                      }
                      return StreamBuilder<List<QueueTicket>>(
                        stream: _tickets,
                        builder: (context, tSnap) {
                          final resume = ServiceQueueSummary.parService(tSnap.data ?? const []);
                          return Column(
                            children: [
                              for (final g in list)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: Material(
                                    color: _guichetId == g.id ? AppColors.primaryLight : Colors.white,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                      side: BorderSide(
                                        color: _guichetId == g.id ? AppColors.primary : AppColors.border,
                                      ),
                                    ),
                                    child: ListTile(
                                      onTap: () => setState(() => _guichetId = g.id),
                                      title: Text(g.nom, style: const TextStyle(fontWeight: FontWeight.w700)),
                                      subtitle: Text(_services(g)),
                                      trailing: Text(tSnap.hasData || !g.ouvert ? _etat(g, resume) : '…',
                                          textAlign: TextAlign.end,
                                          style: const TextStyle(color: AppColors.muted, fontWeight: FontWeight.w600)),
                                    ),
                                  ),
                                ),
                              const SizedBox(height: 20),
                              FilledButton(
                                style: FilledButton.styleFrom(
                                  backgroundColor: AppColors.primary,
                                  minimumSize: const Size.fromHeight(52),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                ),
                                onPressed: (_guichetId == null || _opening)
                                    ? null
                                    : () {
                                        final g = list.where((x) => x.id == _guichetId);
                                        if (g.isNotEmpty) _open(g.first);
                                      },
                                child: const Text('Ouvrir le guichet', style: TextStyle(fontWeight: FontWeight.w700)),
                              ),
                              const SizedBox(height: 10),
                              OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  minimumSize: const Size.fromHeight(48),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                ),
                                onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                                  builder: (_) => DashboardScreen(estId: _estId!, estNom: _estNom),
                                )),
                                icon: const Icon(Icons.insights),
                                label: const Text('Tableau de bord'),
                              ),
                            ],
                          );
                        },
                      );
                    },
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
