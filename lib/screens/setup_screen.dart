import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../app_colors.dart';
import '../auth_service.dart';
import '../guichet_service.dart';
import '../l10n.dart';
import 'dashboard_screen.dart';
import 'footer.dart';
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
  Stream<Map<String, String>>? _serviceNames;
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
        _toast((t) => t.establishmentNotFound);
        return;
      }
      await _pickEstablishment(id, lireTexte(doc.data()?['nom']));
    } catch (_) {
      _toast((t) => t.errLoadEstablishment);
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
      if (!mounted || _estId != id) return;
      setState(() {
        _serviceNames = _service.serviceNames(id);
        _guichets = _service.guichets(id);
        _tickets = _service.tickets(id);
      });
    } catch (_) {
      _toast((t) => t.errDetectGuichets);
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
        ),
      ));
    } catch (_) {
      _toast((t) => t.errOpenGuichet);
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  /// Message traduit dans la langue affichée au moment où il apparaît.
  void _toast(String Function(AppText) text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text(AppText.of(context)))));
  }

  String _services(Guichet g, Map<String, String> names) =>
      g.serviceIds.map((id) => names[id] ?? '…').join(', ');

  /// Fermé, ou personnes en attente et ticket en cours pour les services du guichet.
  String _etat(AppText t, Guichet g, Map<String, ServiceQueueSummary> resume) {
    if (!g.ouvert) return t.closed;
    final s = ServiceQueueSummary.pour(resume, g.serviceIds);
    return '${t.waiting(s.enAttente)}\n${t.nowServing(s.enCoursLabel ?? '—')}';
  }

  @override
  Widget build(BuildContext context) {
    final t = AppText.of(context);
    return Scaffold(
      bottomNavigationBar: const GuichetFooter(),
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
                Text(t.appTitle,
                    style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: AppColors.ink)),
                Text(t.chooseGuichet, style: const TextStyle(color: AppColors.muted)),
                const SizedBox(height: 24),
                Text(t.establishment, style: const TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: Text(_estNom.isEmpty ? '…' : _estNom,
                          style: const TextStyle(fontSize: 16, color: AppColors.ink)),
                    ),
                    TextButton(onPressed: AuthService().signOut, child: Text(t.signOut)),
                  ],
                ),
                const SizedBox(height: 18),
                Text(t.guichet, style: const TextStyle(fontWeight: FontWeight.w700)),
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
                        return Text(t.errLoadGuichets, style: const TextStyle(color: AppColors.danger));
                      }
                      if (!s.hasData) return const LinearProgressIndicator();
                      final list = s.data!;
                      if (list.isEmpty) {
                        return Text(t.noGuichetHere, style: const TextStyle(color: AppColors.muted));
                      }
                      return StreamBuilder<Map<String, String>>(
                        stream: _serviceNames,
                        builder: (context, nSnap) => StreamBuilder<List<QueueTicket>>(
                        stream: _tickets,
                        builder: (context, tSnap) {
                          final names = nSnap.data ?? const <String, String>{};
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
                                      subtitle: Text(_services(g, names)),
                                      trailing: Text(tSnap.hasData || !g.ouvert ? _etat(t, g, resume) : '…',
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
                                child: Text(t.openGuichet, style: const TextStyle(fontWeight: FontWeight.w700)),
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
                                label: Text(t.dashboard),
                              ),
                            ],
                          );
                        },
                        ),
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
