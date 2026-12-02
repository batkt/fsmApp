import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../services/irts_service.dart';
import '../utils/irts_logic.dart';
import '../theme/app_theme.dart';
import '../widgets/gradient_tolgoi.dart';

const _brand = Color(0xFFF18F02);
const _tabular = [FontFeature.tabularFigures()];

/// irtsBack-ийн дэмждэг хүсэлтийн төрлүүд
class KhuseltTurul {
  const KhuseltTurul(this.key, this.ner, this.tailbar, this.icon, this.buleg);
  final String key; // chuluu | iluuTsag | eelj | uvchiin
  final String ner;
  final String tailbar;
  final IconData icon;
  final String buleg;
}

const khuseltTurluud = [
  KhuseltTurul('chuluu', 'Чөлөө', 'Цагаар чөлөө авах', Icons.schedule_rounded, 'Ажиллаагүй'),
  // Зөвхөн "Нөхөн чөлөө авах" эрхтэй ажилтанд харагдана
  KhuseltTurul('nukhunChuluu', 'Нөхөн чөлөө', 'Цалингаас хасагдахгүй чөлөө', Icons.event_available_rounded, 'Ажиллаагүй'),
  KhuseltTurul('iluuTsag', 'Илүү цаг', 'Ажлын цагаас гадуур ажилласан', Icons.more_time_rounded, 'Илүү ажилласан'),
  KhuseltTurul('eelj', 'Ээлжийн амралт', 'Хоногоор амрах', Icons.beach_access_rounded, 'Амралт'),
  KhuseltTurul('uvchiin', 'Өвчтэй', 'Эмнэлгийн чөлөө', Icons.healing_rounded, 'Амралт'),
];

/// Энэ онд ээлжийн амралт (хүлээгдэж буй эсвэл зөвшөөрөгдсөн) авсан эсэх —
/// miniiKhuseltuud()-ийн жагсаалтаас. Татгалзсан хүсэлт тооцогдохгүй.
bool eeljiinAmraltAvsan(List<Map<String, dynamic>> khuseltuud) {
  final jil = DateTime.now().year;
  return khuseltuud.any((h) {
    if (h['turulKhuselt'] != 'amralt' || h['turul'] != 'eelj') return false;
    if (h['tuluv'] == 'tatgalzsan') return false;
    final ekh = DateTime.tryParse(h['ekhlekhOgnoo']?.toString() ?? '')?.toLocal();
    return ekh != null && ekh.year == jil;
  });
}

const eeljKhaaltaiTailbar = 'Энэ онд ээлжийн амралтаа авсан байна';

/// Төрөл сонгох доод цонх (бүлэглэсэн жагсаалт). [eeljKhaalttai] бол
/// ээлжийн амралтыг сонгох боломжгүй (саарал, шалтгаантай).
Future<KhuseltTurul?> khuseltTurulSongokh(BuildContext context,
    {KhuseltTurul? odoo, bool eeljKhaalttai = false, bool nukhunErkhtei = false}) {
  FocusManager.instance.primaryFocus?.unfocus();
  final c = context.colors;
  return showModalBottomSheet<KhuseltTurul>(
    context: context,
    useSafeArea: true,
    // Намхан дэлгэцэд (SE, хэвтээ утас) жагсаалт гүйлгэгдэнэ
    isScrollControlled: true,
    constraints: const BoxConstraints(maxWidth: 560),
    backgroundColor: c.cardBackground,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    builder: (ctx) {
      final bulguud = <String, List<KhuseltTurul>>{};
      for (final t in khuseltTurluud) {
        if (t.key == 'nukhunChuluu' && !nukhunErkhtei) continue;
        bulguud.putIfAbsent(t.buleg, () => []).add(t);
      }
      return SafeArea(
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
          const SizedBox(height: 10),
          Container(width: 40, height: 4, decoration: BoxDecoration(color: c.border, borderRadius: BorderRadius.circular(2))),
          const SizedBox(height: 16),
          Text('Хүсэлтийн төрөл сонгох', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w500, color: c.primary)),
          const SizedBox(height: 12),
          for (final b in bulguud.entries) ...[
            Container(
              width: double.infinity,
              color: c.muted,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              child: Text(b.key, style: TextStyle(fontSize: 13.5, color: c.mutedForeground)),
            ),
            for (final t in b.value)
              Builder(builder: (_) {
                final khaalttai = eeljKhaalttai && t.key == 'eelj';
                return Opacity(
                  opacity: khaalttai ? 0.45 : 1,
                  child: ListTile(
                    enabled: !khaalttai,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 20),
                    leading: Icon(khaalttai ? Icons.lock_outline_rounded : t.icon, color: t == odoo ? _brand : c.mutedForeground),
                    title: Text(t.ner, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500, color: c.primary)),
                    subtitle: Text(khaalttai ? eeljKhaaltaiTailbar : t.tailbar,
                        style: TextStyle(fontSize: 13, color: khaalttai ? c.destructive : c.mutedForeground)),
                    trailing: t == odoo ? const Icon(Icons.check_rounded, color: _brand) : null,
                    onTap: khaalttai ? null : () => Navigator.pop(ctx, t),
                  ),
                );
              }),
          ],
          const SizedBox(height: 12),
          ]),
        ),
      );
    },
  );
}

/// Хүсэлт илгээх хуудас
class KhuseltIlgeekhScreen extends StatefulWidget {
  const KhuseltIlgeekhScreen({super.key, required this.turul});
  final KhuseltTurul turul;
  @override
  State<KhuseltIlgeekhScreen> createState() => _KhuseltIlgeekhScreenState();
}

class _KhuseltIlgeekhScreenState extends State<KhuseltIlgeekhScreen> {
  late KhuseltTurul _turul = widget.turul;
  DateTime _ekh = DateTime.now();
  DateTime _tug = DateTime.now();
  // Анхдагч: одоогийн цагаас 1 цаг (өдөр давахгүй)
  TimeOfDay _tsagEkh = TimeOfDay.now();
  TimeOfDay _tsagTug = () {
    final n = DateTime.now();
    return n.hour >= 23 ? const TimeOfDay(hour: 23, minute: 59) : TimeOfDay(hour: n.hour + 1, minute: n.minute);
  }();

  /// Барилгын тохиргоо (ajillakhUdruud — ажил эхлэх/тарах цаг)
  Map? _barilga;
  /// Ажилтан цагаа гараар сольсон бол тохиргооны цагаар дарж бичихгүй
  bool _tsagGaraar = false;

  TimeOfDay? _tsagParse(dynamic v) {
    final p = v?.toString().split(':');
    if (p == null || p.length < 2) return null;
    final h = int.tryParse(p[0]), m = int.tryParse(p[1]);
    return h == null || m == null ? null : TimeOfDay(hour: h, minute: m);
  }

  /// Тухайн өдрийн ажил эхлэх/тарах цаг (гараг тохироогүй бол эхний блок)
  ({TimeOfDay ekh, TimeOfDay tug})? _ajilTsag(DateTime udur) {
    final kh = odriinKhuvaari(_barilga, udur) ??
        (asArray(_barilga?['ajillakhUdruud']).isNotEmpty ? asArray(_barilga?['ajillakhUdruud']).first : null);
    final ekh = _tsagParse(kh?['neekhTsag']), tug = _tsagParse(kh?['khaakhTsag']);
    return ekh == null || tug == null ? null : (ekh: ekh, tug: tug);
  }

  /// Төрөлд тохирох анхдагч цаг: нөхөн чөлөө — ажлын цаг, илүү цаг — тарахаас 2 цаг
  void _tokhirgooniiTsag(String turul) {
    if (_tsagGaraar) return;
    final a = _ajilTsag(_ekh);
    if (turul == 'nukhunChuluu' && a != null) {
      _tsagEkh = a.ekh;
      _tsagTug = a.tug;
    } else if (turul == 'iluuTsag') {
      final ekh = a?.tug ?? const TimeOfDay(hour: 18, minute: 0);
      final tug = ekh.hour * 60 + ekh.minute + 120;
      _tsagEkh = ekh;
      _tsagTug = tug >= 24 * 60 ? const TimeOfDay(hour: 23, minute: 59) : TimeOfDay(hour: tug ~/ 60, minute: tug % 60);
    }
  }

  void _nuukh() => FocusManager.instance.primaryFocus?.unfocus();
  final _tailbar = TextEditingController();
  bool _ilgeej = false;
  /// Ээлжийн амралтын мөнгө авах сар (заавал сонгоно)
  DateTime _munguSar = DateTime(DateTime.now().year, DateTime.now().month);
  /// Энэ онд ээлжийн амралт авсан бол дахин хүсэх боломжгүй
  bool _eeljKhaalttai = false;
  /// Барилгын тохиргоо: ekhen | suul (сарын эхэн/сүүлд олгоно)
  String? _munguOlgokh;
  /// "Нөхөн чөлөө авах" эрхтэй эсэх (төрөл сонгох цонхонд харуулах)
  bool _nukhunErkhtei = false;
  /// Өвчтэй амралтад заавал хавсаргах өвчний бичгийн зураг
  Uint8List? _zuragBytes;
  String? _zuragNer;

  Future<void> _zuragSongokh(ImageSource source) async {
    try {
      final x = await ImagePicker().pickImage(source: source, maxWidth: 1800, imageQuality: 75);
      if (x == null) return;
      final bytes = await x.readAsBytes();
      if (bytes.length > 5 * 1024 * 1024) {
        setState(() => _aldaa = 'Зургийн хэмжээ 5MB-аас хэтэрсэн байна.');
        return;
      }
      setState(() {
        _zuragBytes = bytes;
        _zuragNer = x.name;
        _aldaa = null;
      });
    } catch (e) {
      setState(() => _aldaa = 'Зураг сонгож чадсангүй.');
    }
  }

  @override
  void initState() {
    super.initState();
    IrtsService.nukhunChuluuErkhtei().then((v) {
      if (mounted) setState(() => _nukhunErkhtei = v);
    });
    IrtsService.miniiKhuseltuud().then((l) {
      if (!mounted) return;
      setState(() => _eeljKhaalttai = eeljiinAmraltAvsan(l));
    }).catchError((_) {});
    IrtsService.barilgaAvya().then((b) {
      if (!mounted) return;
      setState(() {
        _barilga = b;
        _munguOlgokh = (b?['tokhirgoo'] as Map?)?['amraltiinMunguOlgokh']?.toString();
        _tokhirgooniiTsag(_turul.key);
      });
    }).catchError((_) {});
  }
  String? _aldaa;

  @override
  void dispose() {
    _tailbar.dispose();
    super.dispose();
  }

  int _minut(TimeOfDay t) => t.hour * 60 + t.minute;
  String _t(TimeOfDay t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
  String _d(DateTime d) => '${d.year} / ${d.month.toString().padLeft(2, '0')} / ${d.day.toString().padLeft(2, '0')}';

  Future<void> _ognoo(bool ekhlel) async {
    _nuukh();
    final now = DateTime.now();
    final unuudur = DateTime(now.year, now.month, now.day);
    // Чөлөө/амралтыг өнгөрсөн өдрөөр хүсэх боломжгүй (backend ч шалгана);
    // илүү цаг болон нөхөн чөлөөг (эрхтэй ажилтан) өмнөх сараас сонгож болно
    final umnukhZuvshuurnu = _turul.key == 'iluuTsag' || _turul.key == 'nukhunChuluu';
    final ekhniiOgnoo = umnukhZuvshuurnu ? DateTime(now.year, now.month - 1) : unuudur;
    final suuri = ekhlel ? _ekh : _tug;
    final d = await showDatePicker(
      context: context,
      initialDate: suuri.isBefore(ekhniiOgnoo) ? ekhniiOgnoo : suuri,
      firstDate: ekhniiOgnoo,
      lastDate: DateTime(now.year + 1, 12, 31),
    );
    if (d == null) return;
    setState(() {
      if (ekhlel) {
        _ekh = d;
        if (_tug.isBefore(d)) _tug = d;
        _tokhirgooniiTsag(_turul.key);
      } else {
        _tug = d.isBefore(_ekh) ? _ekh : d;
      }
    });
  }

  Future<void> _tsag(bool ekhlel) async {
    _nuukh();
    final t = await showTimePicker(
      context: context,
      initialTime: ekhlel ? _tsagEkh : _tsagTug,
      builder: (ctx, child) => MediaQuery(data: MediaQuery.of(ctx).copyWith(alwaysUse24HourFormat: true), child: child!),
    );
    if (t != null) {
      setState(() {
        _tsagGaraar = true;
        ekhlel ? _tsagEkh = t : _tsagTug = t;
      });
    }
  }

  Future<void> _ilgeeye() async {
    _nuukh();
    if (_turul.key == 'eelj' && _eeljKhaalttai) {
      setState(() => _aldaa = '$eeljKhaaltaiTailbar.');
      return;
    }
    if (_tailbar.text.trim().isEmpty) {
      setState(() => _aldaa = 'Тайлбараа бичнэ үү.');
      return;
    }
    if (_turul.key == 'uvchiin' && _zuragBytes == null) {
      setState(() => _aldaa = 'Өвчний бичгийн зураг заавал хавсаргана уу.');
      return;
    }
    setState(() {
      _ilgeej = true;
      _aldaa = null;
    });
    try {
      if (_turul.key == 'iluuTsag') {
        if (_minut(_tsagTug) <= _minut(_tsagEkh)) {
          setState(() => _aldaa = 'Дуусах цаг эхлэх цагаас хойш байх ёстой.');
          return;
        }
        await IrtsService.iluuTsagKhuseltIlgeeye(
          ognoo: _ekh,
          ekhlekhTsag: _t(_tsagEkh),
          duusakhTsag: _t(_tsagTug),
          tailbar: _tailbar.text.trim(),
        );
      } else if (_turul.key == 'chuluu' || _turul.key == 'nukhunChuluu') {
        await IrtsService.chuluuKhuseltIlgeeye(
          ognoo: _ekh,
          duusakhOgnoo: _tug,
          ekhlekhTsag: _t(_tsagEkh),
          duusakhTsag: _t(_tsagTug),
          tailbar: _tailbar.text.trim(),
          nukhun: _turul.key == 'nukhunChuluu',
        );
      } else {
        await IrtsService.amraltKhuseltIlgeeye(
          ekhlekhOgnoo: _ekh,
          duusakhOgnoo: _tug,
          turul: _turul.key,
          tailbar: _tailbar.text.trim(),
          amraltiinMunguSar: _turul.key == 'eelj'
              ? '${_munguSar.year}-${_munguSar.month.toString().padLeft(2, '0')}'
              : null,
          khavsralt: _turul.key == 'uvchiin' && _zuragBytes != null
              ? (ner: _zuragNer ?? 'uvchnii_bichig.jpg', bytes: _zuragBytes!)
              : null,
        );
      }
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) setState(() => _aldaa = e.toString());
    } finally {
      if (mounted) setState(() => _ilgeej = false);
    }
  }

  /// Өвчний бичгийн зураг (заавал): камер / зургийн сан, урьдчилан харах
  Widget _zuragKhesek(AppColorScheme c) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Text('Өвчний бичиг', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: c.primary)),
          const Text(' *', style: TextStyle(color: Color(0xFFDC2626))),
        ]),
        const SizedBox(height: 8),
        if (_zuragBytes != null)
          Stack(children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Image.memory(_zuragBytes!, height: 180, width: double.infinity, fit: BoxFit.cover),
            ),
            Positioned(
              right: 8,
              top: 8,
              child: Material(
                color: Colors.black54,
                shape: const CircleBorder(),
                child: IconButton(
                  icon: const Icon(Icons.close_rounded, color: Colors.white, size: 18),
                  onPressed: () => setState(() {
                    _zuragBytes = null;
                    _zuragNer = null;
                  }),
                ),
              ),
            ),
          ])
        else
          Row(children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => _zuragSongokh(ImageSource.camera),
                icon: const Icon(Icons.photo_camera_rounded, size: 18),
                label: const Text('Зураг авах'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: _brand,
                  side: BorderSide(color: _brand.withValues(alpha: 0.5)),
                  shape: const StadiumBorder(),
                  minimumSize: const Size(0, 46),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => _zuragSongokh(ImageSource.gallery),
                icon: const Icon(Icons.photo_library_rounded, size: 18),
                label: const Text('Зургийн сан'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: _brand,
                  side: BorderSide(color: _brand.withValues(alpha: 0.5)),
                  shape: const StadiumBorder(),
                  minimumSize: const Size(0, 46),
                ),
              ),
            ),
          ]),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final iluu = _turul.key == 'iluuTsag';
    // Чөлөө, илүү цаг хоёулаа цагаар (илүү цаг нэг өдөр)
    final chuluu = _turul.key == 'chuluu' || _turul.key == 'nukhunChuluu' || iluu;
    return Scaffold(
      backgroundColor: c.loginBackground,
      appBar: const GradientTolgoi(garchig: 'Хүсэлт илгээх', khonkh: false),
      // Хоосон зай дээр дарахад гар хаагдана
      body: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: _nuukh,
        child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: ListView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.all(16),
            children: [
            _Kart(
              onTap: () async {
                _nuukh();
                final t = await khuseltTurulSongokh(context,
                    odoo: _turul, eeljKhaalttai: _eeljKhaalttai, nukhunErkhtei: _nukhunErkhtei);
                if (t != null) {
                  setState(() {
                    // Нөхөн чөлөө — тохиргооны ажлын цаг; илүү цаг — ажил
                    // тарсны дараах 2 цаг (тохиргоогүй бол 18:00–20:00)
                    if (t.key != _turul.key) _tokhirgooniiTsag(t.key);
                    _turul = t;
                    // Илүү цагаас чөлөө/амралт руу шилжихэд өнгөрсөн огноо үлдэхгүй
                    if (t.key != 'iluuTsag' && t.key != 'nukhunChuluu') {
                      final n = DateTime.now();
                      final unuudur = DateTime(n.year, n.month, n.day);
                      if (_ekh.isBefore(unuudur)) _ekh = unuudur;
                      if (_tug.isBefore(_ekh)) _tug = _ekh;
                    }
                  });
                }
              },
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Хүсэлтийн төрөл', style: TextStyle(fontSize: 13, color: c.mutedForeground)),
                    const SizedBox(height: 2),
                    Text(_turul.ner, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w500, color: _brand)),
                  ]),
                ),
                Icon(Icons.chevron_right_rounded, color: c.mutedForeground),
              ]),
            ),
            const SizedBox(height: 12),
            _Kart(
              child: Column(children: [
                _OgnooMur(ner: chuluu ? 'Огноо' : 'Эхлэх', utga: _d(_ekh), onTap: () => _ognoo(true)),
                if (!iluu) ...[
                  Divider(height: 20, color: c.border),
                  _OgnooMur(ner: 'Дуусах', utga: _d(_tug), onTap: () => _ognoo(false)),
                ],
                if (chuluu) ...[
                  Divider(height: 20, color: c.border),
                  _OgnooMur(ner: 'Цаг', utga: '${_t(_tsagEkh)}  –', onTap: () => _tsag(true), khoyrdugaar: _t(_tsagTug), onTap2: () => _tsag(false)),
                ],
              ]),
            ),
            const SizedBox(height: 18),
            Row(children: [
              Icon(Icons.description_outlined, size: 20, color: c.mutedForeground),
              const SizedBox(width: 8),
              Text('Тайлбар', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: c.primary)),
            ]),
            const SizedBox(height: 8),
            TextField(
              controller: _tailbar,
              onTapOutside: (_) => _nuukh(),
              // iOS олон мөрт гар "Done" товчгүй тул гацдаг байсан — "Done" нэмж хаана
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _nuukh(),
              minLines: 4,
              maxLines: 6,
              maxLength: 300,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                hintText: 'Тайлбараа бичнэ үү',
                filled: true,
                fillColor: c.cardBackground,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide(color: c.border)),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide(color: c.border)),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(18),
                  borderSide: const BorderSide(color: _brand, width: 1.5),
                ),
              ),
            ),
            if (_turul.key == 'eelj' && _eeljKhaalttai)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: _Kart(
                  child: Row(children: [
                    Icon(Icons.lock_outline_rounded, size: 20, color: c.destructive),
                    const SizedBox(width: 10),
                    Expanded(child: Text(eeljKhaaltaiTailbar, style: TextStyle(fontSize: 14, color: c.destructive))),
                  ]),
                ),
              )
            else if (_turul.key == 'eelj') ...[
              const SizedBox(height: 6),
              _Kart(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Row(children: [
                    Container(
                      padding: const EdgeInsets.all(7),
                      decoration: BoxDecoration(color: const Color(0xFF16A34A).withValues(alpha: 0.12), borderRadius: BorderRadius.circular(10)),
                      child: const Icon(Icons.payments_rounded, size: 18, color: Color(0xFF16A34A)),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('Амралтын мөнгө авах сар', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: c.primary)),
                        Text(
                          _munguOlgokh == 'suul'
                              ? 'Сонгосон сарын сүүлд олгогдоно'
                              : _munguOlgokh == 'ekhen'
                                  ? 'Сонгосон сарын эхэнд олгогдоно'
                                  : 'Аль сард авахаа сонгоно уу',
                          style: TextStyle(fontSize: 12.5, color: c.mutedForeground),
                        ),
                      ]),
                    ),
                  ]),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 40,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: 12,
                      separatorBuilder: (_, __) => const SizedBox(width: 8),
                      itemBuilder: (_, i) {
                        final now = DateTime.now();
                        final sar = DateTime(now.year, now.month + i);
                        final songoson = sar.year == _munguSar.year && sar.month == _munguSar.month;
                        return ChoiceChip(
                          label: Text(sar.year == now.year ? '${sar.month}-р сар' : '${sar.year} оны ${sar.month}-р сар'),
                          selected: songoson,
                          showCheckmark: false,
                          selectedColor: _brand,
                          labelStyle: TextStyle(color: songoson ? Colors.white : c.primary, fontSize: 13),
                          backgroundColor: c.loginBackground,
                          side: BorderSide(color: songoson ? _brand : c.border),
                          shape: const StadiumBorder(),
                          onSelected: (_) => setState(() => _munguSar = sar),
                        );
                      },
                    ),
                  ),
                ]),
              ),
            ],
            if (_turul.key == 'uvchiin') _zuragKhesek(c),
            if (_aldaa != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(_aldaa!, style: TextStyle(color: c.destructive, fontSize: 13)),
              ),
          ]),
        ),
      ),
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          decoration: BoxDecoration(color: c.cardBackground, border: Border(top: BorderSide(color: c.border))),
          child: Row(children: [
            Expanded(
              child: SizedBox(
                height: 54,
                child: TextButton(
                  onPressed: () => Navigator.of(context).maybePop(),
                  style: TextButton.styleFrom(
                    backgroundColor: _brand.withValues(alpha: 0.08),
                    foregroundColor: _brand,
                    shape: const StadiumBorder(),
                  ),
                  child: const Text('Цуцлах', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500)),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: SizedBox(
                height: 54,
                child: FilledButton(
                  onPressed: _ilgeej || (_turul.key == 'eelj' && _eeljKhaalttai) ? null : _ilgeeye,
                  style: FilledButton.styleFrom(backgroundColor: _brand, shape: const StadiumBorder()),
                  child: Text(_ilgeej ? 'Илгээж байна' : 'Илгээх',
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500)),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

class _Kart extends StatelessWidget {
  const _Kart({required this.child, this.onTap});
  final Widget child;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    return Material(
      color: context.colors.cardBackground,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(padding: const EdgeInsets.all(16), child: child),
      ),
    );
  }
}

class _OgnooMur extends StatelessWidget {
  const _OgnooMur({required this.ner, required this.utga, required this.onTap, this.khoyrdugaar, this.onTap2});
  final String ner, utga;
  final VoidCallback onTap;
  final String? khoyrdugaar;
  final VoidCallback? onTap2;
  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Widget tovch(String t, VoidCallback f) => InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: f,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(color: c.muted, borderRadius: BorderRadius.circular(10)),
            child: Text(t, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500, color: c.primary, fontFeatures: _tabular)),
          ),
        );
    return Row(children: [
      Text(ner, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: c.primary)),
      const Spacer(),
      tovch(utga, onTap),
      if (khoyrdugaar != null) ...[const SizedBox(width: 8), tovch(khoyrdugaar!, onTap2!)],
    ]);
  }
}
