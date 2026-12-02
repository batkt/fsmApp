import 'package:flutter/material.dart';

import '../models/project_model.dart';
import '../models/task_model.dart';
import '../services/irts_service.dart';
import '../services/project_service.dart';
import '../services/socket_service.dart';
import '../services/task_service.dart';
import '../services/timezone_service.dart';
import '../theme/app_theme.dart';
import '../widgets/ajil_nemekh_sheet.dart';
import '../widgets/app_toast.dart';
import '../widgets/gradient_tolgoi.dart';
import '../widgets/medegdel_khonkh.dart';

const _brand = Color(0xFFF18F02);

/// Admin-ий "Даалгавар" хуудас: календарь/шүүлтүүргүй. Зөвхөн ажил, төсөл
/// нэмэх, ажилтнуудад оноосон ажлын төлөв (дууссан эсэх) харах, дууссан
/// ажилд оноо өгөх (вэбийн OnooOgokhTsonkh-тэй ижил).
class AdminAjilScreen extends StatefulWidget {
  const AdminAjilScreen({super.key});
  @override
  State<AdminAjilScreen> createState() => _AdminAjilScreenState();
}

enum _Bulag { onooKhuleej, khetersen, khiigdej, khuleegdej, duussan }

class _AdminAjilScreenState extends State<AdminAjilScreen> {
  List<ApiTask> _ajluud = [];
  List<Project> _tosluud = [];
  Map<String, String> _tosliinNer = {};
  Map<String, String> _ajiltniiNer = {};
  bool _achaallaj = true;

  /// Дууссан ажлаас зөвхөн сүүлийн 30 хоногийнхыг харуулна
  static const _duussanKhonog = 30;

  @override
  void initState() {
    super.initState();
    _achaallaya();
    SocketService.connect();
    SocketService.onTaskCreated(_socketShinechlel);
    SocketService.onTaskUpdated(_socketShinechlel);
  }

  @override
  void dispose() {
    SocketService.offTaskCreated(_socketShinechlel);
    SocketService.offTaskUpdated(_socketShinechlel);
    super.dispose();
  }

  void _socketShinechlel(Map<String, dynamic> _) {
    if (mounted) _achaallaya(chimeegui: true);
  }

  Future<void> _achaallaya({bool chimeegui = false}) async {
    if (!chimeegui) setState(() => _achaallaj = true);
    final r = await Future.wait([
      TaskService.myTasks(),
      ProjectService.myProjects(),
      IrtsService.bukhAjiltnuud().catchError((_) => <Map<String, dynamic>>[]),
    ]);
    if (!mounted) return;
    final tosluud = r[1] as List<Project>;
    final ajiltnuud = r[2] as List<Map<String, dynamic>>;
    setState(() {
      _ajluud = r[0] as List<ApiTask>;
      _tosluud = tosluud;
      _tosliinNer = {for (final p in tosluud) p.id: p.ner};
      _ajiltniiNer = {
        for (final a in ajiltnuud)
          (a['_id'] ?? '').toString(): (a['ner'] ?? a['nevtrekhNer'] ?? '').toString(),
      };
      _achaallaj = false;
    });
  }

  Future<void> _nemekh() async {
    final nemsen = await showNemekhSongolt(context, tosluud: _tosluud);
    if (!nemsen || !mounted) return;
    AppToast.show(context, 'Амжилттай нэмэгдлээ', icon: Icons.check_circle_rounded);
    await _achaallaya(chimeegui: true);
  }

  DateTime _mgl(DateTime d) => TimezoneService.toMongoliaTime(d.toUtc());

  bool _onooKhuleej(ApiTask t) => t.tuluv == 'duussan' && (t.onooson == null || t.onoosonAutoEsekh);

  bool _khetersen(ApiTask t) {
    if (t.tuluv == 'duussan') return false;
    if (t.tuluv == 'khugatsaa khetersen') return true;
    final kh = t.duusakhKhugatsaa;
    return kh != null && DateTime.now().isAfter(kh);
  }

  _Bulag _bulag(ApiTask t) {
    if (t.tuluv == 'duussan') return _onooKhuleej(t) ? _Bulag.onooKhuleej : _Bulag.duussan;
    if (_khetersen(t)) return _Bulag.khetersen;
    if (t.tuluv == 'khiigdej bui' || t.tuluv == 'shalga') return _Bulag.khiigdej;
    return _Bulag.khuleegdej;
  }

  Map<_Bulag, List<ApiTask>> get _bulguudAvya {
    final hil = DateTime.now().subtract(const Duration(days: _duussanKhonog));
    final m = {for (final b in _Bulag.values) b: <ApiTask>[]};
    for (final t in _ajluud) {
      if (t.tuluv == 'duussan') {
        final d = t.duussanOgnoo ?? t.updatedAt;
        if (d != null && d.isBefore(hil)) continue;
      }
      m[_bulag(t)]!.add(t);
    }
    DateTime erembe(ApiTask t) => t.duussanOgnoo ?? t.duusakhKhugatsaa ?? t.createdAt ?? DateTime(2000);
    for (final e in m.entries) {
      e.value.sort((a, b) => e.key == _Bulag.duussan || e.key == _Bulag.onooKhuleej
          ? erembe(b).compareTo(erembe(a))
          : erembe(a).compareTo(erembe(b)));
    }
    return m;
  }

  static const _bulgiinNer = {
    _Bulag.onooKhuleej: 'Оноо өгөх',
    _Bulag.khetersen: 'Хугацаа хэтэрсэн',
    _Bulag.khiigdej: 'Хийгдэж байна',
    _Bulag.khuleegdej: 'Хүлээгдэж буй',
    _Bulag.duussan: 'Дууссан',
  };

  Color _bulgiinUngu(_Bulag b, AppColorScheme c) => switch (b) {
        _Bulag.onooKhuleej => _brand,
        _Bulag.khetersen => c.destructive,
        _Bulag.khiigdej => const Color(0xFF2563EB),
        _Bulag.khuleegdej => const Color(0xFF7C3AED),
        _Bulag.duussan => c.success,
      };

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final bulguud = _bulguudAvya;
    final niit = bulguud.values.fold<int>(0, (s, l) => s + l.length);
    return Scaffold(
      appBar: GradientTolgoi(
        garchig: 'Даалгавар',
        khonkh: false,
        uildluud: [
          GradientTolgoi.tovch(icon: Icons.add_rounded, tailbar: 'Ажил / Төсөл нэмэх', onPressed: _nemekh),
          const MedegdelKhonkh(tsagaanDeer: false),
        ],
      ),
      body: RefreshIndicator(
        color: _brand,
        onRefresh: () => _achaallaya(chimeegui: true),
        child: _achaallaj
            ? ListView(children: const [
                SizedBox(height: 160),
                Center(child: CircularProgressIndicator(color: _brand)),
              ])
            : ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                children: [
                  _toim(bulguud, c),
                  const SizedBox(height: 16),
                  if (niit == 0)
                    Padding(
                      padding: const EdgeInsets.only(top: 60),
                      child: Column(children: [
                        Icon(Icons.assignment_outlined, size: 48, color: c.mutedForeground),
                        const SizedBox(height: 8),
                        Text('Ажил алга байна', style: TextStyle(fontSize: 14, color: c.mutedForeground)),
                        const SizedBox(height: 12),
                        OutlinedButton.icon(
                          onPressed: _nemekh,
                          icon: const Icon(Icons.add_rounded, color: _brand),
                          label: const Text('Ажил нэмэх', style: TextStyle(fontSize: 14, color: _brand)),
                        ),
                      ]),
                    ),
                  for (final b in _Bulag.values)
                    if (bulguud[b]!.isNotEmpty) ...[
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8, top: 4),
                        child: Row(children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(color: _bulgiinUngu(b, c), shape: BoxShape.circle),
                          ),
                          const SizedBox(width: 8),
                          Text(_bulgiinNer[b]!, style: TextStyle(fontSize: 16, color: c.primary)),
                          const SizedBox(width: 6),
                          Text('${bulguud[b]!.length}', style: TextStyle(fontSize: 14, color: c.mutedForeground)),
                          if (b == _Bulag.duussan) ...[
                            const Spacer(),
                            Text('сүүлийн $_duussanKhonog хоног',
                                style: TextStyle(fontSize: 12, color: c.mutedForeground)),
                          ],
                        ]),
                      ),
                      for (final t in bulguud[b]!) _kart(t, b, c),
                      const SizedBox(height: 12),
                    ],
                ],
              ),
      ),
    );
  }

  /// Дээд талын товч тоо: хэдэн ажил дуусаагүй, дууссан, оноо хүлээж буй
  Widget _toim(Map<_Bulag, List<ApiTask>> b, AppColorScheme c) {
    final duusaagui = b[_Bulag.khetersen]!.length + b[_Bulag.khiigdej]!.length + b[_Bulag.khuleegdej]!.length;
    final duussan = b[_Bulag.duussan]!.length + b[_Bulag.onooKhuleej]!.length;
    Widget kh(String ner, int too, Color ungu) => Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
            decoration: BoxDecoration(
              color: c.cardBackground,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: c.border),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('$too', style: TextStyle(fontSize: 20, color: ungu)),
              const SizedBox(height: 2),
              Text(ner, maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, color: c.mutedForeground)),
            ]),
          ),
        );
    return Row(children: [
      kh('Дуусаагүй', duusaagui, const Color(0xFF2563EB)),
      const SizedBox(width: 8),
      kh('Дууссан', duussan, c.success),
      const SizedBox(width: 8),
      kh('Оноо хүлээж буй', b[_Bulag.onooKhuleej]!.length, _brand),
    ]);
  }

  String _ognoo(DateTime d) {
    final m = _mgl(d);
    String p(int v) => v.toString().padLeft(2, '0');
    return '${p(m.month)}-${p(m.day)} ${p(m.hour)}:${p(m.minute)}';
  }

  Widget _kart(ApiTask t, _Bulag b, AppColorScheme c) {
    final ungu = _bulgiinUngu(b, c);
    final ajiltnuud = {t.hariutsagchId, ...t.ajiltnuud}.where((e) => e.isNotEmpty).toList();
    final kh = t.duusakhKhugatsaa;
    final duussan = t.tuluv == 'duussan';
    final tosol = _tosliinNer[t.projectId];
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: c.cardBackground,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: duussan ? () => _onooOgokh(t) : null,
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border(left: BorderSide(color: ungu, width: 3)),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(t.ner, maxLines: 2, overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 14, color: c.primary)),
                    const SizedBox(height: 2),
                    Text([t.taskId, ?tosol].where((e) => e.isNotEmpty).join(' · '),
                        maxLines: 1, overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12, color: c.mutedForeground)),
                  ]),
                ),
                const SizedBox(width: 8),
                _tuluvShoshgo(b, ungu),
              ]),
              if (ajiltnuud.isNotEmpty) ...[
                const SizedBox(height: 8),
                Wrap(spacing: 6, runSpacing: 4, children: [
                  for (final id in ajiltnuud)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: _brand.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Text(
                        (_ajiltniiNer[id]?.isNotEmpty ?? false) ? _ajiltniiNer[id]! : 'Ажилтан',
                        style: const TextStyle(fontSize: 12, color: Color(0xFFB45309)),
                      ),
                    ),
                ]),
              ],
              const SizedBox(height: 8),
              Row(children: [
                Expanded(
                  child: Wrap(spacing: 10, runSpacing: 2, children: [
                    if (kh != null)
                      Text('Хугацаа: ${_ognoo(kh)}', style: TextStyle(fontSize: 12, color: c.mutedForeground)),
                    if (duussan && t.duussanOgnoo != null)
                      Text('Дууссан: ${_ognoo(t.duussanOgnoo!)}',
                          style: TextStyle(fontSize: 12, color: c.mutedForeground)),
                    if (duussan && kh != null)
                      Text(t.khetersenDuussan ? 'Хэтэрсэн' : 'Хугацаандаа',
                          style: TextStyle(fontSize: 12, color: t.khetersenDuussan ? c.destructive : c.success)),
                  ]),
                ),
                if (duussan) _onooKheseg(t, c),
              ]),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _tuluvShoshgo(_Bulag b, Color ungu) {
    final ner = b == _Bulag.onooKhuleej ? 'Дууссан' : _bulgiinNer[b]!;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: ungu.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(99)),
      child: Text(ner, style: TextStyle(fontSize: 12, color: ungu)),
    );
  }

  Widget _onooKheseg(ApiTask t, AppColorScheme c) {
    if (t.onooson != null && !t.onoosonAutoEsekh) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(border: Border.all(color: _brand), borderRadius: BorderRadius.circular(99)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.star_rounded, size: 16, color: _brand),
          const SizedBox(width: 2),
          Text('${_too(t.onooson!)}/10', style: const TextStyle(fontSize: 14, color: _brand)),
        ]),
      );
    }
    return FilledButton(
      onPressed: () => _onooOgokh(t),
      style: FilledButton.styleFrom(
        backgroundColor: _brand,
        foregroundColor: Colors.white,
        minimumSize: const Size(0, 32),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(99)),
      ),
      child: const Text('Оноо өгөх', style: TextStyle(fontSize: 14)),
    );
  }

  String _too(double v) => v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(1);

  Future<void> _onooOgokh(ApiTask t) async {
    final khadgalsan = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _OnooSheet(task: t, ajiltniiNer: _ajiltniiNer),
    );
    if (khadgalsan == true && mounted) {
      AppToast.show(context, 'Оноо хадгалагдлаа', icon: Icons.check_circle_rounded);
      await _achaallaya(chimeegui: true);
    }
  }
}

/// Дууссан даалгаварт 0–10 оноо + тайлбар өгөх (вэбийн OnooOgokhTsonkh)
class _OnooSheet extends StatefulWidget {
  const _OnooSheet({required this.task, required this.ajiltniiNer});
  final ApiTask task;
  final Map<String, String> ajiltniiNer;
  @override
  State<_OnooSheet> createState() => _OnooSheetState();
}

class _OnooSheetState extends State<_OnooSheet> {
  int? _onoo;
  late final TextEditingController _tailbar;
  bool _khadgalj = false;
  String? _aldaa;

  @override
  void initState() {
    super.initState();
    final t = widget.task;
    // Өмнө өгсөн оноо, эсвэл төлөвлөгөөний санал (хугацаандаа/хэтэрсэн)
    final sanal = t.khetersenDuussan ? t.overdueScore : t.onTimeScore;
    _onoo = (t.onooson ?? sanal)?.round();
    _tailbar = TextEditingController(text: t.onoosonAutoEsekh ? '' : (t.onoosonTailbar ?? ''));
  }

  @override
  void dispose() {
    _tailbar.dispose();
    super.dispose();
  }

  Future<void> _khadgalakh() async {
    if (_onoo == null) return;
    setState(() {
      _khadgalj = true;
      _aldaa = null;
    });
    final aldaa = await TaskService.onooOgokh(widget.task.id, _onoo!, _tailbar.text.trim());
    if (!mounted) return;
    if (aldaa == null) {
      Navigator.pop(context, true);
    } else {
      setState(() {
        _khadgalj = false;
        _aldaa = aldaa;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = widget.task;
    final ajiltnuud = {t.hariutsagchId, ...t.ajiltnuud}
        .where((e) => e.isNotEmpty)
        .map((id) => widget.ajiltniiNer[id] ?? '')
        .where((e) => e.isNotEmpty)
        .join(', ');
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        decoration: BoxDecoration(
          color: c.cardBackground,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        ),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        child: SafeArea(
          top: false,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(color: c.border, borderRadius: BorderRadius.circular(2)),
              ),
            ),
            const SizedBox(height: 12),
            Text('Даалгаварт оноо өгөх', style: TextStyle(fontSize: 18, color: c.primary)),
            const SizedBox(height: 12),
            Text(t.ner, style: TextStyle(fontSize: 14, color: c.primary)),
            if (ajiltnuud.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(ajiltnuud, style: TextStyle(fontSize: 12, color: c.mutedForeground)),
              ),
            if (t.duusakhKhugatsaa != null)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(t.khetersenDuussan ? 'Хугацаа хэтэрч дууссан' : 'Хугацаандаа дууссан',
                    style: TextStyle(fontSize: 12, color: t.khetersenDuussan ? c.destructive : c.success)),
              ),
            const SizedBox(height: 16),
            Row(children: [
              Text('Оноо (0–10)', style: TextStyle(fontSize: 12, color: c.mutedForeground)),
              const Spacer(),
              if (t.onTimeScore != null || t.overdueScore != null)
                Text(
                  'Төлөвлөгөө: ${t.onTimeScore?.round() ?? '—'} / хэтэрвэл ${t.overdueScore?.round() ?? '—'}',
                  style: TextStyle(fontSize: 12, color: c.mutedForeground),
                ),
            ]),
            const SizedBox(height: 8),
            LayoutBuilder(builder: (context, b) {
              const zai = 6.0;
              final orgon = (b.maxWidth - zai * 5) / 6;
              return Wrap(spacing: zai, runSpacing: zai, children: [
                for (var v = 0; v <= 10; v++)
                  SizedBox(
                    width: orgon,
                    height: 40,
                    child: OutlinedButton(
                      onPressed: () => setState(() => _onoo = v),
                      style: OutlinedButton.styleFrom(
                        padding: EdgeInsets.zero,
                        backgroundColor: _onoo == v ? _brand : null,
                        foregroundColor: _onoo == v ? Colors.white : c.primary,
                        side: BorderSide(color: _onoo == v ? _brand : c.border),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      child: Text('$v', style: const TextStyle(fontSize: 14)),
                    ),
                  ),
              ]);
            }),
            const SizedBox(height: 16),
            TextField(
              controller: _tailbar,
              maxLines: 2,
              maxLength: 300,
              style: TextStyle(fontSize: 14, color: c.primary),
              decoration: InputDecoration(
                hintText: 'Тайлбар (сонголттой) — ажлын чанар, сэтгэгдэл',
                hintStyle: TextStyle(fontSize: 14, color: c.mutedForeground),
                isDense: true,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: _brand),
                ),
              ),
            ),
            if (_aldaa != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(_aldaa!, style: TextStyle(fontSize: 12, color: c.destructive)),
              ),
            SizedBox(
              width: double.infinity,
              height: 44,
              child: FilledButton(
                onPressed: _onoo == null || _khadgalj ? null : _khadgalakh,
                style: FilledButton.styleFrom(
                  backgroundColor: _brand,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: Text(_khadgalj ? 'Хадгалж байна…' : 'Хадгалах', style: const TextStyle(fontSize: 14)),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
