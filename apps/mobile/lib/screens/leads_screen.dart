import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../formatters.dart';
import '../main.dart';
import '../utils.dart';
import 'lead_form_screen.dart';

const leadStatusLabels = {
  'scheduled': 'Agendada',
  'attended': 'Compareceu',
  'enrolled': 'Matriculado',
  'dropped': 'Desistiu',
};

DateTime? trialClassAt(Map<String, dynamic> lead) {
  final value = lead['trial_class_at'];
  return value == null ? null : DateTime.parse(value).toLocal();
}

/// Scheduled trial classes from the start of today on, soonest first.
List<Map<String, dynamic>> upcomingTrials(List<Map<String, dynamic>> leads, DateTime now) {
  final today = DateTime(now.year, now.month, now.day);
  final upcoming = leads.where((l) {
    final at = trialClassAt(l);
    return l['status'] == 'scheduled' && at != null && !at.isBefore(today);
  }).toList();
  upcoming.sort((a, b) => trialClassAt(a)!.compareTo(trialClassAt(b)!));
  return upcoming;
}

String trialConfirmationMessage(Map<String, dynamic> lead) {
  final at = trialClassAt(lead);
  final instrument = lead['instrument']?['name'];
  final details = [
    'Confirmando sua aula experimental',
    if (instrument != null) 'de $instrument',
    if (at != null) 'no dia ${shortDateFormat.format(at)} às ${timeFormat.format(at)}',
  ].join(' ');
  return 'Olá, ${lead['name']}! Aqui é da escola de música. $details. Podemos confirmar?';
}

class LeadsScreen extends StatefulWidget {
  const LeadsScreen({super.key, required this.canEdit});
  final bool canEdit;

  @override
  State<LeadsScreen> createState() => _LeadsScreenState();
}

class _LeadsScreenState extends State<LeadsScreen> {
  late Future<List<dynamic>> _data;
  bool _onlyUpcoming = true;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    setState(() {
      _data = Future.wait([
        supabase
            .from('leads')
            .select('*, instrument:instruments(name), teacher:teachers(name)')
            .order('trial_class_at', ascending: false),
        if (widget.canEdit) ...[
          supabase.from('instruments').select().order('name'),
          supabase
              .from('teachers')
              .select('id, name, active, teacher_instruments(instrument_id)')
              .order('name'),
        ],
      ]);
    });
  }

  Future<void> _openForm(List instruments, List teachers, Map<String, dynamic>? lead) async {
    final saved = await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => LeadFormScreen(lead: lead, instruments: instruments, teachers: teachers),
    ));
    if (saved == true && mounted) _reload();
  }

  Future<void> _openWhatsApp(Map<String, dynamic> lead) async {
    final uri = whatsAppUri(lead['phone'], trialConfirmationMessage(lead));
    if (uri == null || !await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Não foi possível abrir o WhatsApp. Confira o telefone.')),
        );
      }
    }
  }

  Future<void> _recordResult(Map<String, dynamic> lead) async {
    final status = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(title: Text('Como foi a aula de ${lead['name']}?')),
          for (final s in ['attended', 'dropped', 'scheduled'])
            ListTile(
              title: Text(leadStatusLabels[s]!),
              selected: lead['status'] == s,
              onTap: () => Navigator.of(context).pop(s),
            ),
        ]),
      ),
    );
    if (status == null || status == lead['status']) return;
    await _setStatus(lead, status);
  }

  Future<void> _setStatus(Map<String, dynamic> lead, String status) async {
    try {
      await supabase.from('leads').update({'status': status}).eq('id', lead['id']);
      if (mounted) _reload();
    } catch (e) {
      if (mounted) showError(context, e, onRetry: () => _setStatus(lead, status));
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<dynamic>>(
      future: _data,
      builder: (context, snap) {
        final loaded = snap.hasData;
        final all = loaded ? (snap.data![0] as List).cast<Map<String, dynamic>>() : <Map<String, dynamic>>[];
        final instruments = loaded && widget.canEdit ? snap.data![1] as List : const [];
        final teachers = loaded && widget.canEdit ? snap.data![2] as List : const [];
        final leads = _onlyUpcoming ? upcomingTrials(all, DateTime.now()) : all;

        Widget list;
        if (snap.hasError) {
          list = LoadError(error: snap.error, onRetry: _reload);
        } else if (!loaded) {
          list = const Center(child: CircularProgressIndicator());
        } else if (leads.isEmpty) {
          list = Center(
            child: Text(_onlyUpcoming ? 'Nenhuma aula experimental marcada.' : 'Nenhum interessado cadastrado.'),
          );
        } else {
          list = RefreshIndicator(
            onRefresh: () async => _reload(),
            child: ListView.separated(
              itemCount: leads.length,
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 88),
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (context, i) {
                final lead = leads[i];
                final enrolled = lead['status'] == 'enrolled';
                return Card(
                  margin: EdgeInsets.zero,
                  clipBehavior: Clip.antiAlias,
                  child: ListTile(
                    title: Text(lead['name']),
                    subtitle: Text(_summary(lead)),
                    trailing: lead['phone'] == null || enrolled
                        ? null
                        : IconButton(
                            tooltip: 'Confirmar pelo WhatsApp',
                            icon: const Icon(Icons.chat),
                            onPressed: () => _openWhatsApp(lead),
                          ),
                    onTap: widget.canEdit
                        ? () => _openForm(instruments, teachers, lead)
                        : enrolled
                            ? null
                            : () => _recordResult(lead),
                  ),
                );
              },
            ),
          );
        }

        return Scaffold(
          appBar: AppBar(
            title: Text(widget.canEdit ? 'Interessados' : 'Minhas aulas experimentais'),
          ),
          floatingActionButton: widget.canEdit && loaded
              ? FloatingActionButton.extended(
                  onPressed: () => _openForm(instruments, teachers, null),
                  icon: const Icon(Icons.person_add),
                  label: const Text('Novo interessado'),
                )
              : null,
          body: Column(children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: true, label: Text('Próximas aulas')),
                  ButtonSegment(value: false, label: Text('Todos')),
                ],
                selected: {_onlyUpcoming},
                onSelectionChanged: (s) => setState(() => _onlyUpcoming = s.first),
              ),
            ),
            Expanded(child: list),
          ]),
        );
      },
    );
  }

  String _summary(Map<String, dynamic> lead) {
    final at = trialClassAt(lead);
    return [
      if (at != null) formatDateTime(at),
      ?lead['instrument']?['name'],
      if (widget.canEdit) ?lead['teacher']?['name'],
      leadStatusLabels[lead['status']]!,
    ].join(' · ');
  }
}
