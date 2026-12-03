import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../app_colors.dart';
import 'guichet_screen.dart';

/// Choix de l'établissement, du service et du numéro de guichet.
class SetupScreen extends StatefulWidget {
  const SetupScreen({super.key});

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  final _db = FirebaseFirestore.instance;
  late final Future<QuerySnapshot<Map<String, dynamic>>> _establishments =
      _db.collection('establishments').orderBy('nom').get();

  String? _estId;
  String _estNom = '';
  String? _serviceId;
  String _serviceNom = '';
  int _guichet = 1;
  Future<QuerySnapshot<Map<String, dynamic>>>? _services;

  void _pickEstablishment(String id, String nom) {
    setState(() {
      _estId = id;
      _estNom = nom;
      _serviceId = null;
      _services = _db.collection('establishments').doc(id).collection('services').get();
    });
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
                const Text('Choisissez votre poste.', style: TextStyle(color: AppColors.muted)),
                const SizedBox(height: 24),
                const Text('Établissement', style: TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                FutureBuilder<QuerySnapshot<Map<String, dynamic>>>(
                  future: _establishments,
                  builder: (context, s) {
                    if (s.hasError) {
                      return const Text('Impossible de charger les établissements.',
                          style: TextStyle(color: AppColors.danger));
                    }
                    if (!s.hasData) return const LinearProgressIndicator();
                    return DropdownButtonFormField<String>(
                      initialValue: _estId,
                      hint: const Text('Sélectionner'),
                      items: [
                        for (final d in s.data!.docs)
                          DropdownMenuItem(value: d.id, child: Text((d.data()['nom'] ?? '') as String)),
                      ],
                      onChanged: (id) {
                        if (id == null) return;
                        final doc = s.data!.docs.firstWhere((d) => d.id == id);
                        _pickEstablishment(id, (doc.data()['nom'] ?? '') as String);
                      },
                    );
                  },
                ),
                const SizedBox(height: 18),
                const Text('Service', style: TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                if (_services == null)
                  const Text('Choisissez d\'abord un établissement.', style: TextStyle(color: AppColors.muted))
                else
                  FutureBuilder<QuerySnapshot<Map<String, dynamic>>>(
                    future: _services,
                    builder: (context, s) {
                      if (!s.hasData) return const LinearProgressIndicator();
                      return DropdownButtonFormField<String>(
                        key: ValueKey(_estId),
                        initialValue: _serviceId,
                        hint: const Text('Sélectionner'),
                        items: [
                          for (final d in s.data!.docs)
                            DropdownMenuItem(value: d.id, child: Text((d.data()['nom'] ?? '') as String)),
                        ],
                        onChanged: (id) {
                          if (id == null) return;
                          final doc = s.data!.docs.firstWhere((d) => d.id == id);
                          setState(() {
                            _serviceId = id;
                            _serviceNom = (doc.data()['nom'] ?? '') as String;
                          });
                        },
                      );
                    },
                  ),
                const SizedBox(height: 18),
                const Text('Numéro de guichet', style: TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                DropdownButtonFormField<int>(
                  initialValue: _guichet,
                  items: [for (var i = 1; i <= 6; i++) DropdownMenuItem(value: i, child: Text('Guichet $i'))],
                  onChanged: (v) => setState(() => _guichet = v ?? 1),
                ),
                const SizedBox(height: 28),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    minimumSize: const Size.fromHeight(52),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: _serviceId == null
                      ? null
                      : () => Navigator.of(context).push(MaterialPageRoute(
                            builder: (_) => GuichetScreen(
                              estId: _estId!,
                              estNom: _estNom,
                              serviceId: _serviceId!,
                              serviceNom: _serviceNom,
                              guichet: _guichet,
                            ),
                          )),
                  child: const Text('Ouvrir le guichet', style: TextStyle(fontWeight: FontWeight.w700)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}