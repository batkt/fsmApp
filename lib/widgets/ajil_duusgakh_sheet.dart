import 'package:flutter/material.dart';

import '../models/cleaning_task.dart';
import '../models/task_model.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';

/// Ажил дуусгахын өмнөх баталгаажуулах цонх: тухайн ажилд зарцуулсан бараа
/// материалыг сонгож тоо хэмжээг оруулна.
///
/// Буцаах утга: `null` — болиулсан; жагсаалт (хоосон байж болно) — дуусгахыг
/// баталгаажуулсан, зарцуулсан бараанууд.
Future<List<Baraa>?> showAjilDuusgakhSheet(BuildContext context, CleaningTask task) {
  return showModalBottomSheet<List<Baraa>>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _AjilDuusgakhSheet(task: task),
  );
}

/// /baraas-аас ирсэн нэг барааны мэдээлэл
class _BaraaInfo {
  _BaraaInfo(this.raw);
  final Map<String, dynamic> raw;

  String get id => (raw['_id'] ?? raw['baraaId'] ?? '').toString();
  String get ner => (raw['ner'] ?? '').toString();
  String get negj => (raw['negj'] ?? '').toString();
  bool get khairtsag => negj == 'haire';
  double get shirhegiinToo => (raw['shirhegiinToo'] as num?)?.toDouble() ?? 1;
  double get uldegdel => (raw['uldegdel'] as num?)?.toDouble() ?? 0;

  /// Оруулж болох дээд тоо. Хайрцагтай бараанд ширхэгээр оруулдаг тул
  /// (backend ширхэгийг хайрцаг руу хөрвүүлдэг) үлдэгдэл × ширхэгийн тоо.
  double get deedToo => khairtsag ? uldegdel * shirhegiinToo : uldegdel;

  /// Оруулах нэгжийн нэр
  String get negjNer => khairtsag ? 'Ширхэг' : _baraa(0).negjLabel;

  double get une => (raw['une'] as num?)?.toDouble() ?? 0;

  Baraa _baraa(double t) => Baraa(
        baraaId: id,
        ner: ner,
        negj: negj,
        too: t,
        une: une,
        niitUne: une * t,
        type: raw['turul']?.toString(),
        ognoo: DateTime.now().toUtc(),
      );
}

/// Сонгосон нэг бараа + оруулсан тоо
class _Songolt extends _BaraaInfo {
  _Songolt(super.raw);
  final TextEditingController too = TextEditingController();

  double? get utga => double.tryParse(too.text.replaceAll(',', '.'));

  String? get aldaa {
    final v = utga;
    if (too.text.trim().isEmpty) return 'Тоо оруулна уу';
    if (v == null || v <= 0) return 'Тоо буруу байна';
    // Кг, литрийг бутархайгаар оруулж болно; бусад нэгж бүхэл тоо байна.
    if (negj != 'kg' && negj != 'litr' && v != v.roundToDouble()) return 'Бүхэл тоо оруулна уу';
    if (v - deedToo > 1e-6) return 'Үлдэгдэл хүрэлцэхгүй (${_too(deedToo)})';
    return null;
  }

  Baraa get baraa => _baraa(utga ?? 0);
}

String _too(double v) => v == v.truncateToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);

class _AjilDuusgakhSheet extends StatefulWidget {
  const _AjilDuusgakhSheet({required this.task});
  final CleaningTask task;

  @override
  State<_AjilDuusgakhSheet> createState() => _AjilDuusgakhSheetState();
}

class _AjilDuusgakhSheetState extends State<_AjilDuusgakhSheet> {
  bool _achaallaj = true;
  String? _achaalakhAldaa;
  List<Map<String, dynamic>> _baraanuud = [];
  final List<_Songolt> _songoltuud = [];
  final _khaikh = TextEditingController();
  bool _jagsaaltNeelttei = false;
  bool _shalgasan = false;

  @override
  void initState() {
    super.initState();
    _achaalakh();
    _khaikh.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _khaikh.dispose();
    for (final s in _songoltuud) {
      s.too.dispose();
    }
    super.dispose();
  }

  Future<void> _achaalakh() async {
    try {
      final res = await ApiService.get('/baraas', query: {
        if (widget.task.baiguullagiinId.isNotEmpty) 'baiguullagiinId': widget.task.baiguullagiinId,
        if (widget.task.buildingId.isNotEmpty) 'barilgiinId': widget.task.buildingId,
      });
      if (!mounted) return;
      if (!res.success) {
        setState(() {
          _achaallaj = false;
          _achaalakhAldaa = res.message ?? 'Бараа материал ачаалж чадсангүй';
        });
        return;
      }
      final list = res.data is Map ? (res.data['data'] ?? res.data['result'] ?? []) : res.data;
      setState(() {
        _baraanuud = (list is List ? list : const [])
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList()
          ..sort((a, b) => (a['ner'] ?? '').toString().compareTo((b['ner'] ?? '').toString()));
        _achaallaj = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _achaallaj = false;
        _achaalakhAldaa = 'Бараа материал ачаалж чадсангүй';
      });
    }
  }

  List<Map<String, dynamic>> get _shuugdsen {
    final q = _khaikh.text.trim().toLowerCase();
    final songoson = _songoltuud.map((s) => s.id).toSet();
    return _baraanuud.where((b) {
      final id = (b['_id'] ?? '').toString();
      if (songoson.contains(id)) return false;
      if (q.isEmpty) return true;
      return (b['ner'] ?? '').toString().toLowerCase().contains(q);
    }).toList();
  }

  void _nemekh(Map<String, dynamic> b) {
    setState(() {
      _songoltuud.add(_Songolt(b)..too.addListener(() => setState(() {})));
      _khaikh.clear();
      _jagsaaltNeelttei = false;
    });
    FocusScope.of(context).unfocus();
  }

  void _khasakh(_Songolt s) {
    setState(() => _songoltuud.remove(s));
    s.too.dispose();
  }

  void _duusgakh() {
    setState(() => _shalgasan = true);
    if (_songoltuud.any((s) => s.aldaa != null)) return;
    Navigator.pop(context, _songoltuud.map((s) => s.baraa).toList());
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final dood = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: dood),
      child: Container(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.88),
        decoration: BoxDecoration(
          color: c.cardBackground,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SafeArea(
          top: false,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const SizedBox(height: 10),
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(color: c.border, borderRadius: BorderRadius.circular(2)),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
              child: Row(children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(color: c.brandGreen.withValues(alpha: 0.12), shape: BoxShape.circle),
                  child: Icon(Icons.task_alt_rounded, color: c.brandGreen, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Ажил дуусгах', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w500, color: c.primary)),
                    Text(widget.task.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 13.5, color: c.mutedForeground)),
                  ]),
                ),
              ]),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text('Зарцуулсан бараа материал',
                      style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w500, color: c.primary)),
                  const SizedBox(height: 4),
                  Text('Энэ ажилд ашигласан бараа материалаа сонгож тоо хэмжээг оруулна уу. Ашиглаагүй бол шууд дуусгана.',
                      style: TextStyle(fontSize: 12.5, color: c.mutedForeground)),
                  const SizedBox(height: 12),
                  for (final s in _songoltuud) _songoltMur(s, c),
                  _nemekhKheseg(c),
                ]),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
              child: Row(children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(context),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: c.mutedForeground,
                      side: BorderSide(color: c.border),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    child: const Text('Болих'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: ElevatedButton.icon(
                    onPressed: _duusgakh,
                    icon: const Icon(Icons.check_rounded, size: 20),
                    label: Text(_songoltuud.isEmpty ? 'Дуусгах' : 'Хадгалаад дуусгах'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: c.brandGreen,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
                    ),
                  ),
                ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _songoltMur(_Songolt s, AppColorScheme c) {
    final aldaa = _shalgasan || s.too.text.isNotEmpty ? s.aldaa : null;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
      decoration: BoxDecoration(
        color: c.secondary.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: aldaa != null ? c.destructive.withValues(alpha: 0.6) : c.border),
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(s.ner, style: TextStyle(fontSize: 14.5, color: c.primary)),
            const SizedBox(height: 2),
            Text('Үлдэгдэл: ${_too(s.deedToo)} ${s.negjNer}',
                style: TextStyle(fontSize: 12, color: c.mutedForeground)),
            if (aldaa != null) ...[
              const SizedBox(height: 2),
              Text(aldaa, style: TextStyle(fontSize: 12, color: c.destructive)),
            ],
          ]),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: 96,
          child: TextField(
            controller: s.too,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 15, color: c.primary),
            decoration: InputDecoration(
              isDense: true,
              hintText: '0',
              suffixText: s.negjNer,
              suffixStyle: TextStyle(fontSize: 11, color: c.mutedForeground),
              filled: true,
              fillColor: c.cardBackground,
              contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: c.border)),
              enabledBorder:
                  OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: c.border)),
              focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: c.brandGreen, width: 1.5)),
            ),
          ),
        ),
        IconButton(
          tooltip: 'Хасах',
          visualDensity: VisualDensity.compact,
          onPressed: () => _khasakh(s),
          icon: Icon(Icons.close_rounded, size: 20, color: c.mutedForeground),
        ),
      ]),
    );
  }

  Widget _nemekhKheseg(AppColorScheme c) {
    if (_achaallaj) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 16),
        child: Center(child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2))),
      );
    }
    if (_achaalakhAldaa != null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Text(_achaalakhAldaa!, style: TextStyle(fontSize: 13, color: c.destructive)),
      );
    }
    if (_baraanuud.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Text('Бараа материал бүртгэгдээгүй байна', style: TextStyle(fontSize: 13, color: c.mutedForeground)),
      );
    }

    if (!_jagsaaltNeelttei) {
      return Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          onPressed: () => setState(() => _jagsaaltNeelttei = true),
          icon: Icon(Icons.add_rounded, color: c.brandGreen),
          label: Text('Бараа материал нэмэх', style: TextStyle(color: c.brandGreen, fontSize: 14)),
        ),
      );
    }

    final jagsaalt = _shuugdsen;
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: c.border),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.all(8),
          child: TextField(
            controller: _khaikh,
            autofocus: true,
            style: TextStyle(fontSize: 14, color: c.primary),
            decoration: InputDecoration(
              isDense: true,
              hintText: 'Бараа хайх',
              prefixIcon: Icon(Icons.search_rounded, color: c.mutedForeground, size: 20),
              suffixIcon: IconButton(
                tooltip: 'Хаах',
                onPressed: () => setState(() {
                  _jagsaaltNeelttei = false;
                  _khaikh.clear();
                }),
                icon: Icon(Icons.close_rounded, size: 18, color: c.mutedForeground),
              ),
              filled: true,
              fillColor: c.secondary.withValues(alpha: 0.35),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
            ),
          ),
        ),
        ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 240),
          child: jagsaalt.isEmpty
              ? Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text('Илэрц олдсонгүй', style: TextStyle(fontSize: 13, color: c.mutedForeground)),
                )
              : ListView.separated(
                  shrinkWrap: true,
                  padding: const EdgeInsets.only(bottom: 6),
                  itemCount: jagsaalt.length,
                  separatorBuilder: (_, _) => Divider(height: 1, color: c.border.withValues(alpha: 0.6)),
                  itemBuilder: (_, i) {
                    final b = jagsaalt[i];
                    final s = _BaraaInfo(b);
                    final baigaa = s.deedToo > 0;
                    return ListTile(
                      dense: true,
                      enabled: baigaa,
                      onTap: baigaa ? () => _nemekh(b) : null,
                      title: Text(s.ner,
                          style: TextStyle(fontSize: 14, color: baigaa ? c.primary : c.mutedForeground)),
                      subtitle: Text(
                        baigaa ? 'Үлдэгдэл: ${_too(s.deedToo)} ${s.negjNer}' : 'Үлдэгдэлгүй',
                        style: TextStyle(fontSize: 12, color: baigaa ? c.mutedForeground : c.destructive),
                      ),
                      trailing: baigaa ? Icon(Icons.add_circle_outline_rounded, color: c.brandGreen) : null,
                    );
                  },
                ),
        ),
      ]),
    );
  }
}
