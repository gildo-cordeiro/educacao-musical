import 'package:material_ui/material_ui.dart';

import '../formatters.dart';
import '../main.dart';
import '../utils.dart';
import 'instrument_form_screen.dart';
import 'plan_form_screen.dart';
import 'room_form_screen.dart';

class CatalogScreen extends StatefulWidget {
  const CatalogScreen({super.key});

  @override
  State<CatalogScreen> createState() => _CatalogScreenState();
}

class _CatalogScreenState extends State<CatalogScreen> with SingleTickerProviderStateMixin {
  late final _tabs = TabController(length: 3, vsync: this)..addListener(() => setState(() {}));
  late Future<List<dynamic>> _data;

  static const _addLabels = ['Novo instrumento', 'Nova sala', 'Novo plano'];

  @override
  void initState() {
    super.initState();
    _reload();
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  void _reload() {
    setState(() {
      _data = Future.wait([
        supabase.from('instruments').select().order('name'),
        supabase.from('rooms').select().order('name'),
        supabase.from('plans').select().order('classes_per_week').order('name'),
      ]);
    });
  }

  Future<void> _open(Widget form) async {
    final saved = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => form));
    if (saved == true) _reload();
  }

  Widget _formFor(int tab, [Map<String, dynamic>? item]) => switch (tab) {
        0 => InstrumentFormScreen(instrument: item),
        1 => RoomFormScreen(room: item),
        _ => PlanFormScreen(plan: item),
      };

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<dynamic>>(
      future: _data,
      builder: (context, snap) {
        Widget tab(int index, Widget Function(Map<String, dynamic>) tile) {
          if (snap.hasError) {
            return Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Text(loadErrorMessage, textAlign: TextAlign.center),
                const SizedBox(height: 16),
                OutlinedButton(onPressed: _reload, child: const Text('Tentar de novo')),
              ]),
            );
          }
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final items = snap.data![index] as List;
          if (items.isEmpty) return const Center(child: Text('Nada cadastrado ainda.'));
          return ListView.separated(
            itemCount: items.length,
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 88),
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (context, i) => Card(
              margin: EdgeInsets.zero,
              clipBehavior: Clip.antiAlias,
              child: tile(items[i]),
            ),
          );
        }

        return Scaffold(
          appBar: AppBar(
            title: const Text('Instrumentos, salas e planos'),
            bottom: TabBar(controller: _tabs, tabs: const [
              Tab(text: 'Instrumentos'),
              Tab(text: 'Salas'),
              Tab(text: 'Planos'),
            ]),
          ),
          floatingActionButton: snap.hasData
              ? FloatingActionButton.extended(
                  onPressed: () => _open(_formFor(_tabs.index)),
                  icon: const Icon(Icons.add),
                  label: Text(_addLabels[_tabs.index]),
                )
              : null,
          body: TabBarView(controller: _tabs, children: [
            tab(0, (i) => ListTile(
                  leading: const Icon(Icons.music_note),
                  title: Text(i['name']),
                  subtitle: Text(i['price_tier'] == 'drums' ? 'Preço de bateria' : 'Preço padrão'),
                  onTap: () => _open(_formFor(0, i)),
                )),
            tab(1, (r) => ListTile(
                  leading: const Icon(Icons.meeting_room),
                  title: Text(r['name']),
                  onTap: () => _open(_formFor(1, r)),
                )),
            tab(2, (p) => ListTile(
                  leading: const Icon(Icons.sell),
                  title: Text('${p['name']} · ${p['classes_per_week']}x por semana'),
                  subtitle: Text('Bateria ${formatCurrency(p['drums_price'])} · '
                      'Demais ${formatCurrency(p['standard_price'])}'),
                  onTap: () => _open(_formFor(2, p)),
                )),
          ]),
        );
      },
    );
  }
}
