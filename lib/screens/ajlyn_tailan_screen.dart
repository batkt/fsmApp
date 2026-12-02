import 'package:flutter/material.dart';

import '../models/task_model.dart';
import '../services/irts_service.dart';
import '../services/task_service.dart';
import '../theme/app_theme.dart';
import '../utils/irts_logic.dart';
import '../widgets/gradient_tolgoi.dart';

const _brand = Color(0xFFF18F02);
const _nogoon = Color(0xFF16A34A);
const _nil = Color(0xFF7C5CFF);
const _ulaan = Color(0xFFE0202E);
const _tabular = [FontFeature.tabularFigures()];

/// Ажлын тайлан: сонгосон сарын Ирц (irts) ба Даалгавар (fsm)-ыг нэг дор.
class AjlynTailanScreen extends StatefulWidget {
  const AjlynTailanScreen({super.key, required this.irtsKharagdakh, required this.daalgavarKharagdakh});
  final bool irtsKharagdakh;
  final bool daalgavarKharagdakh;
  @override
  State<AjlynTailanScreen> createState() => _AjlynTailanScreenState();
}

class _AjlynTailanScreenState extends State<AjlynTailanScreen> {
  DateTime _sar = DateTime(DateTime.now().year, DateTime.now().month);
  Map<String, dynamic>? _barilga;
  List<Map<String, dynamic>> _irts = [];
  List<ApiTask>? _bukhAjil;
  bool _achaallaj = true;
  int _khuselt = 0;

  @override
  void initState() {
    super.initState();
    _achaallaya();
  }

  Future<void> _achaallaya() async {
    final dugaar = ++_khuselt;
    setState(() => _achaallaj = true);
    var irts = <Map<String, dynamic>>[];
    await Future.wait([
      if (widget.irtsKharagdakh)
        () async {
          try {
            _barilga ??= await IrtsService.barilgaAvya();
            irts = await IrtsService.sarynIrts(_sar);
          } catch (_) {}
        }(),
      if (widget.daalgavarKharagdakh && _bukhAjil == null)
        () async {
          try {
            _bukhAjil = await TaskService.myTasks();
          } catch (_) {
            _bukhAjil = const [];
          }
        }(),
    ]);
    if (!mounted || dugaar != _khuselt) return;
    setState(() {
      _irts = irts;
      _achaallaj = false;
    });
  }

  void _sarSoliy(int n) {
    setState(() => _sar = DateTime(_sar.year, _sar.month + n));
    _achaallaya();
  }

  // ── Даалгаврын тооцоо (сонгосон сартай давхцсан ажлууд) ──
  ({int niit, int duussan, int khiigdej, int khuleegdej, int khetersen}) get _ajliinDun {
    final ekh = _sar;
    final tug = DateTime(_sar.year, _sar.month + 1);
    final unuudur = DateTime.now();
    var niit = 0, duussan = 0, khiigdej = 0, khuleegdej = 0, khetersen = 0;
    for (final t in _bukhAjil ?? const <ApiTask>[]) {
      final a = (t.ekhlekhOgnoo ?? t.ekhlekhTsag ?? t.createdAt)?.toLocal();
      final b = (t.duusakhOgnoo ?? t.duusakhTsag ?? a)?.toLocal();
      if (a == null || b == null) continue;
      if (!a.isBefore(tug) || b.isBefore(ekh)) continue;
      niit++;
      final dun = t.tuluv == 'duussan' || t.tuluv == 'shalga';
      if (dun) {
        duussan++;
      } else {
        final hugatsaa = (t.khugatsaaDuusakhOgnoo ?? t.duusakhTsag)?.toLocal();
        if (hugatsaa != null && hugatsaa.isBefore(unuudur)) {
          khetersen++;
        } else if (t.tuluv == 'khiigdej bui') {
          khiigdej++;
        } else {
          khuleegdej++;
        }
      }
    }
    return (niit: niit, duussan: duussan, khiigdej: khiigdej, khuleegdej: khuleegdej, khetersen: khetersen);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final now = DateTime.now();
    final odooginSar = _sar.year == now.year && _sar.month == now.month;
    final irtsDun = sarynDunTootsoo(_irts, _barilga, _sar);
    final ajil = _ajliinDun;
    final ajilKhuvi = ajil.niit == 0 ? 0.0 : ajil.duussan / ajil.niit;
    String t(int m) => _achaallaj ? '…' : tsagMinutTekst(m);
    String n(int v) => _achaallaj ? '…' : '$v';

    return Scaffold(
      backgroundColor: c.loginBackground,
      appBar: const GradientTolgoi(garchig: 'Ажлын тайлан'),
      body: RefreshIndicator(
        color: _brand,
        onRefresh: _achaallaya,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
              children: [
                // ── Сар сонгох ──
                Row(children: [
                  IconButton(
                    tooltip: 'Өмнөх сар',
                    onPressed: () => _sarSoliy(-1),
                    style: IconButton.styleFrom(backgroundColor: c.cardBackground),
                    icon: Icon(Icons.chevron_left_rounded, color: c.primary),
                  ),
                  Expanded(
                    child: Text('${_sar.year} оны ${_sar.month}-р сар',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500, color: c.primary)),
                  ),
                  IconButton(
                    tooltip: 'Дараах сар',
                    onPressed: odooginSar ? null : () => _sarSoliy(1),
                    style: IconButton.styleFrom(backgroundColor: c.cardBackground),
                    icon: Icon(Icons.chevron_right_rounded, color: odooginSar ? c.border : c.primary),
                  ),
                ]),
                const SizedBox(height: 14),

                // ── Хоёр гол үзүүлэлт ──
                Row(children: [
                  if (widget.irtsKharagdakh)
                    Expanded(
                      child: _GolKart(
                        ner: 'Ирц',
                        khuvi: _achaallaj ? 0 : irtsDun.khuvi,
                        tailbar: '${t(irtsDun.ajillasan)} / фонд ${tsagMinutTekst(irtsDun.khuvaart)}',
                        ungu: _brand,
                        icon: Icons.how_to_reg_rounded,
                      ),
                    ),
                  if (widget.irtsKharagdakh && widget.daalgavarKharagdakh) const SizedBox(width: 10),
                  if (widget.daalgavarKharagdakh)
                    Expanded(
                      child: _GolKart(
                        ner: 'Даалгавар',
                        khuvi: _achaallaj ? 0 : ajilKhuvi,
                        tailbar: '${n(ajil.duussan)} / ${n(ajil.niit)} дууссан',
                        ungu: _nogoon,
                        icon: Icons.checklist_rounded,
                      ),
                    ),
                ]),
                const SizedBox(height: 18),

                // ── Ирц ──
                if (widget.irtsKharagdakh) ...[
                  _Garchig(icon: Icons.how_to_reg_rounded, ner: 'Ирц', ungu: _brand),
                  _Buleg(children: [
                    _Mur(ner: 'Ажилласан', utga: t(irtsDun.ajillasan)),
                    _Mur(ner: 'Фонд цаг', utga: _achaallaj ? '…' : tsagMinutTekst(irtsDun.khuvaart)),
                    _Mur(ner: 'Ирсэн өдөр', utga: _achaallaj ? '…' : '${irtsDun.irsenUdur} / ${irtsDun.ajlynUdur}'),
                    _Mur(ner: 'Хоцорсон', utga: _achaallaj ? '…' : minutTekst(irtsDun.khotsorson), ungu: irtsDun.khotsorson > 0 ? _nil : null),
                    if (!_achaallaj && irtsDun.iluu > 0) _Mur(ner: 'Илүү цаг', utga: t(irtsDun.iluu), ungu: _nogoon),
                    if (!_achaallaj && irtsDun.tasalsanUdur > 0)
                      _Mur(ner: 'Тасалсан', utga: '${irtsDun.tasalsanUdur} өдөр', ungu: _ulaan),
                  ]),
                  const SizedBox(height: 18),
                ],

                // ── Даалгавар ──
                if (widget.daalgavarKharagdakh) ...[
                  _Garchig(icon: Icons.checklist_rounded, ner: 'Даалгавар', ungu: _nogoon),
                  _Buleg(children: [
                    if (!_achaallaj && ajil.niit > 0)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(99),
                          child: Row(children: [
                            for (final (too, ungu) in [
                              (ajil.duussan, _nogoon),
                              (ajil.khiigdej, _brand),
                              (ajil.khuleegdej, const Color(0xFFD4D4D4)),
                              (ajil.khetersen, _ulaan),
                            ])
                              if (too > 0) Expanded(flex: too, child: Container(height: 8, color: ungu)),
                          ]),
                        ),
                      ),
                    _Mur(ner: 'Нийт', utga: n(ajil.niit)),
                    _Mur(ner: 'Дууссан', utga: n(ajil.duussan), ungu: _nogoon),
                    _Mur(ner: 'Хийгдэж буй', utga: n(ajil.khiigdej), ungu: _brand),
                    _Mur(ner: 'Хүлээгдэж буй', utga: n(ajil.khuleegdej)),
                    _Mur(ner: 'Хэтэрсэн', utga: n(ajil.khetersen), ungu: ajil.khetersen > 0 ? _ulaan : null),
                  ]),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _GolKart extends StatelessWidget {
  const _GolKart({required this.ner, required this.khuvi, required this.tailbar, required this.ungu, required this.icon});
  final String ner;
  final double khuvi;
  final String tailbar;
  final Color ungu;
  final IconData icon;
  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: c.cardBackground,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: c.border),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(color: ungu.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(10)),
            child: Icon(icon, size: 18, color: ungu),
          ),
          const SizedBox(width: 8),
          Text(ner, style: TextStyle(fontSize: 14, color: c.mutedForeground)),
        ]),
        const SizedBox(height: 12),
        Text('${(khuvi * 100).round()}%',
            style: TextStyle(fontSize: 28, fontWeight: FontWeight.w500, color: c.primary, fontFeatures: _tabular)),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: LinearProgressIndicator(
            value: khuvi.clamp(0.0, 1.0),
            minHeight: 6,
            backgroundColor: ungu.withValues(alpha: 0.12),
            color: ungu,
          ),
        ),
        const SizedBox(height: 8),
        Text(tailbar,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 12, color: c.mutedForeground, fontFeatures: _tabular)),
      ]),
    );
  }
}

class _Garchig extends StatelessWidget {
  const _Garchig({required this.icon, required this.ner, required this.ungu});
  final IconData icon;
  final String ner;
  final Color ungu;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(left: 4, bottom: 8),
        child: Row(children: [
          Icon(icon, size: 18, color: ungu),
          const SizedBox(width: 6),
          Text(ner, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500, color: context.colors.primary)),
        ]),
      );
}

class _Buleg extends StatelessWidget {
  const _Buleg({required this.children});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      decoration: BoxDecoration(
        color: c.cardBackground,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: c.border),
      ),
      padding: const EdgeInsets.only(bottom: 6),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
    );
  }
}

class _Mur extends StatelessWidget {
  const _Mur({required this.ner, required this.utga, this.ungu});
  final String ner, utga;
  final Color? ungu;
  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
      child: Row(children: [
        if (ungu != null) ...[
          Container(width: 8, height: 8, decoration: BoxDecoration(color: ungu, shape: BoxShape.circle)),
          const SizedBox(width: 8),
        ],
        Expanded(child: Text(ner, style: TextStyle(fontSize: 14, color: c.mutedForeground))),
        Text(utga, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500, color: c.primary, fontFeatures: _tabular)),
      ]),
    );
  }
}
