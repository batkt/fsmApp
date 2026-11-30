import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../services/auth_service.dart';
import '../services/irts_service.dart';
import '../theme/app_theme.dart';
import '../utils/cv_khuvi.dart';
import '../widgets/app_toast.dart';
import '../widgets/gradient_tolgoi.dart';

const _brand = Color(0xFFF18F02);
const _nogoon = Color(0xFF16A34A);

/// Обьект жагсаалттай хэсгүүдийн талбарууд (key, шошго, олон мөр эсэх)
const _murTalbaruud = <String, List<(String, String, bool)>>{
  'bolovsrol': [
    ('surguuli', 'Сургууль', false),
    ('mergejil', 'Мэргэжил', false),
    ('zereg', 'Зэрэг (Бакалавр, Магистр...)', false),
    ('ekhelsen', 'Элссэн он', false),
    ('duussan', 'Төгссөн он', false),
  ],
  'ajliinTurshlaga': [
    ('baiguullaga', 'Байгууллага', false),
    ('albanTushaal', 'Албан тушаал', false),
    ('ekhelsen', 'Эхэлсэн (он, сар)', false),
    ('duussan', 'Дууссан (хоосон бол одоо)', false),
    ('tailbar', 'Гүйцэтгэсэн ажил', true),
  ],
  'gadaadKhel': [
    ('khel', 'Хэл', false),
    ('tuvshin', 'Түвшин (Анхан, Дунд, Ахисан)', false),
  ],
  'surgalt': [
    ('ner', 'Сургалт / сертификатын нэр', false),
    ('baiguullaga', 'Зохион байгуулагч', false),
    ('on', 'Он', false),
  ],
  'yaraltaiKholboo': [
    ('ner', 'Нэр', false),
    ('khamaaral', 'Таны хэн болох (ээж, нөхөр...)', false),
    ('utas', 'Утас', false),
  ],
};

/// Хувийн мэдээлэл: CV-г 0–100% хүртэл бөглөнө. Хадгалсан мэдээлэл irtsWeb
/// «Ажилтан бүртгэл»-д харагдана (irtsBack /miniiCvKhadgalya).
class CvScreen extends StatefulWidget {
  const CvScreen({super.key});
  @override
  State<CvScreen> createState() => _CvScreenState();
}

class _CvScreenState extends State<CvScreen> {
  Map<String, dynamic> _ajiltan = {};
  bool _achaallaj = true;
  bool _zuragOruulj = false;
  String? _aldaa;

  @override
  void initState() {
    super.initState();
    _achaallaya();
  }

  Future<void> _achaallaya() async {
    try {
      final a = await IrtsService.miniiCv();
      if (!mounted) return;
      setState(() {
        _ajiltan = a;
        _aldaa = null;
        _achaallaj = false;
      });
    } catch (e) {
      if (!mounted) return;
      final t = e.toString();
      setState(() {
        _aldaa = t.contains('404')
            ? 'Хувийн мэдээллийн сервер шинэчлэгдээгүй байна. Түр хүлээгээд дахин оролдоно уу.'
            : t;
        _achaallaj = false;
      });
    }
  }

  Map<String, dynamic> get _cv => Map<String, dynamic>.from((_ajiltan['cv'] as Map?) ?? const {});

  Future<bool> _khadgalakh({Map<String, dynamic>? cv, Map<String, dynamic>? busad}) async {
    try {
      final shine = await IrtsService.miniiCvKhadgalya({
        'cv': cv ?? _cv,
        ...?busad,
      });
      if (!mounted) return true;
      setState(() => _ajiltan = shine);
      AppToast.show(context, 'Хадгалагдлаа', icon: Icons.check_circle_rounded, color: _nogoon);
      return true;
    } catch (e) {
      if (mounted) AppToast.show(context, e.toString(), icon: Icons.error_outline_rounded, color: const Color(0xFFE0202E));
      return false;
    }
  }

  Future<void> _zuragSongokh() async {
    final file = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 900, imageQuality: 85);
    if (file == null) return;
    setState(() => _zuragOruulj = true);
    try {
      final ner = await IrtsService.miniiZuragOruulya(await file.readAsBytes());
      if (!mounted) return;
      setState(() => _ajiltan = {..._ajiltan, 'zurgiinNer': ner});
      AppToast.show(context, 'Зураг шинэчлэгдлээ', icon: Icons.check_circle_rounded, color: _nogoon);
    } catch (e) {
      if (mounted) AppToast.show(context, e.toString(), icon: Icons.error_outline_rounded, color: const Color(0xFFE0202E));
    } finally {
      if (mounted) setState(() => _zuragOruulj = false);
    }
  }

  void _kheseg(CvKheseg k) {
    switch (k.key) {
      case 'zurag':
        _zuragSongokh();
      case 'minyTukhai':
      case 'sonirkhojBuiAjil':
        _tekstZasakh(k, _cv[k.key]?.toString() ?? '', olonMur: k.key == 'minyTukhai', (v) {
          return _khadgalakh(cv: {..._cv, k.key: v});
        });
      case 'tsalingiinKhuleelt':
        _tekstZasakh(k, _cv[k.key]?.toString() ?? '', too: true, (v) {
          return _khadgalakh(cv: {..._cv, k.key: int.tryParse(v.replaceAll(RegExp(r'\D'), ''))});
        });
      case 'khayag':
        _khayagZasakh();
      case 'kompyuter':
      case 'khuviinUrChadvar':
      case 'mergejliinUrChadvar':
        _urChadvarZasakh(k);
      default:
        _murnuudZasakh(k);
    }
  }

  // ── Засах цонхнууд ──

  Future<void> _sheet(String garchig, Widget Function(StateSetter) bie, Future<bool> Function() khadgal) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: context.colors.cardBackground,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) {
        var khadgalj = false;
        return StatefulBuilder(builder: (ctx, setS) {
          return Padding(
            padding: EdgeInsets.fromLTRB(20, 14, 20, 16 + MediaQuery.viewInsetsOf(ctx).bottom),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(color: ctx.colors.border, borderRadius: BorderRadius.circular(4)),
                ),
              ),
              const SizedBox(height: 14),
              Text(garchig, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w500, color: ctx.colors.primary)),
              const SizedBox(height: 14),
              Flexible(child: SingleChildScrollView(child: bie(setS))),
              const SizedBox(height: 14),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: _brand,
                  minimumSize: const Size.fromHeight(50),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                onPressed: khadgalj
                    ? null
                    : () async {
                        setS(() => khadgalj = true);
                        final ok = await khadgal();
                        if (ok && ctx.mounted) Navigator.of(ctx).pop();
                        if (ctx.mounted) setS(() => khadgalj = false);
                      },
                child: khadgalj
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Text('Хадгалах', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500)),
              ),
            ]),
          );
        });
      },
    );
  }

  InputDecoration _orolt(String shoshgo) => InputDecoration(
        labelText: shoshgo,
        filled: true,
        fillColor: context.colors.loginBackground,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
      );

  void _tekstZasakh(CvKheseg k, String utga, Future<bool> Function(String) khadgal, {bool olonMur = false, bool too = false}) {
    final ctrl = TextEditingController(text: utga);
    _sheet(
      k.ner,
      (_) => TextField(
        controller: ctrl,
        autofocus: true,
        minLines: olonMur ? 4 : 1,
        maxLines: olonMur ? 8 : 1,
        keyboardType: too ? TextInputType.number : TextInputType.text,
        decoration: _orolt(too ? '₮ сараар' : k.ner),
      ),
      () => khadgal(ctrl.text.trim()),
    );
  }

  void _khayagZasakh() {
    final khayag = TextEditingController(text: _ajiltan['khayag']?.toString() ?? '');
    final utas = TextEditingController(text: _ajiltan['utas']?.toString() ?? '');
    final mail = TextEditingController(text: _ajiltan['mail']?.toString() ?? '');
    _sheet(
      'Хаяг, холбоо барих',
      (_) => Column(children: [
        TextField(controller: khayag, minLines: 2, maxLines: 4, decoration: _orolt('Гэрийн хаяг')),
        const SizedBox(height: 10),
        TextField(controller: utas, keyboardType: TextInputType.phone, decoration: _orolt('Утас')),
        const SizedBox(height: 10),
        TextField(controller: mail, keyboardType: TextInputType.emailAddress, decoration: _orolt('И-мэйл')),
      ]),
      () => _khadgalakh(busad: {'khayag': khayag.text.trim(), 'utas': utas.text.trim(), 'mail': mail.text.trim()}),
    );
  }

  void _urChadvarZasakh(CvKheseg k) {
    final jagsaalt = List<String>.from((_cv[k.key] as List?)?.map((e) => e.toString()) ?? const []);
    final ctrl = TextEditingController();
    _sheet(
      k.ner,
      (setS) {
        void nemekh() {
          final v = ctrl.text.trim();
          if (v.isEmpty || jagsaalt.length >= k.deed!) return;
          setS(() => jagsaalt.add(v));
          ctrl.clear();
        }

        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${k.deed} хүртэл нэмж болно · тус бүр +${k.negjKhuvi}%',
              style: TextStyle(fontSize: 13, color: context.colors.mutedForeground)),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (var i = 0; i < jagsaalt.length; i++)
              InputChip(
                label: Text(jagsaalt[i]),
                onDeleted: () => setS(() => jagsaalt.removeAt(i)),
                backgroundColor: _brand.withValues(alpha: 0.10),
                side: BorderSide.none,
              ),
          ]),
          if (jagsaalt.length < k.deed!) ...[
            const SizedBox(height: 10),
            TextField(
              controller: ctrl,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => nemekh(),
              decoration: _orolt('Нэмэх (жишээ: Excel)').copyWith(
                suffixIcon: IconButton(icon: const Icon(Icons.add_circle_rounded, color: _brand), onPressed: nemekh),
              ),
            ),
          ],
        ]);
      },
      () {
        if (ctrl.text.trim().isNotEmpty && jagsaalt.length < k.deed!) jagsaalt.add(ctrl.text.trim());
        return _khadgalakh(cv: {..._cv, k.key: jagsaalt});
      },
    );
  }

  void _murnuudZasakh(CvKheseg k) {
    final talbaruud = _murTalbaruud[k.key]!;
    final deed = k.deed ?? 10;
    final murnuud = <Map<String, TextEditingController>>[
      for (final m in (_cv[k.key] as List?) ?? const [])
        {for (final t in talbaruud) t.$1: TextEditingController(text: (m as Map)[t.$1]?.toString() ?? '')},
    ];
    // Яаралтай холбоо: заавал 2 хүн — 2 мөр бэлэн харуулна
    final ekhniiToo = k.key == 'yaraltaiKholboo' ? cvYaraltaiKholbooToo : 1;
    while (murnuud.length < ekhniiToo) {
      murnuud.add({for (final t in talbaruud) t.$1: TextEditingController()});
    }
    _sheet(
      k.ner,
      (setS) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (var i = 0; i < murnuud.length; i++)
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
            decoration: BoxDecoration(
              border: Border.all(color: context.colors.border),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(children: [
              Row(children: [
                Text('${i + 1}', style: TextStyle(color: context.colors.mutedForeground)),
                const Spacer(),
                IconButton(
                  tooltip: 'Устгах',
                  icon: const Icon(Icons.delete_outline_rounded, color: Color(0xFFE0202E)),
                  onPressed: () => setS(() => murnuud.removeAt(i)),
                ),
              ]),
              for (final t in talbaruud) ...[
                TextField(
                  controller: murnuud[i][t.$1],
                  minLines: t.$3 ? 2 : 1,
                  maxLines: t.$3 ? 5 : 1,
                  keyboardType: t.$1 == 'utas' ? TextInputType.phone : TextInputType.text,
                  decoration: _orolt(t.$2),
                ),
                const SizedBox(height: 8),
              ],
            ]),
          ),
        if (murnuud.length < deed)
          OutlinedButton.icon(
            onPressed: () => setS(() => murnuud.add({for (final t in talbaruud) t.$1: TextEditingController()})),
            icon: const Icon(Icons.add_rounded),
            label: const Text('Нэмэх'),
            style: OutlinedButton.styleFrom(
              foregroundColor: _brand,
              minimumSize: const Size.fromHeight(46),
              side: BorderSide(color: _brand.withValues(alpha: 0.4)),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
          ),
      ]),
      () {
        final ugugdul = [
          for (final m in murnuud) {for (final e in m.entries) e.key: e.value.text.trim()},
        ].where((m) => m[talbaruud.first.$1]!.isNotEmpty).toList();
        return _khadgalakh(cv: {..._cv, k.key: ugugdul});
      },
    );
  }

  // ── Харагдац ──

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final khuvi = cvNiitKhuvi(_ajiltan);
    final u = AuthService.irtsUser ?? AuthService.currentUser;
    final zurag = IrtsService.zuragUrl(_ajiltan['zurgiinNer']?.toString());
    final ner = [(_ajiltan['ovog'] ?? u?.ovog ?? '').toString(), (_ajiltan['ner'] ?? u?.ner ?? '').toString()]
        .where((e) => e.isNotEmpty)
        .join(' ');

    return Scaffold(
      backgroundColor: c.loginBackground,
      appBar: const GradientTolgoi(garchig: 'Хувийн мэдээлэл', khonkh: false),
      body: _achaallaj
          ? const Center(child: CircularProgressIndicator(color: _brand))
          : RefreshIndicator(
              color: _brand,
              onRefresh: _achaallaya,
              child: ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 32), children: [
                if (_aldaa != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(_aldaa!, style: TextStyle(color: c.destructive)),
                  ),
                // ── Профайл + явц ──
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: c.cardBackground,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: c.border),
                  ),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Row(children: [
                      GestureDetector(
                        onTap: _zuragOruulj ? null : _zuragSongokh,
                        child: Stack(children: [
                          CircleAvatar(
                            radius: 34,
                            backgroundColor: _brand.withValues(alpha: 0.12),
                            backgroundImage: zurag == null ? null : NetworkImage(zurag),
                            child: zurag == null
                                ? const Icon(Icons.person_rounded, size: 34, color: _brand)
                                : null,
                          ),
                          Positioned(
                            right: 0,
                            bottom: 0,
                            child: Container(
                              padding: const EdgeInsets.all(5),
                              decoration: BoxDecoration(
                                color: _brand,
                                shape: BoxShape.circle,
                                border: Border.all(color: c.cardBackground, width: 2),
                              ),
                              child: _zuragOruulj
                                  ? const SizedBox(width: 12, height: 12, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                                  : const Icon(Icons.photo_camera_rounded, size: 12, color: Colors.white),
                            ),
                          ),
                        ]),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(ner.isEmpty ? 'Ажилтан' : ner,
                              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w500, color: c.primary)),
                          Text(
                            [_ajiltan['albanTushaal'], _ajiltan['utas']].where((e) => e != null && '$e'.isNotEmpty).join(' · '),
                            style: TextStyle(fontSize: 13, color: c.mutedForeground),
                          ),
                        ]),
                      ),
                    ]),
                    const SizedBox(height: 16),
                    Row(children: [
                      Expanded(
                        child: Text(
                          khuvi >= 100 ? 'Мэдээлэл бүрэн бөглөгдсөн' : 'Бөглөх тусам нэмэгдэнэ',
                          style: TextStyle(fontSize: 13, color: c.mutedForeground),
                        ),
                      ),
                      Text('$khuvi%',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w500,
                            color: khuvi >= 100 ? _nogoon : _brand,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          )),
                    ]),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(99),
                      child: TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0, end: khuvi / 100),
                        duration: const Duration(milliseconds: 700),
                        curve: Curves.easeOutCubic,
                        builder: (_, v, __) => LinearProgressIndicator(
                          value: v,
                          minHeight: 10,
                          backgroundColor: c.border,
                          color: khuvi >= 100 ? _nogoon : _brand,
                        ),
                      ),
                    ),
                  ]),
                ),
                const SizedBox(height: 18),
                Builder(builder: (_) {
                  final dutuu = cvZaavalDutuu(_ajiltan);
                  return Padding(
                    padding: const EdgeInsets.only(left: 4, bottom: 10),
                    child: Text(
                      dutuu.isEmpty ? 'Заавал бөглөх мэдээлэл бүрэн байна' : 'Заавал бөглөх: ${dutuu.join(', ')}',
                      style: TextStyle(fontSize: 14, color: dutuu.isEmpty ? _nogoon : c.primary),
                    ),
                  );
                }),
                // Заавал хэсгүүд эхэнд
                for (final k in [
                  ...cvKhesguud.where((k) => cvZaavalTulkhuur.contains(k.key)),
                  ...cvKhesguud.where((k) => !cvZaavalTulkhuur.contains(k.key)),
                ]) ...[
                  _KhesgiinMur(k: k, ajiltan: _ajiltan, onTap: () => _kheseg(k)),
                  const SizedBox(height: 8),
                ],
              ]),
            ),
    );
  }
}

class _KhesgiinMur extends StatelessWidget {
  const _KhesgiinMur({required this.k, required this.ajiltan, required this.onTap});
  final CvKheseg k;
  final Map<String, dynamic> ajiltan;
  final VoidCallback onTap;

  String? _tovch() {
    final cv = (ajiltan['cv'] as Map?) ?? const {};
    final v = k.key == 'khayag' ? ajiltan['khayag'] : cv[k.key];
    if (k.key == 'zurag') return ajiltan['zurgiinNer'] == null ? null : 'Оруулсан';
    if (v is String && v.trim().isNotEmpty) return v.trim();
    if (v is num && v > 0) return '${v.toStringAsFixed(0)}₮';
    if (v is List && v.isNotEmpty) {
      final ekhnii = v.first;
      if (ekhnii is Map) {
        final t = ekhnii.values.firstWhere((e) => '$e'.isNotEmpty, orElse: () => '');
        return v.length > 1 ? '$t +${v.length - 1}' : '$t';
      }
      return v.join(', ');
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final avsan = cvKhesgiinKhuvi(k, ajiltan);
    final zaaval = cvZaavalTulkhuur.contains(k.key);
    final bugluguu = zaaval ? cvKhesegBugluguu(k, ajiltan) : avsan >= k.khuvi;
    final tovch = _tovch();
    return Material(
      color: c.cardBackground,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(k.ner, style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w500, color: c.primary)),
                  if (tovch != null)
                    Text(tovch,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12.5, color: c.mutedForeground)),
                ]),
              ),
              const SizedBox(width: 8),
              if (bugluguu)
                const _Chip(text: '✓ Бөглөсөн', bugluguu: true)
              else if (zaaval)
                const _Chip(text: 'Заавал', bugluguu: false, ulaan: true)
              else if (k.negjKhuvi != null && avsan > 0)
                Text('${avsan ~/ k.negjKhuvi!}/${k.deed}', style: TextStyle(fontSize: 13, color: c.mutedForeground)),
              Icon(Icons.chevron_right_rounded, color: c.mutedForeground),
            ]),
          ]),
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.text, required this.bugluguu, this.ulaan = false});
  final String text;
  final bool bugluguu;
  final bool ulaan;
  @override
  Widget build(BuildContext context) {
    final ungu = bugluguu ? _nogoon : (ulaan ? const Color(0xFFE0202E) : _brand);
    return Container(
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(color: ungu.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(99)),
      child: Text(text, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500, color: ungu)),
    );
  }
}
