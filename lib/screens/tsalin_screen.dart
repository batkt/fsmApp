import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/irts_service.dart';
import '../theme/app_theme.dart';
import '../utils/irts_logic.dart';
import '../widgets/gradient_tolgoi.dart';

const _brand = Color(0xFFF18F02);
const _tabular = [FontFeature.tabularFigures()];
const _nuukhTulkhuur = 'tsalin_nuukh';

String _mungu(num? n) {
  final s = (n ?? 0).round().abs().toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
    b.write(s[i]);
  }
  return '${(n ?? 0) < 0 ? '−' : ''}$b';
}

/// Загварын текстийн {ner} {jil} {sar} {baiguullaga} орлуулагч
String _orluulakh(String? tekst, Map<String, dynamic> t, String baiguullaga) => (tekst ?? '')
    .replaceAll('{ner}', '${t['ajiltniiNer'] ?? ''}')
    .replaceAll('{jil}', '${t['jil'] ?? ''}')
    .replaceAll('{sar}', '${t['sar'] ?? ''}')
    .replaceAll('{baiguullaga}', baiguullaga);

Color? _hexUngu(String? hex) {
  final h = (hex ?? '').replaceAll('#', '');
  if (h.length != 6) return null;
  final v = int.tryParse(h, radix: 16);
  return v == null ? null : Color(0xFF000000 | v);
}

String _tsag(num? t) {
  final m = ((t ?? 0) * 60).round();
  return '${m ~/ 60}ц ${m % 60}м';
}

/// Цалин: батлагдсан сарын цалингийн задаргаа (нууж/харуулах боломжтой)
class TsalinScreen extends StatefulWidget {
  const TsalinScreen({super.key, this.tuukh = false});
  /// true бол «Цалингийн түүх»: бүх батлагдсан сарыг сар сонгож харна (фонд, данс харуулахгүй)
  final bool tuukh;
  @override
  State<TsalinScreen> createState() => _TsalinScreenState();
}

class _TsalinScreenState extends State<TsalinScreen> {
  List<Map<String, dynamic>> _list = [];
  int _i = 0;
  bool _nuukh = false;
  bool _achaallaj = true;
  String? _aldaa;
  /// Вэбээс тохируулсан задаргааны загвар (null бол анхдагч харагдац)
  Map<String, dynamic>? _zagvar;
  Uint8List? _logo;
  /// Цалингийн данс { bank, dans, zasakhBolomjtoi, bankuud }
  Map<String, dynamic>? _dans;
  /// Энэ сарын цалингийн үе шат бүрийн фонд ба ажилласан цаг (Ирцийн тайлантай ижил тооцоо)
  List<({String ner, DateTime ekh, DateTime tug, SarynDun dun})>? _ueShatuud;

  /// Загварт тухайн мөрийг харуулах эсэх (тохируулаагүй бол бүгд харагдана)
  bool _kh(String key) => (_zagvar?['muruud'] as Map?)?[key] != false;

  @override
  void initState() {
    super.initState();
    _achaallaya();
    SharedPreferences.getInstance().then((p) {
      if (mounted) setState(() => _nuukh = p.getBool(_nuukhTulkhuur) ?? false);
    });
  }

  Future<void> _achaallaya() async {
    try {
      final odoo = DateTime.now();
      // Данс, фонд цаг нь нэмэлт мэдээлэл — алдаа гарвал цалингийн жагсаалтыг саатуулахгүй
      if (!widget.tuukh) {
        IrtsService.miniiDans().then((d) {
          if (mounted) setState(() => _dans = d);
        }).catchError((_) {});
        _ueShatAchaalakh(odoo).catchError((_) {});
      }
      final res = await Future.wait([IrtsService.miniiTsalin(), IrtsService.tsalinZagvar()]);
      final list = res[0] as List<Map<String, dynamic>>;
      final zagvar = res[1] as Map<String, dynamic>?;
      Uint8List? logo;
      final logoStr = zagvar?['logo']?.toString() ?? '';
      if (logoStr.contains('base64,')) {
        try {
          logo = base64Decode(logoStr.split('base64,').last);
        } catch (_) {}
      }
      if (mounted) {
        setState(() {
          _list = list;
          _zagvar = zagvar;
          _logo = logo;
          _i = 0;
          _aldaa = null;
          _achaallaj = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _aldaa = e is IrtsAldaa ? e.message : 'Цалингийн мэдээлэл авч чадсангүй.';
          _achaallaj = false;
        });
      }
    }
  }

  Future<void> _nuukhSoliy() async {
    setState(() => _nuukh = !_nuukh);
    (await SharedPreferences.getInstance()).setBool(_nuukhTulkhuur, _nuukh);
  }

  String _u(num? n) => _nuukh ? '••••••' : _mungu(n);

  /// Цалингийн 2 үе шат (Эхний / Сүүлийн цалин) тус бүрийн фонд цаг ба ажилласан цаг
  Future<void> _ueShatAchaalakh(DateTime odoo) async {
    if (IrtsService.barilgiinId == null) return;
    final barilga = await IrtsService.barilgaAvya();
    final bayaruud = await IrtsService.bayarOdruud().catchError((_) => <Map<String, dynamic>>[]);
    // Өнөөдрийг агуулсан цалингийн сар (ж: 12/01 → 11.05–12.03)
    final tsalinSar = odooginTsalingiinSar(barilga, odoo, bayaruud: bayaruud);
    final ue = tsalingiinUeShat(tsalinSar.year, tsalinSar.month, barilga, bayaruud: bayaruud);
    final irtsuud = await IrtsService.khugatsaanyIrts(ue.first.$2, ue.last.$3);
    DateTime udur(DateTime d) => DateTime(d.year, d.month, d.day);
    // Зөвхөн өнөөдөр багтах үе шат (аль нь ч биш бол хамгийн ойрыг)
    final odoor = DateTime(odoo.year, odoo.month, odoo.day);
    final odooUe = ue.where((u) => !odoor.isBefore(u.$2) && odoor.isBefore(u.$3)).toList();
    final songoson = odooUe.isNotEmpty ? odooUe : [odoor.isBefore(ue.first.$2) ? ue.first : ue.last];
    final ur = [
      for (final (ner, ekh, tug) in songoson)
        (
          ner: ner,
          ekh: ekh,
          tug: tug,
          dun: khugatsaanyDunTootsoo(
            irtsuud.where((x) {
              final o = ognooUnshikh(x['ognoo']);
              return o != null && !udur(o).isBefore(ekh) && udur(o).isBefore(tug);
            }).toList(),
            barilga,
            ekh,
            tug,
            bayaruud: bayaruud,
          ),
        ),
    ];
    if (mounted) setState(() => _ueShatuud = ur);
  }

  /// Данс бүртгэлгүй үед ажилтан банк, дансаа оруулна
  Future<void> _dansOruulakh() async {
    final bankuud = ((_dans?['bankuud'] as List?) ?? const []).map((e) => e.toString()).toList();
    String? bank;
    final ctrl = TextEditingController();
    String? aldaa;
    var khadgalj = false;
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.colors.cardBackground,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => Padding(
          padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + MediaQuery.of(ctx).viewInsets.bottom),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('Цалингийн данс оруулах', style: TextStyle(fontSize: 17, color: ctx.colors.primary)),
            const SizedBox(height: 4),
            Text('Хадгалсны дараа өөрчлөх бол нягтлантай холбогдоно.',
                style: TextStyle(fontSize: 12.5, color: ctx.colors.mutedForeground)),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              initialValue: bank,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: 'Банк',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
              items: [for (final b in bankuud) DropdownMenuItem(value: b, child: Text(b))],
              onChanged: (v) => setS(() => bank = v),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: ctrl,
              keyboardType: TextInputType.number,
              maxLength: 20,
              decoration: InputDecoration(
                labelText: 'Дансны дугаар',
                counterText: '',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
            if (aldaa != null) ...[
              const SizedBox(height: 8),
              Text(aldaa!, style: TextStyle(fontSize: 12.5, color: ctx.colors.destructive)),
            ],
            const SizedBox(height: 16),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: _brand,
                minimumSize: const Size.fromHeight(48),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              onPressed: khadgalj
                  ? null
                  : () async {
                      final dans = ctrl.text.replaceAll(RegExp(r'\s'), '');
                      if (bank == null) return setS(() => aldaa = 'Банкаа сонгоно уу');
                      if (!RegExp(r'^\d{6,20}$').hasMatch(dans)) {
                        return setS(() => aldaa = 'Дансны дугаар 6-20 оронтой тоо байна');
                      }
                      setS(() {
                        khadgalj = true;
                        aldaa = null;
                      });
                      try {
                        final d = await IrtsService.miniiDansKhadgalya(bank!, dans);
                        if (mounted) setState(() => _dans = d);
                        if (ctx.mounted) Navigator.of(ctx).pop();
                      } catch (e) {
                        setS(() {
                          khadgalj = false;
                          aldaa = e is IrtsAldaa ? e.message : 'Хадгалж чадсангүй';
                        });
                      }
                    },
              child: khadgalj
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Text('Хадгалах'),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _medeelelKartuud(BuildContext context) {
    final c = context.colors;
    final odoo = DateTime.now();
    final dans = _dans?['dans']?.toString() ?? '';
    final bank = _dans?['bank']?.toString() ?? '';
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (_ueShatuud != null)
        _Kart(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: _brand.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(10)),
                child: const Icon(Icons.event_available_rounded, size: 20, color: _brand),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text('Ажиллах фонд цаг', style: TextStyle(fontSize: 13.5, color: c.primary)),
              ),
            ]),
            for (final (i, u) in _ueShatuud!.indexed) ...[
              const SizedBox(height: 14),
              _UeShatMur(
                ner: u.ner,
                ekh: u.ekh,
                tug: u.tug,
                dun: u.dun,
                ungu: i == 0 ? _brand : const Color(0xFF7C5CFF),
                idevkhtei: !odoo.isBefore(u.ekh) && odoo.isBefore(u.tug),
              ),
            ],
          ]),
        ),
      if (_dans != null) ...[
        if (_ueShatuud != null) const SizedBox(height: 10),
        _Kart(
          child: Row(children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(color: _brand.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(10)),
              child: const Icon(Icons.account_balance_rounded, size: 20, color: _brand),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Цалингийн данс', style: TextStyle(fontSize: 12.5, color: c.mutedForeground)),
                const SizedBox(height: 2),
                if (dans.isNotEmpty) ...[
                  Text(dans, style: TextStyle(fontSize: 17, color: c.primary, fontFeatures: _tabular)),
                  if (bank.isNotEmpty) Text(bank, style: TextStyle(fontSize: 12.5, color: c.mutedForeground)),
                ] else
                  Text('Данс бүртгэгдээгүй', style: TextStyle(fontSize: 15, color: c.primary)),
              ]),
            ),
            if (dans.isEmpty && _dans?['zasakhBolomjtoi'] == true)
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: _brand,
                  visualDensity: VisualDensity.compact,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                onPressed: _dansOruulakh,
                child: const Text('Оруулах'),
              ),
          ]),
        ),
      ],
      if (_ueShatuud != null || _dans != null) const SizedBox(height: 14),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = _list.isEmpty ? null : _list[_i];
    final zUngu = _hexUngu(_zagvar?['unguu']?.toString()) ?? _brand;
    final baiguullaga = _zagvar?['baiguullagiinNer']?.toString() ?? '';
    final garchig = t == null ? '' : _orluulakh(_zagvar?['garchig']?.toString(), t, baiguullaga);
    final orshil = t == null ? '' : _orluulakh(_zagvar?['orshil']?.toString(), t, baiguullaga).trim();
    final khul = t == null ? '' : _orluulakh(_zagvar?['khulTekst']?.toString(), t, baiguullaga).trim();
    final uridchilgaa = ((t?['uridchilgaa'] as num?) ?? 0);
    return Scaffold(
      backgroundColor: c.loginBackground,
      appBar: GradientTolgoi(garchig: widget.tuukh ? 'Цалингийн түүх' : 'Цалин'),
      body: _achaallaj
          ? const Center(child: CircularProgressIndicator(color: _brand))
          : RefreshIndicator(
              color: _brand,
              onRefresh: _achaallaya,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 640),
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
                    children: [
                      if (_aldaa != null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Text(_aldaa!, style: TextStyle(color: c.destructive)),
                        ),
                      if (!widget.tuukh) _medeelelKartuud(context),
                      if (t == null && _aldaa == null)
                        Padding(
                          padding: const EdgeInsets.only(top: 40),
                          child: Column(children: [
                            Container(
                              width: 92,
                              height: 92,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: LinearGradient(colors: [
                                  const Color(0xFF8B5CF6).withValues(alpha: 0.16),
                                  _brand.withValues(alpha: 0.12),
                                ]),
                              ),
                              child: const Icon(Icons.account_balance_wallet_rounded, size: 42, color: Color(0xFF8B5CF6)),
                            ),
                            const SizedBox(height: 14),
                            Text('Батлагдсан цалин алга', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500, color: c.primary)),
                            const SizedBox(height: 4),
                            Text('Нягтлан цалинг баталсны дараа энд харагдана.',
                                textAlign: TextAlign.center, style: TextStyle(color: c.mutedForeground)),
                          ]),
                        ),
                      if (t != null) ...[
                        // Үндсэн дэлгэц: сүүлийн цалин + «Түүх» товч
                        if (!widget.tuukh)
                          Row(children: [
                            Expanded(
                              child: Text('Сүүлийн цалин · ${t['jil']}.${t['sar'].toString().padLeft(2, '0')}',
                                  style: TextStyle(fontSize: 14, color: c.mutedForeground)),
                            ),
                            TextButton.icon(
                              style: TextButton.styleFrom(foregroundColor: _brand, visualDensity: VisualDensity.compact),
                              onPressed: () => Navigator.of(context)
                                  .push(MaterialPageRoute(builder: (_) => const TsalinScreen(tuukh: true))),
                              icon: const Icon(Icons.history_rounded, size: 18),
                              label: const Text('Түүх'),
                            ),
                          ]),
                        // Түүх: сарууд
                        if (widget.tuukh)
                        SizedBox(
                          height: 40,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: _list.length,
                            separatorBuilder: (_, __) => const SizedBox(width: 8),
                            itemBuilder: (_, i) {
                              final x = _list[i];
                              final songogdson = i == _i;
                              return GestureDetector(
                                onTap: () => setState(() => _i = i),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 200),
                                  padding: const EdgeInsets.symmetric(horizontal: 16),
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    gradient: songogdson
                                        ? const LinearGradient(colors: [Color(0xFFF6B003), _brand])
                                        : null,
                                    color: songogdson ? null : _brand.withValues(alpha: 0.08),
                                    borderRadius: BorderRadius.circular(99),
                                  ),
                                  child: Text('${x['jil']}.${x['sar'].toString().padLeft(2, '0')}',
                                      style: TextStyle(
                                        fontFeatures: _tabular,
                                        color: songogdson ? Colors.white : _brand,
                                      )),
                                ),
                              );
                            },
                          ),
                        ),
                        const SizedBox(height: 14),
                        // Гарт олгох — гол карт
                        Container(
                          padding: const EdgeInsets.fromLTRB(20, 18, 12, 20),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              // Загварын өнгөгүй бол хуучин градиент хэвээр
                              colors: _zagvar == null
                                  ? const [Color(0xFFF6B003), _brand, Color(0xFF4C3FC9)]
                                  : [Color.lerp(Colors.white, zUngu, 0.8)!, zUngu, Color.lerp(zUngu, Colors.black, 0.3)!],
                            ),
                            borderRadius: BorderRadius.circular(24),
                            boxShadow: [BoxShadow(color: zUngu.withValues(alpha: 0.30), blurRadius: 20, offset: const Offset(0, 10))],
                          ),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            if (_logo != null || garchig.isNotEmpty) ...[
                              Row(children: [
                                if (_logo != null) ...[
                                  Container(
                                    height: 32,
                                    constraints: const BoxConstraints(maxWidth: 120),
                                    padding: const EdgeInsets.all(3),
                                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(6)),
                                    child: Image.memory(_logo!, fit: BoxFit.contain),
                                  ),
                                  const SizedBox(width: 10),
                                ],
                                Expanded(
                                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                    if (baiguullaga.isNotEmpty)
                                      Text(baiguullaga,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(fontSize: 11.5, color: Colors.white.withValues(alpha: 0.8))),
                                    if (garchig.isNotEmpty)
                                      Text(garchig,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(fontSize: 15, color: Colors.white)),
                                  ]),
                                ),
                              ]),
                              const SizedBox(height: 10),
                            ],
                            Row(children: [
                              Expanded(
                                child: Text('${t['jil']} оны ${t['sar']}-р сар · Гарт олгох',
                                    style: TextStyle(fontSize: 13.5, color: Colors.white.withValues(alpha: 0.85))),
                              ),
                              IconButton(
                                tooltip: _nuukh ? 'Дүнг харуулах' : 'Дүнг нуух',
                                onPressed: _nuukhSoliy,
                                visualDensity: VisualDensity.compact,
                                style: IconButton.styleFrom(backgroundColor: Colors.white.withValues(alpha: 0.16)),
                                icon: Icon(_nuukh ? Icons.visibility_off_rounded : Icons.visibility_rounded,
                                    size: 20, color: Colors.white),
                              ),
                            ]),
                            const SizedBox(height: 6),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text('${_u(t['gartOlgokh'])} ₮',
                                  style: const TextStyle(
                                    fontSize: 34,
                                    fontWeight: FontWeight.w500,
                                    letterSpacing: -0.5,
                                    color: Colors.white,
                                    fontFeatures: _tabular,
                                  )),
                            ),
                            if (_kh('undsen')) const SizedBox(height: 14),
                            if (_kh('undsen'))
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Row(children: [
                                Icon(Icons.payments_rounded, size: 18, color: Colors.white.withValues(alpha: 0.85)),
                                const SizedBox(width: 8),
                                Text('Үндсэн цалин', style: TextStyle(fontSize: 13.5, color: Colors.white.withValues(alpha: 0.85))),
                                const Spacer(),
                                Text('${_u(t['undsenTsalin'])} ₮',
                                    style: const TextStyle(fontSize: 14.5, color: Colors.white, fontFeatures: _tabular)),
                              ]),
                            ),
                          ]),
                        ),
                        if (orshil.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          Text(orshil, style: TextStyle(fontSize: 13.5, height: 1.4, color: c.mutedForeground)),
                        ],
                        const SizedBox(height: 14),
                        // Цаг
                        if (_kh('tsag')) ...[
                        Builder(builder: (_) {
                          final fond = (t['fondTsag'] as num?) ?? 0;
                          final ajillasan = (t['ajillasanTsag'] as num?) ?? 0;
                          final iluu = (t['iluuTsag'] as num?) ?? 0;
                          return _Kart(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Row(children: [
                                Expanded(child: _TsagTile(icon: Icons.event_note_rounded, ner: 'Ажиллах', utga: _tsag(fond), ungu: _brand)),
                                const SizedBox(width: 8),
                                Expanded(child: _TsagTile(icon: Icons.timer_rounded, ner: 'Ажилласан', utga: _tsag(ajillasan), ungu: const Color(0xFF059669))),
                                if (iluu > 0) ...[
                                  const SizedBox(width: 8),
                                  Expanded(child: _TsagTile(icon: Icons.more_time_rounded, ner: 'Илүү цаг', utga: _tsag(iluu), ungu: const Color(0xFF8B5CF6))),
                                ],
                              ]),
                              if (fond > 0) ...[
                                const SizedBox(height: 14),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(99),
                                  child: LinearProgressIndicator(
                                    value: (ajillasan / fond).clamp(0.0, 1.0).toDouble(),
                                    minHeight: 8,
                                    backgroundColor: _brand.withValues(alpha: 0.10),
                                    valueColor: const AlwaysStoppedAnimation(Color(0xFF10B981)),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text('Ажиллах цагийн ${((ajillasan / fond) * 100).clamp(0, 999).round()}% ажилласан',
                                    style: TextStyle(fontSize: 12.5, color: c.mutedForeground)),
                              ],
                            ]),
                          );
                        }),
                        const SizedBox(height: 14),
                        ],
                        // Задаргаа
                        _Kart(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            _Garchig(icon: Icons.add_circle_rounded, ner: 'Цалин, нэмэгдэл', ungu: const Color(0xFF059669)),
                            _Mur(ner: 'Бодогдсон цалин', utga: _u(t['bodogdsonTsalin'])),
                            if (_kh('iluuTsag') && ((t['iluuTsagiinTsalin'] as num?) ?? 0) > 0)
                              _Mur(ner: 'Илүү цагийн цалин', utga: '+${_u(t['iluuTsagiinTsalin'])}', ungu: const Color(0xFF059669)),
                            if (_kh('nemegdel'))
                            for (final n in (t['nemegdeluud'] as List? ?? []))
                              _Mur(ner: n['ner'].toString(), utga: '+${_u(n['dun'])}', ungu: const Color(0xFF059669)),
                            _Mur(ner: 'Олговол зохих', utga: _u(t['olgovolZokhikh']), zuraastai: true),
                            const SizedBox(height: 10),
                            _Garchig(icon: Icons.remove_circle_rounded, ner: 'Суутгал', ungu: const Color(0xFFE5484D)),
                            if (_kh('khotsrolt') && ((t['khotsroltSuutgal'] as num?) ?? 0) > 0)
                              _Mur(ner: 'Хоцролтын суутгал', utga: '−${_u(t['khotsroltSuutgal'])}', ungu: const Color(0xFFE5484D)),
                            if (_kh('ndsh'))
                              _Mur(ner: 'НДШ', utga: '−${_u(t['ndsh'])}', ungu: const Color(0xFFE5484D)),
                            if (_kh('khkhoat'))
                              _Mur(ner: 'ХХОАТ', utga: '−${_u(t['khkhoat'])}', ungu: const Color(0xFFE5484D)),
                            if (_kh('suutgal'))
                            for (final s in (t['suutgaluud'] as List? ?? []))
                              _Mur(ner: s['ner'].toString(), utga: '−${_u(s['dun'])}', ungu: const Color(0xFFE5484D)),
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                              decoration: BoxDecoration(
                                color: zUngu.withValues(alpha: 0.08),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Row(children: [
                                Text('Гарт олгох', style: TextStyle(fontSize: 15, color: c.primary)),
                                const Spacer(),
                                Text('${_u(t['gartOlgokh'])} ₮',
                                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w500, color: zUngu, fontFeatures: _tabular)),
                              ]),
                            ),
                            if (_kh('uridchilgaa') && uridchilgaa > 0) ...[
                              const SizedBox(height: 6),
                              _Mur(ner: 'Урьдчилгаа (олгосон)', utga: _u(uridchilgaa)),
                              _Mur(ner: 'Сүүл цалин (олгох)', utga: _u((t['suulTsalin'] as num?) ?? (t['gartOlgokh'] as num?)), tod: true),
                            ],
                          ]),
                        ),
                        if (khul.isNotEmpty || (_kh('batalsan') && t['batalsanTsag'] != null)) ...[
                          const SizedBox(height: 12),
                          if (khul.isNotEmpty)
                            Text(khul, style: TextStyle(fontSize: 12.5, height: 1.4, color: c.mutedForeground)),
                          if (_kh('batalsan') && t['batalsanTsag'] != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(
                                'Баталсан: ${t['batalsanAjiltniiNer'] ?? 'нягтлан'} · ${t['batalsanTsag'].toString().substring(0, 10).replaceAll('-', '.')}',
                                style: TextStyle(fontSize: 11.5, color: c.mutedForeground.withValues(alpha: 0.8)),
                              ),
                            ),
                        ],
                      ],
                    ],
                  ),
                ),
              ),
            ),
    );
  }
}

/// Нэг цалингийн үе шат: ажилласан / фонд цаг + явцын мөр
class _UeShatMur extends StatelessWidget {
  const _UeShatMur({required this.ner, required this.ekh, required this.tug, required this.dun, required this.ungu, required this.idevkhtei});
  final String ner;
  final DateTime ekh, tug;
  final SarynDun dun;
  final Color ungu;
  /// Өнөөдөр энэ үе шатанд багтаж байгаа эсэх
  final bool idevkhtei;
  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    String o(DateTime d) => '${d.month.toString().padLeft(2, '0')}.${d.day.toString().padLeft(2, '0')}';
    final suulOdor = tug.subtract(const Duration(days: 1));
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Text('${o(ekh)} – ${o(suulOdor)}', style: TextStyle(fontSize: 13.5, color: c.primary, fontFeatures: _tabular)),
        const Spacer(),
        Text('${(dun.khuvi * 100).round()}%', style: TextStyle(fontSize: 12.5, color: ungu, fontFeatures: _tabular)),
      ]),
      const SizedBox(height: 6),
      ClipRRect(
        borderRadius: BorderRadius.circular(99),
        child: LinearProgressIndicator(
          value: dun.khuvi,
          minHeight: 6,
          backgroundColor: ungu.withValues(alpha: 0.10),
          valueColor: AlwaysStoppedAnimation(ungu),
        ),
      ),
      const SizedBox(height: 6),
      Row(children: [
        Text('Ажилласан ', style: TextStyle(fontSize: 12.5, color: c.mutedForeground)),
        Text(tsagMinutTekst(dun.ajillasan), style: TextStyle(fontSize: 13, color: c.primary, fontFeatures: _tabular)),
        Text(' / ${tsagMinutTekst(dun.khuvaart)}', style: TextStyle(fontSize: 12.5, color: c.mutedForeground, fontFeatures: _tabular)),
        const Spacer(),
        Text('${dun.ajlynUdur} ажлын өдөр', style: TextStyle(fontSize: 12, color: c.mutedForeground)),
      ]),
    ]);
  }
}

class _Kart extends StatelessWidget {
  const _Kart({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: c.cardBackground,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: c.border),
      ),
      child: child,
    );
  }
}

class _TsagTile extends StatelessWidget {
  const _TsagTile({required this.icon, required this.ner, required this.utga, required this.ungu});
  final IconData icon;
  final String ner, utga;
  final Color ungu;
  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: ungu.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(16)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, size: 20, color: ungu),
        const SizedBox(height: 8),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(utga, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w500, color: c.primary, fontFeatures: _tabular)),
        ),
        Text(ner, style: TextStyle(fontSize: 12, color: c.mutedForeground)),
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
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Row(children: [
        Icon(icon, size: 18, color: ungu),
        const SizedBox(width: 6),
        Text(ner, style: TextStyle(fontSize: 13.5, color: ungu)),
      ]),
    );
  }
}

class _Mur extends StatelessWidget {
  const _Mur({required this.ner, required this.utga, this.ungu, this.zuraastai = false, this.tod = false});
  final String ner, utga;
  final Color? ungu;
  final bool zuraastai, tod;
  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: zuraastai ? BoxDecoration(border: Border(top: BorderSide(color: c.border))) : null,
      child: Row(children: [
        Expanded(child: Text(ner, style: TextStyle(fontSize: 15, color: tod ? c.primary : c.mutedForeground))),
        Text(utga,
            style: TextStyle(
              fontSize: tod ? 17 : 15,
              fontWeight: FontWeight.w500,
              color: tod ? _brand : (ungu ?? c.primary),
              fontFeatures: _tabular,
            )),
      ]),
    );
  }
}
