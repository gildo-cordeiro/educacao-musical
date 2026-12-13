import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/accent.dart';
import '../domain/cnpj.dart';
import '../domain/logo.dart';
import '../domain/phone.dart';
import '../formatters.dart';
import '../main.dart';
import '../theme.dart';
import '../utils.dart';
import 'school_logo.dart';

typedef LoadSchoolSettings = Future<Map<String, dynamic>> Function();
typedef SaveSchoolSettings = Future<Map<String, dynamic>> Function(Map<String, dynamic> settings);

Future<Map<String, dynamic>> loadSchoolSettingsFromApi() => api.getJson('/school');

Future<Map<String, dynamic>> saveSchoolSettingsWithApi(Map<String, dynamic> settings) => api.putJson('/school', settings);

typedef LoadLogo = Future<Uint8List?> Function();
typedef PickLogo = Future<Uint8List?> Function();
typedef SaveLogo = Future<void> Function(Uint8List bytes, String contentType);
typedef RemoveLogo = Future<void> Function();

Future<Uint8List?> loadLogoFromApi() => api.getBytes('/school/logo');

Future<Uint8List?> pickLogoFromGallery() async {
  final picked = await ImagePicker().pickImage(
    source: ImageSource.gallery,
    maxWidth: 512,
    maxHeight: 512,
    imageQuality: 85,
  );
  return picked?.readAsBytes();
}

Future<void> saveLogoWithApi(Uint8List bytes, String contentType) => api.putBytes('/school/logo', bytes, contentType);

Future<void> removeLogoWithApi() async {
  await api.deleteJson('/school/logo');
}

class SchoolSettingsScreen extends StatefulWidget {
  const SchoolSettingsScreen({
    super.key,
    this.load = loadSchoolSettingsFromApi,
    this.save = saveSchoolSettingsWithApi,
    this.loadLogo = loadLogoFromApi,
    this.pickLogo = pickLogoFromGallery,
    this.saveLogo = saveLogoWithApi,
    this.removeLogo = removeLogoWithApi,
  });

  final LoadSchoolSettings load;
  final SaveSchoolSettings save;
  final LoadLogo loadLogo;
  final PickLogo pickLogo;
  final SaveLogo saveLogo;
  final RemoveLogo removeLogo;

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
  bool _savingLogo = false;
  Uint8List? _logo;
  Color _accent = schoolAccentPresets.first;

  Future<void> _changeLogo() async {
    final bytes = await widget.pickLogo();
    if (bytes == null) return;
    final type = logoContentType(bytes);
    if (type == null) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Use um logo em PNG, JPEG ou WebP.')));
      return;
    }
    if (bytes.length > maxLogoBytes) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('O logo pode ter até 256 KB. Escolha uma imagem menor.')));
      return;
    }
    await _updateLogo(() => widget.saveLogo(bytes, type), bytes);
  }

  Future<void> _deleteLogo() => _updateLogo(widget.removeLogo, null);

  Future<void> _updateLogo(Future<void> Function() action, Uint8List? bytes) async {
    setState(() => _savingLogo = true);
    try {
      await action();
      if (mounted) setState(() => _logo = bytes);
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _savingLogo = false);
    }
  }

  Future<void> _load() async {
    _logo = await widget.loadLogo().catchError((_) => null);
    final settings = await widget.load();
    _name.text = settings['name'] as String? ?? '';
    _cnpj.text = formatCnpj(settings['cnpj'] as String? ?? '');
    _city.text = settings['city'] as String? ?? '';
    _phone.text = formatStoredPhone(settings['phone'] as String?);
    _pixKey.text = settings['pixKey'] as String? ?? '';
    _accent = parseAccent(settings['accentColor'] as String?) ?? schoolAccentPresets.first;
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
        'phone': phone?.replaceFirst(RegExp(r'^55'), ''),
        'pixKey': emptyToNull(_pixKey.text),
        'defaultPayoutPercentage': parseDecimal(_payout.text),
        'accentColor': accentToHex(_accent),
      });
      schoolAccent.value = _accent;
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
              Row(children: [
                SchoolLogo(bytes: _logo, size: 72),
                const SizedBox(width: 16),
                Expanded(
                  child: Wrap(spacing: 8, children: [
                    OutlinedButton.icon(
                      onPressed: _savingLogo ? null : _changeLogo,
                      icon: const Icon(Icons.image),
                      label: Text(_logo == null ? 'Escolher logo' : 'Trocar logo'),
                    ),
                    if (_logo != null)
                      TextButton(onPressed: _savingLogo ? null : _deleteLogo, child: const Text('Remover')),
                  ]),
                ),
              ]),
              const SizedBox(height: 16),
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
              const SizedBox(height: 20),
              Text('Cor de destaque', style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: 8),
              Wrap(spacing: 12, runSpacing: 12, children: [
                for (final color in schoolAccentPresets)
                  _AccentSwatch(
                    color: color,
                    selected: color == _accent,
                    onTap: () => setState(() => _accent = color),
                  ),
              ]),
              const SizedBox(height: 24),
              FilledButton(onPressed: _saving ? null : _save, child: const Text('Salvar')),
            ]),
          );
        },
      ),
    );
  }
}

class _AccentSwatch extends StatelessWidget {
  const _AccentSwatch({required this.color, required this.selected, required this.onTap});

  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      label: 'Cor ${accentToHex(color)}',
      child: InkResponse(
        onTap: onTap,
        radius: 28,
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            border: Border.all(color: selected ? scheme.onSurface : Colors.transparent, width: 3),
          ),
          child: selected ? Icon(Icons.check, color: mostReadableOn(color, scheme.surface, scheme.onSurface)) : null,
        ),
      ),
    );
  }
}
