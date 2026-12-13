import 'package:material_ui/material_ui.dart';

import '../domain/cnpj.dart';
import '../domain/phone.dart';
import '../formatters.dart';
import '../main.dart';
import '../utils.dart';

typedef LoadSchoolSettings = Future<Map<String, dynamic>> Function();
typedef SaveSchoolSettings = Future<Map<String, dynamic>> Function(Map<String, dynamic> settings);

Future<Map<String, dynamic>> loadSchoolSettingsFromApi() => api.getJson('/school');

Future<Map<String, dynamic>> saveSchoolSettingsWithApi(Map<String, dynamic> settings) => api.putJson('/school', settings);

class SchoolSettingsScreen extends StatefulWidget {
  const SchoolSettingsScreen({
    super.key,
    this.load = loadSchoolSettingsFromApi,
    this.save = saveSchoolSettingsWithApi,
  });

  final LoadSchoolSettings load;
  final SaveSchoolSettings save;

  @override
  State<SchoolSettingsScreen> createState() => _SchoolSettingsScreenState();
}

class _SchoolSettingsScreenState extends State<SchoolSettingsScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _cnpj = TextEditingController();
  final _city = TextEditingController();
  final _phone = TextEditingController();
  final _pixKey = TextEditingController();
  final _payout = TextEditingController();
  late Future<void> _loaded = _load();
  bool _saving = false;

  Future<void> _load() async {
    final settings = await widget.load();
    _name.text = settings['name'] as String? ?? '';
    _cnpj.text = formatCnpj(settings['cnpj'] as String? ?? '');
    _city.text = settings['city'] as String? ?? '';
    _phone.text = formatStoredPhone(settings['phone'] as String?);
    _pixKey.text = settings['pixKey'] as String? ?? '';
    _payout.text = formatPercentInput((settings['defaultPayoutPercentage'] as num?) ?? 50);
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final phone = normalizePhone(_phone.text);
      await widget.save({
        'name': _name.text.trim(),
        'cnpj': _cnpj.text,
        'city': emptyToNull(_city.text),
        'phone': phone == null ? null : phone.replaceFirst(RegExp(r'^55'), ''),
        'pixKey': emptyToNull(_pixKey.text),
        'defaultPayoutPercentage': parseDecimal(_payout.text),
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Dados da escola salvos.')));
      Navigator.of(context).pop();
    } catch (e) {
      if (mounted) showError(context, e, onRetry: _save);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  void dispose() {
    for (final c in [_name, _cnpj, _city, _phone, _pixKey, _payout]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Dados da escola')),
      body: FutureBuilder<void>(
        future: _loaded,
        builder: (context, snap) {
          if (snap.hasError) {
            return Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text(friendlyError(snap.error!)),
                TextButton(onPressed: () => setState(() => _loaded = _load()), child: const Text('Tentar de novo')),
              ]),
            );
          }
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          return Form(
            key: _form,
            child: ListView(padding: const EdgeInsets.all(16), children: [
              TextFormField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Nome da escola'),
                validator: (v) => (v == null || v.trim().isEmpty) ? 'Informe o nome da escola' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _cnpj,
                keyboardType: TextInputType.number,
                inputFormatters: cnpjInputFormatters,
                decoration: const InputDecoration(labelText: 'CNPJ da escola'),
                validator: (v) => (v == null || !isValidCnpj(v)) ? 'Informe um CNPJ válido' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _city,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Cidade'),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                inputFormatters: phoneInputFormatters,
                decoration: const InputDecoration(labelText: 'Telefone / WhatsApp da escola'),
                validator: (v) => (v ?? '').trim().isEmpty || normalizePhone(v) != null ? null : 'Informe o telefone com DDD',
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _pixKey,
                decoration: const InputDecoration(labelText: 'Chave Pix da escola'),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _payout,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [decimalInputFormatter()],
                decoration: const InputDecoration(
                  labelText: 'Repasse padrão para novos professores',
                  suffixText: '%',
                ),
                validator: (v) {
                  final n = parseDecimal(v);
                  return (n == null || n < 0 || n > 100) ? 'Informe um valor entre 0 e 100' : null;
                },
              ),
              const SizedBox(height: 24),
              FilledButton(onPressed: _saving ? null : _save, child: const Text('Salvar')),
            ]),
          );
        },
      ),
    );
  }
}
