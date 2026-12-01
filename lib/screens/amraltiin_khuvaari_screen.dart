import 'dart:async';

import 'package:flutter/material.dart';

import '../services/irts_service.dart';
import '../services/irts_socket.dart';
import '../theme/app_theme.dart';
import '../utils/irts_logic.dart';
import '../widgets/ajiltan_zurag.dart';

const _brand = Color(0xFFF18F02);
const _tabular = [FontFeature.tabularFigures()];
const _eeljUngu = Color(0xFF7C3AED);
const _uvchiinUngu = Color(0xFFDB2777);

String _md(DateTime d) => '${d.month.toString().padLeft(2, '0')}.${d.day.toString().padLeft(2, '0')}';
String _sar(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}';
DateTime _udur(DateTime d) => DateTime(d.year, d.month, d.day);

class _Bichleg {
  _Bichleg({
    required this.ajiltniiId,
    required this.ner,
    required this.ekh,
    required this.duus,
    required this.turul,
    required this.khuleegdej,
    this.khonog,
    this.munguSar,
  });
  final String? ajiltniiId;
  final String ner;
  final DateTime ekh, duus;
  final String turul;
  final bool khuleegdej;
  final int? khonog;
  final String? munguSar;
  Color get ungu => turul == 'uvchiin' ? _uvchiinUngu : _eeljUngu;
  String get turulNer => turul == 'uvchiin' ? 'Өвчтэй' : 'Ээлжийн амралт';
  bool udurt(DateTime d) => !_udur(d).isBefore(_udur(ekh)) && !_udur(d).isAfter(_udur(duus));
}

/// Амралтын хуваарь (Admin болон амралт батлах эрхтэй ажилтан): сар бүрийн хэн
/// хэзээ амрах — өдрийн зурвас + жагсаалт. Амралтын мөнгө зөвхөн Admin-д.
class AmraltiinKhuvaariScreen extends StatefulWidget {
  const AmraltiinKhuvaariScreen({super.key});
  @override
  State<AmraltiinKhuvaariScreen> createState() => _AmraltiinKhuvaariScreenState();
}

class _AmraltiinKhuvaariScreenState extends State<AmraltiinKhuvaariScreen> {
  DateTime _sarEkh = DateTime(DateTime.now().year, DateTime.now().month);
  List<_Bichleg> _bichleguud = [];
  bool _achaallaj = true;
  String? _aldaa;
  int? _achaalsanJil;
  StreamSubscription? _socketSub;

  bool get _admin => IrtsService.adminEsekh;

  @override
  void initState() {
    super.initState();
    _achaallaya();
    _socketSub = IrtsSocket.stream.listen((d) {
      final t = d['turul']?.toString();
      if (t == 'amraltHuselt' || t == 'amraltHuseltShiidver') _achaallaya(chimeegui: true);
    });
  }

  @override
  void dispose() {
    _socketSub?.cancel();
    super.dispose();
  }

  Future<void> _achaallaya({bool chimeegui = false}) async {
    if (!chimeegui) setState(() => _achaallaj = true);
    try {
      await IrtsService.barilgaAvya();
      final (amraltuud, khuseltuud) = await IrtsService.amraltiinKhuvaari(_sarEkh.year);
      final khuseltAmraltaar = {
        for (final h in khuseltuud)
          if (h['amraltiinId'] != null) h['amraltiinId'].toString(): h,
      };
      String? munguSar(Map? h) {
        if (h == null || h['amraltiinMunguAvakh'] != true) return null;
        return h['amraltiinMunguSar']?.toString();
      }
      final list = <_Bichleg>[
        for (final a in amraltuud)
          if (ognooUnshikh(a['ekhlekhOgnoo']) != null && ognooUnshikh(a['duusakhOgnoo']) != null)
            _Bichleg(
              ajiltniiId: a['ajiltniiId']?.toString(),
              ner: a['ajiltniiNer']?.toString() ?? '—',
              ekh: ognooUnshikh(a['ekhlekhOgnoo'])!,
              duus: ognooUnshikh(a['duusakhOgnoo'])!,
              turul: a['turul']?.toString() ?? 'eelj',
              khuleegdej: false,
              khonog: (a['niitKhonog'] as num?)?.toInt(),
              munguSar: munguSar(khuseltAmraltaar[a['_id']?.toString()]),
            ),
        for (final h in khuseltuud)
          if (h['tuluv'] == 'huvlaj_baina' &&
              ognooUnshikh(h['ekhlekhOgnoo']) != null &&
              ognooUnshikh(h['duusakhOgnoo']) != null)
            _Bichleg(
              ajiltniiId: h['ajiltniiId']?.toString(),
              ner: h['ajiltniiNer']?.toString() ?? '—',
              ekh: ognooUnshikh(h['ekhlekhOgnoo'])!,
              duus: ognooUnshikh(h['duusakhOgnoo'])!,
              turul: h['turul']?.toString() ?? 'eelj',
              khuleegdej: true,
              munguSar: munguSar(h),
            ),
      ]..sort((a, b) => a.ekh.compareTo(b.ekh));
      if (!mounted) return;
      setState(() {
        _bichleguud = list;
        _achaalsanJil = _sarEkh.year;
        _aldaa = null;
        _achaallaj = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _aldaa = e is IrtsAldaa ? e.message : 'Ирцийн сервертэй холбогдож чадсангүй.';
        _achaallaj = false;
      });
    }
  }

  void _sarSoliy(int n) {
    setState(() => _sarEkh = DateTime(_sarEkh.year, _sarEkh.month + n));
    if (_sarEkh.year != _achaalsanJil) _achaallaya();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final sarDuus = DateTime(_sarEkh.year, _sarEkh.month + 1, 0);
    final udriinToo = sarDuus.day;
    final enesar = _bichleguud
        .where((b) => !_udur(b.duus).isBefore(_sarEkh) && !_udur(b.ekh).isAfter(sarDuus))
        .toList();
    // Ажилтнаар бүлэглэсэн мөрүүд (өдрийн зурваст)
    final ajiltnuud = <String, List<_Bichleg>>{};
    for (final b in enesar) {
      ajiltnuud.putIfAbsent(b.ajiltniiId ?? b.ner, () => []).add(b);
    }
    final munguAvagchid = _bichleguud.where((b) => b.munguSar == _sar(_sarEkh)).toList();

    return Scaffold(
      backgroundColor: c.loginBackground,
      appBar: AppBar(
        title: const Text('Амралтын хуваарь', style: TextStyle(fontWeight: FontWeight.w500)),
        backgroundColor: c.loginBackground,
        surfaceTintColor: Colors.transparent,
      ),
      body: _achaallaj
          ? const Center(child: CircularProgressIndicator(color: _brand))
          : _aldaa != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Text(_aldaa!, textAlign: TextAlign.center, style: TextStyle(color: c.mutedForeground)),
                      const SizedBox(height: 12),
                      OutlinedButton(onPressed: _achaallaya, child: const Text('Дахин оролдох')),
                    ]),
                  ),
                )
              : RefreshIndicator(
                  color: _brand,
                  onRefresh: _achaallaya,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                    children: [
                      // Сар сонгох
                      Row(children: [
                        IconButton(onPressed: () => _sarSoliy(-1), icon: const Icon(Icons.chevron_left_rounded)),
                        Expanded(
                          child: Text('${_sarEkh.year} оны ${_sarEkh.month}-р сар',
                              textAlign: TextAlign.center,
                              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500, color: c.primary)),
                        ),
                        IconButton(onPressed: () => _sarSoliy(1), icon: const Icon(Icons.chevron_right_rounded)),
                      ]),
                      const SizedBox(height: 4),
                      Wrap(spacing: 12, runSpacing: 4, alignment: WrapAlignment.center, children: [
                        _Tailbar(ungu: _eeljUngu, ner: 'Ээлжийн'),
                        _Tailbar(ungu: _uvchiinUngu, ner: 'Өвчтэй'),
                        _Tailbar(ungu: c.mutedForeground, ner: 'Хүлээгдэж буй', zuraastai: true),
                      ]),
                      const SizedBox(height: 12),

                      // Өдрийн зурвас (ажилтан бүр нэг мөр)
                      Container(
                        padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
                        decoration: BoxDecoration(color: c.cardBackground, borderRadius: BorderRadius.circular(18)),
                        child: ajiltnuud.isEmpty
                            ? Padding(
                                padding: const EdgeInsets.symmetric(vertical: 24),
                                child: Text('Энэ сард амралт алга',
                                    textAlign: TextAlign.center, style: TextStyle(color: c.mutedForeground)),
                              )
                            : Column(children: [
                                for (final e in ajiltnuud.entries)
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 8),
                                    child: Row(children: [
                                      SizedBox(
                                        width: 92,
                                        child: Text(e.value.first.ner,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(fontSize: 12, color: c.primary)),
                                      ),
                                      Expanded(
                                        child: Row(children: [
                                          for (var i = 1; i <= udriinToo; i++)
                                            Expanded(child: _UdriinNud(udur: DateTime(_sarEkh.year, _sarEkh.month, i), bichleg: e.value)),
                                        ]),
                                      ),
                                    ]),
                                  ),
                                Row(children: [
                                  const SizedBox(width: 92),
                                  Expanded(
                                    child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                                      for (final d in [1, 10, 20, udriinToo])
                                        Text('$d', style: TextStyle(fontSize: 11, color: c.mutedForeground, fontFeatures: _tabular)),
                                    ]),
                                  ),
                                ]),
                              ]),
                      ),

                      // Амралтын мөнгө (зөвхөн Admin)
                      if (_admin) ...[
                        const SizedBox(height: 18),
                        Row(children: [
                          const Icon(Icons.account_balance_wallet_rounded, size: 18, color: _brand),
                          const SizedBox(width: 6),
                          Text('Амралтын мөнгө · ${munguAvagchid.length}',
                              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: c.primary)),
                        ]),
                        const SizedBox(height: 8),
                        if (munguAvagchid.isEmpty)
                          Text('Энэ сард олгох амралтын мөнгө алга',
                              style: TextStyle(fontSize: 12, color: c.mutedForeground))
                        else
                          for (final b in munguAvagchid) _Kart(b: b, munguKharuulakh: true),
                      ],

                      // Жагсаалт
                      const SizedBox(height: 18),
                      Text('Энэ сарын амралт · ${enesar.length}',
                          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: c.primary)),
                      const SizedBox(height: 8),
                      for (final b in enesar) _Kart(b: b, munguKharuulakh: _admin),
                    ],
                  ),
                ),
    );
  }
}

class _UdriinNud extends StatelessWidget {
  const _UdriinNud({required this.udur, required this.bichleg});
  final DateTime udur;
  final List<_Bichleg> bichleg;
  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    _Bichleg? b;
    for (final x in bichleg) {
      if (x.udurt(udur)) {
        b = x;
        break;
      }
    }
    final amraltynGarag = udur.weekday >= 6;
    return Container(
      height: 14,
      margin: const EdgeInsets.symmetric(horizontal: 0.5),
      decoration: BoxDecoration(
        color: b == null
            ? (amraltynGarag ? c.border.withValues(alpha: 0.6) : c.border.withValues(alpha: 0.25))
            : b.khuleegdej
                ? b.ungu.withValues(alpha: 0.3)
                : b.ungu,
        borderRadius: BorderRadius.circular(2),
        border: b != null && b.khuleegdej ? Border.all(color: b.ungu, width: 0.8) : null,
      ),
    );
  }
}

class _Tailbar extends StatelessWidget {
  const _Tailbar({required this.ungu, required this.ner, this.zuraastai = false});
  final Color ungu;
  final String ner;
  final bool zuraastai;
  @override
  Widget build(BuildContext context) {
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Container(
        width: 12,
        height: 8,
        decoration: BoxDecoration(
          color: zuraastai ? ungu.withValues(alpha: 0.25) : ungu,
          borderRadius: BorderRadius.circular(2),
          border: zuraastai ? Border.all(color: ungu, width: 0.8) : null,
        ),
      ),
      const SizedBox(width: 4),
      Text(ner, style: TextStyle(fontSize: 11, color: context.colors.mutedForeground)),
    ]);
  }
}

class _Kart extends StatelessWidget {
  const _Kart({required this.b, required this.munguKharuulakh});
  final _Bichleg b;
  final bool munguKharuulakh;
  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final khonog = b.khonog ?? (_udur(b.duus).difference(_udur(b.ekh)).inDays + 1);
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: c.cardBackground, borderRadius: BorderRadius.circular(16)),
      child: Row(children: [
        AjiltanZurag(
          id: b.ajiltniiId,
          ner: b.ner,
          radius: 18,
          backgroundColor: b.ungu.withValues(alpha: 0.14),
          textStyle: TextStyle(fontWeight: FontWeight.w500, color: b.ungu),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(b.ner, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: c.primary)),
            Text(
              '${_md(b.ekh)}–${_md(b.duus)} · $khonog ${b.khonog != null ? 'ажлын өдөр' : 'хоног'}'
              '${munguKharuulakh && b.munguSar != null ? ' · мөнгө ${b.munguSar}' : ''}',
              style: TextStyle(fontSize: 12, color: c.mutedForeground, fontFeatures: _tabular),
            ),
          ]),
        ),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(color: b.ungu.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(99)),
            child: Text(b.turulNer, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: b.ungu)),
          ),
          if (b.khuleegdej) ...[
            const SizedBox(height: 4),
            const Text('Хүлээгдэж буй', style: TextStyle(fontSize: 11, color: Color(0xFFD97706))),
          ],
        ]),
      ]),
    );
  }
}
