import 'package:material_ui/material_ui.dart';

import '../formatters.dart';
import '../api/catalog_api.dart';
import '../api/fee_readjustment_api.dart';
import '../domain/fee_readjustment.dart';
import '../utils.dart';
import 'fee_readjustment_screen.dart';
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

  Future<List<dynamic>> _reload() {
    final data = Future.wait<dynamic>([
      loadInstruments(),
      loadRooms(),
      loadPlans(),
      _loadDifferences(),
    ]);
    setState(() => _data = data);
    return data;
  }

  Future<List<FeeDifference>> _loadDifferences() async {
    try {
      return await loadFeeDifferences();
    } catch (_) {
      return const [];
    }
  }

  Future<void> _open(Widget form, {Map<String, dynamic>? plan}) async {
    final saved = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => form));
    if (saved != true) return;
    final List<dynamic> data;
    try {
      data = await _reload();
    } catch (_) {
      return;
    }
    if (plan == null || !mounted) return;
    final updated = (data[2] as List).cast<Map<String, dynamic>>().where((p) => p['id'] == plan['id']).firstOrNull;
    final priceChanged = updated != null &&
        (updated['drums_price'] != plan['drums_price'] || updated['standard_price'] != plan['standard_price']);
    if (priceChanged) await _readjust(data[3] as List<FeeDifference>);
  }

  Future<void> _readjust(List<FeeDifference> differences) async {
    if (differences.isEmpty) return;
    final done = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => FeeReadjustmentScreen(differences: differences)),
    );
    if (done == true) _reload();
  }

  Widget? _differencesBanner(List<dynamic>? data) {
    final differences = (data?[3] as List<FeeDifference>?) ?? const [];
    return differences.isEmpty ? null : _readjustmentBanner(differences);
  }

  Widget _readjustmentBanner(List<FeeDifference> differences) => Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
        child: Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${differences.length} ${differences.length == 1 ? 'matrícula está' : 'matrículas estão'} '
                  'com valor diferente do preço atual do plano.',
                ),
                const SizedBox(height: 8),
                FilledButton(
                  onPressed: () => _readjust(differences),
                  child: const Text('Reajustar mensalidades'),
                ),
              ],
            ),
          ),
        ),
      );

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
        Widget tab(int index, Widget Function(Map<String, dynamic>) tile, {Widget? header}) {
          if (snap.hasError) return LoadError(error: snap.error, onRetry: _reload);
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final items = snap.data![index] as List;
          if (items.isEmpty) return const Center(child: Text('Nada cadastrado ainda.'));
          final list = ListView.separated(
            itemCount: items.length,
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 88),
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (context, i) => Card(
              margin: EdgeInsets.zero,
              clipBehavior: Clip.antiAlias,
              child: tile(items[i]),
            ),
          );
          return header == null ? list : Column(children: [header, Expanded(child: list)]);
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
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _open(_formFor(0, i)),
                )),
            tab(1, (r) => ListTile(
                  leading: const Icon(Icons.meeting_room),
                  title: Text(r['name']),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _open(_formFor(1, r)),
                )),
            tab(2, (p) => ListTile(
                  leading: const Icon(Icons.sell),
                  title: Text('${p['name']} · ${p['classes_per_week']}x por semana'),
                  subtitle: Text('Bateria ${formatCurrency(p['drums_price'])} · '
                      'Demais ${formatCurrency(p['standard_price'])}'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _open(_formFor(2, p), plan: p),
                ), header: _differencesBanner(snap.data)),
          ]),
        );
      },
    );
  }
}
