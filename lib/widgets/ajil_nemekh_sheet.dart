import 'package:flutter/material.dart';

import '../models/cleaning_task.dart';
import '../models/project_model.dart';
import '../services/irts_service.dart';
import '../services/project_service.dart';
import '../services/task_service.dart';
import '../theme/app_theme.dart';

// Ажил / Төсөл нэмэх цонх — вэбийн Ажил менежмент (tuluvluguu.js
// handleCreateTask, handleCreateProject)-тэй ижил талбар, payload.

const _brand = Color(0xFFF18F02);

/// "+" товч: Ажил эсвэл Төсөл нэмэхийг сонгоно. Шинэ зүйл нэмэгдсэн бол true.
Future<bool> showNemekhSongolt(
  BuildContext context, {
  required List<Project> tosluud,
  String? songosonTosol,
  DateTime? ognoo,
}) async {
  final c = context.colors;
  final songolt = await showModalBottomSheet<String>(
    context: context,
    backgroundColor: Colors.transparent,
    builder: (ctx) => _SheetKhurei(
      garchig: 'Нэмэх',
      icon: Icons.add_rounded,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        _SongoltMur(
          icon: Icons.task_alt_rounded,
          garchig: 'Ажил нэмэх',
          tailbar: 'Төсөлд шинэ ажил оноох',
          onTap: () => Navigator.pop(ctx, 'ajil'),
        ),
        Divider(height: 1, color: c.border),
        _SongoltMur(
          icon: Icons.folder_open_rounded,
          garchig: 'Төсөл нэмэх',
          tailbar: 'Ажлуудыг бүлэглэх шинэ төсөл',
          onTap: () => Navigator.pop(ctx, 'tosol'),
        ),
      ]),
    ),
  );
  if (!context.mounted || songolt == null) return false;
  if (songolt == 'tosol') return (await showTosolNemekhSheet(context)) != null;
  return showAjilNemekhSheet(context, tosluud: tosluud, songosonTosol: songosonTosol, ognoo: ognoo);
}

/// Төсөл нэмэх. Шинэ төслийн ID (амжилтгүй/болиулсан бол null).
Future<String?> showTosolNemekhSheet(BuildContext context, {String? anhniiNer}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _TosolNemekh(anhniiNer: anhniiNer),
  );
}

/// Ажил нэмэх. Хадгалсан бол true.
Future<bool> showAjilNemekhSheet(
  BuildContext context, {
  required List<Project> tosluud,
  String? songosonTosol,
  DateTime? ognoo,
}) async {
  final r = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _AjilNemekh(tosluud: tosluud, songosonTosol: songosonTosol, ognoo: ognoo),
  );
  return r == true;
}

// ── Төсөл ──

class _TosolNemekh extends StatefulWidget {
  const _TosolNemekh({this.anhniiNer});
  final String? anhniiNer;
  @override
  State<_TosolNemekh> createState() => _TosolNemekhState();
}

class _TosolNemekhState extends State<_TosolNemekh> {
  late final _ner = TextEditingController(text: widget.anhniiNer ?? '');
  final _tailbar = TextEditingController();
  bool _khadgalj = false;
  String? _aldaa;

  @override
  void dispose() {
    _ner.dispose();
    _tailbar.dispose();
    super.dispose();
  }

  Future<void> _khadgalakh() async {
    if (_ner.text.trim().isEmpty) {
      setState(() => _aldaa = 'Төслийн нэр оруулна уу');
      return;
    }
    setState(() {
      _khadgalj = true;
      _aldaa = null;
    });
    final (id, aldaa) = await ProjectService.uusgekh(ner: _ner.text, tailbar: _tailbar.text);
    if (!mounted) return;
    if (aldaa != null) {
      setState(() {
        _khadgalj = false;
        _aldaa = aldaa;
      });
      return;
    }
    Navigator.pop(context, id ?? '');
  }

  @override
  Widget build(BuildContext context) {
    return _SheetKhurei(
      garchig: 'Төсөл нэмэх',
      icon: Icons.folder_open_rounded,
      khadgalakh: _khadgalakh,
      khadgalj: _khadgalj,
      aldaa: _aldaa,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _Talbar(ner: 'Төслийн нэр', child: _Orolt(controller: _ner, hint: 'Жишээ: 3-р давхрын засвар', autofocus: true)),
        _Talbar(ner: 'Тайлбар', child: _Orolt(controller: _tailbar, hint: 'Сонголттой', mur: 2)),
      ]),
    );
  }
}

// ── Ажил ──

class _AjilNemekh extends StatefulWidget {
  const _AjilNemekh({required this.tosluud, this.songosonTosol, this.ognoo});
  final List<Project> tosluud;
  final String? songosonTosol;
  final DateTime? ognoo;
  @override
  State<_AjilNemekh> createState() => _AjilNemekhState();
}

class _AjilNemekhState extends State<_AjilNemekh> {
  late List<Project> _tosluud = [...widget.tosluud];
  String? _tosol;
  final _ner = TextEditingController();
  final _tailbar = TextEditingController();
  final _bairshil = TextEditingController();
  String _zereglel = 'engiin';
  late DateTime _ekhOgnoo;
  late DateTime _tugOgnoo;
  late TimeOfDay _ekhTsag;
  late TimeOfDay _tugTsag;
  bool _butenOdor = false;
  String? _khariutsagch;
  final Set<String> _ajiltnuud = {};
  int _onTimeScore = 10;
  int _overdueScore = 5;

  List<Map<String, dynamic>> _bukhAjiltan = [];
  bool _ajiltanAchaallaj = true;
  bool _khadgalj = false;
  String? _aldaa;

  @override
  void initState() {
    super.initState();
    final udur = widget.ognoo ?? DateTime.now();
    _ekhOgnoo = DateTime(udur.year, udur.month, udur.day);
    _tugOgnoo = _ekhOgnoo;
    _tosol = widget.songosonTosol != null && widget.songosonTosol != 'all'
        ? widget.songosonTosol
        : (_tosluud.length == 1 ? _tosluud.first.id : null);
    _tsagShinechlekh();
    IrtsService.barilgaBelduulye().then((_) {
      if (mounted) setState(_tsagShinechlekh);
    });
    IrtsService.bukhAjiltnuud().then((l) {
      if (mounted) setState(() {
        _bukhAjiltan = l;
        _ajiltanAchaallaj = false;
      });
    }).catchError((_) {
      if (mounted) setState(() => _ajiltanAchaallaj = false);
    });
  }

  bool _tsagGaraar = false;

  /// Эхлэх/дуусах цаг — салбарын тохиргооны ажлын цаг (вэбтэй адил)
  void _tsagShinechlekh() {
    if (_tsagGaraar) return;
    final a = CleaningTask.ajilTsagAvya(_ekhOgnoo);
    _ekhTsag = a.ekh;
    _tugTsag = a.tug;
  }

  @override
  void dispose() {
    _ner.dispose();
    _tailbar.dispose();
    _bairshil.dispose();
    super.dispose();
  }

  String _ajiltniiNer(String id) {
    final a = _bukhAjiltan.where((x) => x['_id']?.toString() == id).firstOrNull;
    return (a?['ner'] ?? a?['nevtrekhNer'] ?? '—').toString();
  }

  String _t(TimeOfDay t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
  String _d(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /// Монголын цагаар (UTC+8) өгсөн огноо, цагийг ISO (UTC) болгоно — утасны
  /// цагийн бүсээс хамаарахгүй
  String _iso(DateTime d, int h, int m) =>
      DateTime.utc(d.year, d.month, d.day, h, m).subtract(const Duration(hours: 8)).toIso8601String();

  Future<void> _ognooSongokh(bool ekh) async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: ekh ? _ekhOgnoo : _tugOgnoo,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 2, 12, 31),
    );
    if (d == null) return;
    setState(() {
      if (ekh) {
        _ekhOgnoo = d;
        if (_tugOgnoo.isBefore(d)) _tugOgnoo = d;
        _tsagShinechlekh();
      } else {
        _tugOgnoo = d.isBefore(_ekhOgnoo) ? _ekhOgnoo : d;
      }
    });
  }

  Future<void> _tsagSongokh(bool ekh) async {
    final t = await showTimePicker(
      context: context,
      initialTime: ekh ? _ekhTsag : _tugTsag,
      builder: (ctx, child) =>
          MediaQuery(data: MediaQuery.of(ctx).copyWith(alwaysUse24HourFormat: true), child: child!),
    );
    if (t == null) return;
    setState(() {
      _tsagGaraar = true;
      ekh ? _ekhTsag = t : _tugTsag = t;
    });
  }

  Future<void> _ajiltanSongokh() async {
    final songoson = await showModalBottomSheet<Set<String>>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _AjiltanSongolt(bukh: _bukhAjiltan, songoson: _ajiltnuud),
    );
    if (songoson != null) {
      setState(() {
        _ajiltnuud
          ..clear()
          ..addAll(songoson);
      });
    }
  }

  Future<void> _shineTosol() async {
    final id = await showTosolNemekhSheet(context);
    if (id == null || !mounted) return;
    final shine = await ProjectService.myProjects();
    if (!mounted) return;
    setState(() {
      _tosluud = shine;
      if (id.isNotEmpty) _tosol = id;
    });
  }

  Future<void> _khadgalakh() async {
    String? aldaa;
    if (_tosol == null) aldaa = 'Төсөл сонгоно уу';
    if (_ner.text.trim().isEmpty) aldaa ??= 'Ажлын нэр оруулна уу';
    final ekhMin = _ekhTsag.hour * 60 + _ekhTsag.minute;
    final tugMin = _tugTsag.hour * 60 + _tugTsag.minute;
    if (!_butenOdor && _ekhOgnoo == _tugOgnoo && tugMin <= ekhMin) {
      aldaa ??= 'Дуусах цаг эхлэх цагаас хойш байх ёстой';
    }
    if (aldaa != null) {
      setState(() => _aldaa = aldaa);
      return;
    }
    setState(() {
      _khadgalj = true;
      _aldaa = null;
    });
    final ekhlekh = _butenOdor ? _iso(_ekhOgnoo, 0, 0) : _iso(_ekhOgnoo, _ekhTsag.hour, _ekhTsag.minute);
    final duusakh = _butenOdor ? _iso(_tugOgnoo, 23, 59) : _iso(_tugOgnoo, _tugTsag.hour, _tugTsag.minute);
    final res = await TaskService.uusgekh({
      'projectId': _tosol,
      'ner': _ner.text.trim(),
      'tailbar': _tailbar.text.trim(),
      'zereglel': _zereglel,
      'tuluv': 'shine',
      'hariutsagchId': _khariutsagch,
      'ajiltnuud': _ajiltnuud.toList(),
      'ekhlekhTsag': ekhlekh,
      'duusakhTsag': duusakh,
      'ekhlekhMinute': _butenOdor ? 0 : ekhMin,
      'duusakhMinute': _butenOdor ? 1440 : tugMin,
      'khugatsaaDuusakhOgnoo': duusakh,
      'ekhlekhOgnoo': ekhlekh,
      'duusakhOgnoo': duusakh,
      'isDay': _butenOdor,
      'isLoop': false,
      'loopWeekdaysOnly': false,
      'bairshil': _bairshil.text.trim(),
      'davkhar': '',
      'onTimeScore': _onTimeScore,
      'overdueScore': _overdueScore,
      'onoo': _onTimeScore,
      'baraa': <dynamic>[],
      'zurag': <dynamic>[],
    });
    if (!mounted) return;
    if (res != null) {
      setState(() {
        _khadgalj = false;
        _aldaa = res;
      });
      return;
    }
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ajiltanSongolt = [
      for (final a in _bukhAjiltan)
        DropdownMenuItem<String>(
          value: a['_id']?.toString(),
          child: Text((a['ner'] ?? a['nevtrekhNer'] ?? '—').toString(), overflow: TextOverflow.ellipsis),
        ),
    ];
    return _SheetKhurei(
      garchig: 'Ажил нэмэх',
      icon: Icons.task_alt_rounded,
      khadgalakh: _khadgalakh,
      khadgalj: _khadgalj,
      aldaa: _aldaa,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _Talbar(
          ner: 'Төсөл',
          child: Row(children: [
            Expanded(
              child: _Songogch<String>(
                value: _tosluud.any((p) => p.id == _tosol) ? _tosol : null,
                hint: _tosluud.isEmpty ? 'Төсөл алга — шинээр нэмнэ үү' : 'Төсөл сонгох',
                items: [
                  for (final p in _tosluud)
                    DropdownMenuItem(value: p.id, child: Text(p.ner, overflow: TextOverflow.ellipsis)),
                ],
                onChanged: (v) => setState(() => _tosol = v),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filledTonal(
              tooltip: 'Шинэ төсөл',
              onPressed: _shineTosol,
              style: IconButton.styleFrom(backgroundColor: _brand.withValues(alpha: 0.12), foregroundColor: _brand),
              icon: const Icon(Icons.create_new_folder_outlined, size: 20),
            ),
          ]),
        ),
        _Talbar(ner: 'Ажлын нэр', child: _Orolt(controller: _ner, hint: 'Жишээ: Цонх угаах')),
        _Talbar(ner: 'Тайлбар', child: _Orolt(controller: _tailbar, hint: 'Сонголттой', mur: 2)),
        _Talbar(
          ner: 'Зэрэглэл',
          child: Wrap(spacing: 8, runSpacing: 8, children: [
            for (final (k, v) in const [('baga', 'Бага'), ('engiin', 'Энгийн'), ('yaraltai', 'Яаралтай'), ('nen yaraltai', 'Нэн яаралтай')])
              ChoiceChip(
                label: Text(v),
                selected: _zereglel == k,
                onSelected: (_) => setState(() => _zereglel = k),
                selectedColor: _brand.withValues(alpha: 0.16),
                labelStyle: TextStyle(color: _zereglel == k ? _brand : c.primary, fontSize: 13),
                side: BorderSide(color: _zereglel == k ? _brand : c.border),
                showCheckmark: false,
              ),
          ]),
        ),
        _Talbar(
          ner: 'Огноо',
          child: Row(children: [
            Expanded(child: _Tovch(text: _d(_ekhOgnoo), icon: Icons.event_rounded, onTap: () => _ognooSongokh(true))),
            Padding(padding: const EdgeInsets.symmetric(horizontal: 6), child: Text('–', style: TextStyle(color: c.mutedForeground))),
            Expanded(child: _Tovch(text: _d(_tugOgnoo), icon: Icons.event_rounded, onTap: () => _ognooSongokh(false))),
          ]),
        ),
        SwitchListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          dense: true,
          value: _butenOdor,
          activeColor: _brand,
          onChanged: (v) => setState(() => _butenOdor = v),
          title: Text('Бүтэн өдөр', style: TextStyle(fontSize: 14, color: c.primary)),
        ),
        if (!_butenOdor)
          _Talbar(
            ner: 'Цаг',
            child: Row(children: [
              Expanded(child: _Tovch(text: _t(_ekhTsag), icon: Icons.schedule_rounded, onTap: () => _tsagSongokh(true))),
              Padding(padding: const EdgeInsets.symmetric(horizontal: 6), child: Text('–', style: TextStyle(color: c.mutedForeground))),
              Expanded(child: _Tovch(text: _t(_tugTsag), icon: Icons.schedule_rounded, onTap: () => _tsagSongokh(false))),
            ]),
          ),
        _Talbar(
          ner: 'Хариуцагч',
          child: _ajiltanAchaallaj
              ? const LinearProgressIndicator(color: _brand, minHeight: 2)
              : _Songogch<String>(
                  value: _khariutsagch,
                  hint: 'Сонгох',
                  items: ajiltanSongolt,
                  onChanged: (v) => setState(() => _khariutsagch = v),
                ),
        ),
        _Talbar(
          ner: 'Ажилтнууд',
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (_ajiltnuud.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Wrap(spacing: 6, runSpacing: 6, children: [
                  for (final id in _ajiltnuud)
                    InputChip(
                      label: Text(_ajiltniiNer(id), style: const TextStyle(fontSize: 12.5, color: Color(0xFFB45309))),
                      backgroundColor: const Color(0xFFFFF3DF),
                      side: BorderSide.none,
                      deleteIconColor: const Color(0xFFB45309),
                      onDeleted: () => setState(() => _ajiltnuud.remove(id)),
                    ),
                ]),
              ),
            _Tovch(
              text: _ajiltnuud.isEmpty ? 'Ажилтан нэмэх' : 'Ажилтан засах (${_ajiltnuud.length})',
              icon: Icons.group_add_rounded,
              onTap: _ajiltanAchaallaj ? null : _ajiltanSongokh,
            ),
          ]),
        ),
        _Talbar(ner: 'Байршил', child: _Orolt(controller: _bairshil, hint: 'Сонголттой')),
        _Talbar(
          ner: 'Оноо',
          child: Row(children: [
            Expanded(child: _OnooSongolt(ner: 'Хугацаандаа', utga: _onTimeScore, onChanged: (v) => setState(() => _onTimeScore = v))),
            const SizedBox(width: 10),
            Expanded(child: _OnooSongolt(ner: 'Хэтэрвэл', utga: _overdueScore, onChanged: (v) => setState(() => _overdueScore = v))),
          ]),
        ),
      ]),
    );
  }
}

class _AjiltanSongolt extends StatefulWidget {
  const _AjiltanSongolt({required this.bukh, required this.songoson});
  final List<Map<String, dynamic>> bukh;
  final Set<String> songoson;
  @override
  State<_AjiltanSongolt> createState() => _AjiltanSongoltState();
}

class _AjiltanSongoltState extends State<_AjiltanSongolt> {
  late final Set<String> _s = {...widget.songoson};
  String _khaikh = '';

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final jagsaalt = widget.bukh.where((a) {
      final ner = (a['ner'] ?? a['nevtrekhNer'] ?? '').toString().toLowerCase();
      return _khaikh.isEmpty || ner.contains(_khaikh.toLowerCase());
    }).toList();
    return Container(
      constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.8),
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      decoration: BoxDecoration(color: c.cardBackground, borderRadius: const BorderRadius.vertical(top: Radius.circular(24))),
      child: SafeArea(
        top: false,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 12, 8),
            child: Row(children: [
              Expanded(child: Text('Ажилтан сонгох', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500, color: c.primary))),
              TextButton(
                onPressed: () => Navigator.pop(context, _s),
                style: TextButton.styleFrom(foregroundColor: _brand),
                child: Text('Болсон (${_s.length})'),
              ),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextField(
              onChanged: (v) => setState(() => _khaikh = v),
              decoration: _oroltDekor(c, 'Хайх').copyWith(prefixIcon: const Icon(Icons.search_rounded, size: 20)),
            ),
          ),
          const SizedBox(height: 6),
          Flexible(
            child: ListView.builder(
              shrinkWrap: true,
              itemCount: jagsaalt.length,
              itemBuilder: (_, i) {
                final a = jagsaalt[i];
                final id = a['_id']?.toString() ?? '';
                return CheckboxListTile(
                  value: _s.contains(id),
                  activeColor: _brand,
                  dense: true,
                  title: Text((a['ner'] ?? a['nevtrekhNer'] ?? '—').toString(), style: TextStyle(fontSize: 14, color: c.primary)),
                  subtitle: (a['albanTushaal'] ?? '').toString().isNotEmpty
                      ? Text(a['albanTushaal'].toString(), style: TextStyle(fontSize: 12, color: c.mutedForeground))
                      : null,
                  onChanged: (v) => setState(() => v == true ? _s.add(id) : _s.remove(id)),
                );
              },
            ),
          ),
        ]),
      ),
    );
  }
}

// ── Нийтлэг хэсгүүд ──

InputDecoration _oroltDekor(AppColorScheme c, String hint) => InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(color: c.mutedForeground, fontSize: 14),
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: c.border)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: c.border)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: _brand)),
    );

class _SheetKhurei extends StatelessWidget {
  const _SheetKhurei({
    required this.garchig,
    required this.icon,
    required this.child,
    this.khadgalakh,
    this.khadgalj = false,
    this.aldaa,
  });
  final String garchig;
  final IconData icon;
  final Widget child;
  final VoidCallback? khadgalakh;
  final bool khadgalj;
  final String? aldaa;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.9),
        decoration: BoxDecoration(color: c.cardBackground, borderRadius: const BorderRadius.vertical(top: Radius.circular(24))),
        child: SafeArea(
          top: false,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const SizedBox(height: 10),
            Center(
              child: Container(width: 40, height: 4, decoration: BoxDecoration(color: c.border, borderRadius: BorderRadius.circular(2))),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 6),
              child: Row(children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(color: _brand.withValues(alpha: 0.12), shape: BoxShape.circle),
                  child: Icon(icon, color: _brand, size: 20),
                ),
                const SizedBox(width: 12),
                Text(garchig, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w500, color: c.primary)),
              ]),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
                child: child,
              ),
            ),
            if (aldaa != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
                child: Text(aldaa!, style: TextStyle(color: c.destructive, fontSize: 13)),
              ),
            if (khadgalakh != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 6, 20, 12),
                child: Row(children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: khadgalj ? null : () => Navigator.pop(context),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: c.primary,
                        side: BorderSide(color: c.border),
                        shape: const StadiumBorder(),
                        minimumSize: const Size(0, 46),
                      ),
                      child: const Text('Болих'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      onPressed: khadgalj ? null : khadgalakh,
                      style: FilledButton.styleFrom(
                        backgroundColor: _brand,
                        shape: const StadiumBorder(),
                        minimumSize: const Size(0, 46),
                      ),
                      child: khadgalj
                          ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : const Text('Хадгалах'),
                    ),
                  ),
                ]),
              )
            else
              const SizedBox(height: 12),
          ]),
        ),
      ),
    );
  }
}

class _Talbar extends StatelessWidget {
  const _Talbar({required this.ner, required this.child});
  final String ner;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(ner, style: TextStyle(fontSize: 12.5, color: c.mutedForeground)),
        const SizedBox(height: 6),
        child,
      ]),
    );
  }
}

class _Orolt extends StatelessWidget {
  const _Orolt({required this.controller, required this.hint, this.mur = 1, this.autofocus = false});
  final TextEditingController controller;
  final String hint;
  final int mur;
  final bool autofocus;
  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return TextField(
      controller: controller,
      autofocus: autofocus,
      minLines: mur,
      maxLines: mur == 1 ? 1 : 4,
      style: TextStyle(fontSize: 14.5, color: c.primary),
      decoration: _oroltDekor(c, hint),
    );
  }
}

class _Songogch<T> extends StatelessWidget {
  const _Songogch({required this.value, required this.hint, required this.items, required this.onChanged});
  final T? value;
  final String hint;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T?> onChanged;
  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return DropdownButtonFormField<T>(
      value: value,
      isExpanded: true,
      items: items,
      onChanged: onChanged,
      hint: Text(hint, style: TextStyle(color: c.mutedForeground, fontSize: 14)),
      style: TextStyle(fontSize: 14.5, color: c.primary),
      dropdownColor: c.cardBackground,
      decoration: _oroltDekor(c, hint),
    );
  }
}

class _Tovch extends StatelessWidget {
  const _Tovch({required this.text, required this.icon, required this.onTap});
  final String text;
  final IconData icon;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(border: Border.all(color: c.border), borderRadius: BorderRadius.circular(12)),
        child: Row(children: [
          Icon(icon, size: 18, color: _brand),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 14.5, color: c.primary, fontFeatures: const [FontFeature.tabularFigures()])),
          ),
        ]),
      ),
    );
  }
}

class _OnooSongolt extends StatelessWidget {
  const _OnooSongolt({required this.ner, required this.utga, required this.onChanged});
  final String ner;
  final int utga;
  final ValueChanged<int> onChanged;
  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 6, 4, 6),
      decoration: BoxDecoration(border: Border.all(color: c.border), borderRadius: BorderRadius.circular(12)),
      child: Row(children: [
        Expanded(child: Text(ner, style: TextStyle(fontSize: 13, color: c.mutedForeground))),
        IconButton(
          visualDensity: VisualDensity.compact,
          onPressed: utga > 0 ? () => onChanged(utga - 1) : null,
          icon: const Icon(Icons.remove_rounded, size: 18),
        ),
        Text('$utga', style: TextStyle(fontSize: 15, color: c.primary, fontFeatures: const [FontFeature.tabularFigures()])),
        IconButton(
          visualDensity: VisualDensity.compact,
          onPressed: utga < 10 ? () => onChanged(utga + 1) : null,
          icon: const Icon(Icons.add_rounded, size: 18),
        ),
      ]),
    );
  }
}

class _SongoltMur extends StatelessWidget {
  const _SongoltMur({required this.icon, required this.garchig, required this.tailbar, required this.onTap});
  final IconData icon;
  final String garchig;
  final String tailbar;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ListTile(
      onTap: onTap,
      contentPadding: EdgeInsets.zero,
      leading: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(color: _brand.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(12)),
        child: Icon(icon, color: _brand, size: 22),
      ),
      title: Text(garchig, style: TextStyle(fontSize: 15, color: c.primary)),
      subtitle: Text(tailbar, style: TextStyle(fontSize: 12.5, color: c.mutedForeground)),
      trailing: Icon(Icons.chevron_right_rounded, color: c.mutedForeground),
    );
  }
}
