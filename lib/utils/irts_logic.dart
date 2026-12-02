// Ирцийн товчны төлөв — irtsWeb pages/khyanalt/irts/irtsqr/index.js-ийн
// buttonState, utils/irtsPeriods.js (chuluundGarsanChuluu,
// chuluunaasButsaakhEsekh)-ийн Dart хувилбар. Дүрэм өөрчлөгдвөл хоёуланг нь засна.

import 'package:flutter/material.dart';

enum IrtsUildel { orokh, chuluunaasOrokh, tsainiiGarakh, tsainiiOrokh, garakh, garakhChuluu, garakhHulee, orokhIluu, garakhIluu, khuleekh, duussan, amralt }

extension IrtsUildelNer on IrtsUildel {
  /// Товч дээрх үйлдэл (хийх гэж буй зүйл)
  String get tovch => switch (this) {
        IrtsUildel.orokh => 'Орох',
        IrtsUildel.chuluunaasOrokh => 'Орох (ч)',
        IrtsUildel.tsainiiGarakh => 'Гарах (ц)',
        IrtsUildel.tsainiiOrokh => 'Орох (ц)',
        IrtsUildel.garakh => 'Гарах',
        IrtsUildel.garakhChuluu => 'Гарах (ч)',
        IrtsUildel.garakhHulee => 'Гарах',
        IrtsUildel.orokhIluu => 'Орох (ИЦ)',
        IrtsUildel.garakhIluu => 'Гарах (ИЦ)',
        IrtsUildel.khuleekh => 'Хүлээнэ үү',
        IrtsUildel.duussan => 'Өнөөдрийн ажил дууссан',
        IrtsUildel.amralt => 'Өнөөдөр амралттай',
      };

  /// Бүртгэгдсэний дараах мэдэгдэл
  String get burtgesen => switch (this) {
        IrtsUildel.orokh => 'Ирлээ',
        IrtsUildel.chuluunaasOrokh => 'Чөлөөнөөс орлоо',
        IrtsUildel.tsainiiGarakh => 'Цайнд гарлаа',
        IrtsUildel.tsainiiOrokh => 'Цайнаас орлоо',
        IrtsUildel.garakhChuluu => 'Чөлөөнд гарлаа',
        IrtsUildel.orokhIluu => 'Илүү цагт орлоо',
        IrtsUildel.garakhIluu => 'Илүү цаг дууслаа',
        _ => 'Гарлаа',
      };

  /// Backend-д илгээх turul
  String? get turul => switch (this) {
        IrtsUildel.orokh || IrtsUildel.orokhIluu => 'orokh',
        IrtsUildel.chuluunaasOrokh => 'chuluunaasOrokh',
        IrtsUildel.tsainiiGarakh => 'tsainiiGarakh',
        IrtsUildel.tsainiiOrokh => 'tsainiiOrokh',
        IrtsUildel.garakh || IrtsUildel.garakhChuluu || IrtsUildel.garakhIluu => 'garakh',
        _ => null,
      };
}

/// Өнөөдрийн зөвшөөрөгдсөн илүү цагийн хүсэлт — miniiKhuseltuud()-ийн жагсаалтаас
Map? unuudriinIluuTsag(List<Map> khuseltuud, [DateTime? odoo]) {
  final n = odoo ?? DateTime.now();
  for (final h in khuseltuud) {
    if (h['turulKhuselt'] != 'iluuTsag' || h['tuluv'] != 'zuvshurulusen') continue;
    final d = ognooUnshikh(h['ognoo']);
    if (d != null && d.year == n.year && d.month == n.month && d.day == n.day) return h;
  }
  return null;
}

/// Ажлаа дуусгаж "Гарах" дарсны дараа өнөөдөр зөвшөөрөгдсөн илүү цагтай бол:
/// илүү цагт ороогүй → "Орох (ИЦ)", орсон → "Гарах (ИЦ)", гарсан → дууссан.
/// Backend зөвхөн хүсэлт, ирцийн iluuTsagBurtgel-д цаг, байршил тэмдэглэнэ.
IrtsUildel iluuTsagtaiUildel(IrtsUildel uildel, List<Map> khuseltuud, [DateTime? odoo]) {
  if (uildel != IrtsUildel.duussan) return uildel;
  final h = unuudriinIluuTsag(khuseltuud, odoo);
  if (h == null || h['garsanTsag'] != null) return uildel;
  return h['orsonTsag'] == null ? IrtsUildel.orokhIluu : IrtsUildel.garakhIluu;
}

DateTime? ognooUnshikh(dynamic v) =>
    v == null ? null : DateTime.tryParse(v.toString())?.toLocal();

List<Map> asArray(dynamic v) {
  if (v == null) return const [];
  if (v is List) return v.whereType<Map>().toList();
  if (v is Map) return [v];
  return const [];
}

/// "HH:mm" → өнөөдрийн DateTime
DateTime? tsagiigOgnoo(String? t, [DateTime? udur]) {
  if (t == null || !t.contains(':')) return null;
  final p = t.split(':');
  final h = int.tryParse(p[0]), m = int.tryParse(p[1]);
  if (h == null) return null;
  final d = udur ?? DateTime.now();
  return DateTime(d.year, d.month, d.day, h, m ?? 0);
}

/// Тухайн гарагийн хуваарь (barilga.ajillakhUdruud)
Map? odriinKhuvaari(Map? barilga, DateTime udur) {
  final garag = (udur.weekday % 7).toString(); // JS getDay(): Ням = 0
  for (final x in asArray(barilga?['ajillakhUdruud'])) {
    final udruud = (x['udruud'] as List? ?? []).map((e) => e.toString());
    if (udruud.contains(garag)) return x;
  }
  return null;
}

/// Вэбийн hooks/useBayarOdor.js → bayarMurOldokh-тэй ижил: тухайн жилийн мөр
/// жил бүр давтагддаг мөрөөс давамгайлна.
Map? bayarMurOldokh(DateTime udur, List<Map<String, dynamic>> jagsaalt) {
  final murnuud = jagsaalt.where((b) =>
      (b['sar'] as num?)?.toInt() == udur.month &&
      (b['odor'] as num?)?.toInt() == udur.day &&
      (b['jil'] == null || (b['jil'] as num?)?.toInt() == udur.year));
  for (final m in murnuud) {
    if (m['jil'] != null) return m;
  }
  return murnuud.isEmpty ? null : murnuud.first;
}

/// Өдрийн ангилал — вэбийн Жилийн календарийн getOdoriinAngilal-тэй ижил дүрэм.
/// angilal: ajil | hagas | amralt | bayar; khuvaari: тухайн өдрийн ажлын цаг (байвал)
({String angilal, String? ner, Map? khuvaari}) odriinAngilal(
  Map? barilga,
  DateTime udur,
  List<Map<String, dynamic>> bayaruud,
) {
  final garagiinKhuvaari = odriinKhuvaari(barilga, udur);
  // Амралтын гарагт нөхөн ажиллах бол барилгын эхний хуваарийн цагийг авна
  final anyKhuvaari = garagiinKhuvaari ??
      (asArray(barilga?['ajillakhUdruud']).isNotEmpty ? asArray(barilga?['ajillakhUdruud']).first : null);
  final mur = bayarMurOldokh(udur, bayaruud);
  final ner = (mur?['ner'] as String?)?.trim();
  if (mur != null) {
    switch (mur['turul']) {
      case 'ajillana':
        return (angilal: 'ajil', ner: (ner?.isNotEmpty ?? false) ? ner : 'Нөхөн ажиллах өдөр', khuvaari: anyKhuvaari);
      case 'hagas':
        return (angilal: 'hagas', ner: (ner?.isNotEmpty ?? false) ? ner : 'Хагас ажлын өдөр', khuvaari: anyKhuvaari);
      case 'amralt':
        return (angilal: 'amralt', ner: (ner?.isNotEmpty ?? false) ? ner : 'Амралтын өдөр', khuvaari: null);
      default:
        return (angilal: 'bayar', ner: (ner?.isNotEmpty ?? false) ? ner : 'Баярын өдөр', khuvaari: null);
    }
  }
  if (garagiinKhuvaari == null) return (angilal: 'amralt', ner: 'Амралтын өдөр', khuvaari: null);
  return (angilal: 'ajil', ner: null, khuvaari: garagiinKhuvaari);
}

Map? chuluundGarsanChuluu(Map? mur, DateTime? khaakh) {
  final irsen = ognooUnshikh(mur?['irsenTsag']);
  final yawsan = ognooUnshikh(mur?['yawsanTsag']);
  if (irsen == null || yawsan == null) return null;
  if (khaakh != null && !yawsan.isBefore(khaakh)) return null;
  for (final u in asArray(mur?['chuluuniiTurul'])) {
    final ekh = ognooUnshikh(u['ekhlekhOgnoo']);
    final tug = ognooUnshikh(u['duusakhOgnoo']);
    if (ekh == null || tug == null || u['orsonTsag'] != null) continue;
    if ((khaakh == null || tug.isBefore(khaakh)) &&
        yawsan.isBefore(tug) &&
        !yawsan.isBefore(ekh.subtract(const Duration(minutes: 30)))) {
      return u;
    }
  }
  return null;
}

/// irtsBack chuluunaasButsaakhIndexAvya(..., { idevkhtei: true })-тэй ижил:
/// батлагдсан чөлөө эхлэхэд ажилтан автоматаар гарсанд тооцогдоно ("Гарах"
/// дарахгүй), буцаж ирэхдээ "Орох (ч)" дарна — чөлөөний үеэр (эрт) эсвэл
/// дууссаны дараа. Чөлөө дууссанаас хойш орсон минут хоцролт болно.
bool chuluunaasButsaakhEsekh(Map? mur, DateTime? khaakh, DateTime odoo) {
  final irsen = ognooUnshikh(mur?['irsenTsag']);
  if (irsen == null || mur?['yawsanTsag'] != null) return false;
  if (khaakh != null && !odoo.isBefore(khaakh)) return false;
  Map? suuliin;
  for (final u in asArray(mur?['chuluuniiTurul'])) {
    final ekh = ognooUnshikh(u['ekhlekhOgnoo']);
    final tug = ognooUnshikh(u['duusakhOgnoo']);
    if (ekh == null || tug == null) continue;
    if (!ekh.isAfter(odoo) && odoo.isBefore(tug)) {
      // Одоо явагдаж буй чөлөө: ажил эхэлсний дараа эхэлсэн, ажил тарахаас өмнө
      // дуусах, буцаж ороогүй бол "Орох (ч)"
      return u['orsonTsag'] == null && ekh.isAfter(irsen) && (khaakh == null || tug.isBefore(khaakh));
    }
    if (!tug.isAfter(odoo) &&
        (suuliin == null || tug.isAfter(ognooUnshikh(suuliin['duusakhOgnoo'])!))) {
      suuliin = u;
    }
  }
  if (suuliin == null || suuliin['orsonTsag'] != null) return false;
  if (!ognooUnshikh(suuliin['ekhlekhOgnoo'])!.isAfter(irsen)) return false;
  return khaakh == null || ognooUnshikh(suuliin['duusakhOgnoo'])!.isBefore(khaakh);
}

/// Чөлөөнд автоматаар гарсан цаг: бүртгэгдсэн garsanTsag, эсвэл ажилтан ирсний
/// дараа эхэлсэн, буцаж ороогүй чөлөө эхэлсэн бол чөлөөний эхлэх цаг.
DateTime? chuluuniiGarsanTsag(Map u, Map? mur, DateTime odoo) {
  final garsan = ognooUnshikh(u['garsanTsag']);
  if (garsan != null) return garsan;
  final ekh = ognooUnshikh(u['ekhlekhOgnoo']);
  final irsen = ognooUnshikh(mur?['irsenTsag']);
  if (ekh == null || irsen == null || ekh.isAfter(odoo) || !ekh.isAfter(irsen)) return null;
  return ekh;
}

/// Одоо дарах ёстой товч
IrtsUildel irtsiinUildel({required Map? irts, required Map? barilga, DateTime? odoo}) {
  final now = odoo ?? DateTime.now();
  final tsag = odriinKhuvaari(barilga, now);
  final tokhirgoo = barilga?['tokhirgoo'] as Map? ?? const {};
  final tsaiAshiglakh = tokhirgoo['tsainiiTsagAshiglakhEsekh'] ?? true;
  final tsaiDaraaMinut = (tokhirgoo['tsainiiDuurssanaasGarakhMinut'] as num?)?.toInt() ?? 0;

  // Хуваарьгүй өдөр JS-ийн setTime(undefined)-тэй адил өнөөдрийн одоогийн
  // цагийг өөрчлөхгүй үлдээдэг тул энд одоогийн цагийг ашиглана
  final tsaiEkh = tsagiigOgnoo(tsag?['tsainiiNeekhTsag'], now) ?? now;
  final tsaiTug = tsagiigOgnoo(tsag?['tsainiiKhaakhTsag'], now) ?? now;
  final khaakh = tsagiigOgnoo(tsag?['khaakhTsag'], now) ?? now;

  if (irts?['amralt'] != null || irts?['tuluv'] == 'amralt') return IrtsUildel.amralt;

  final irsen = irts?['irsenTsag'] != null;
  final yawsan = irts?['yawsanTsag'] != null;
  final tsaiGarsan = irts?['tsainiiGarsanTsag'] != null;
  final tsaiIrsen = irts?['tsainiiIrsenTsag'] != null;

  if (yawsan) {
    if (now.isBefore(khaakh) && chuluundGarsanChuluu(irts, khaakh) != null) {
      return IrtsUildel.chuluunaasOrokh;
    }
    return IrtsUildel.duussan;
  }
  if (!irsen) return now.isBefore(khaakh) ? IrtsUildel.orokh : IrtsUildel.garakh;

  // Чөлөө эхэлсэн (автоматаар гарсан) эсвэл дууссан бол буцаж "Орох (ч)".
  // Цайнд гарсан үед цайны "Орох (ц)" нь цайны төгсгөлийг хамарсан чөлөөг мөн хаана.
  if (!(tsaiGarsan && !tsaiIrsen) && chuluunaasButsaakhEsekh(irts, khaakh, now)) {
    return IrtsUildel.chuluunaasOrokh;
  }

  final tsaiAlgassan = !tsaiGarsan && !now.isBefore(tsaiTug);
  if (!tsaiAlgassan && !now.isBefore(tsaiEkh) && !tsaiIrsen) {
    if (!now.isBefore(khaakh)) return IrtsUildel.garakh;
    if (!tsaiGarsan) return IrtsUildel.tsainiiGarakh;
    return IrtsUildel.tsainiiOrokh;
  }
  if (!now.isBefore(khaakh)) return IrtsUildel.garakh;

  final garakhBoloomjtoi =
      tsaiDaraaMinut > 0 ? tsaiTug.add(Duration(minutes: tsaiDaraaMinut)) : null;
  if (tsaiAshiglakh == true &&
      garakhBoloomjtoi != null &&
      !now.isBefore(tsaiTug) &&
      now.isBefore(garakhBoloomjtoi)) {
    return IrtsUildel.garakhHulee;
  }
  return IrtsUildel.garakh;
}

// ── Төлөвийн өнгө ──

class IrtsTuluv {
  const IrtsTuluv(this.ner, this.ungu);
  final String ner;
  final Color ungu;
}

const irtsTuluvuud = <String, IrtsTuluv>{
  'kheviin': IrtsTuluv('Ирсэн', Color(0xFF10B981)),
  'khotsorson': IrtsTuluv('Хоцорсон', Color(0xFFF59E0B)),
  'hagas': IrtsTuluv('Хагас', Color(0xFFFB923C)),
  'chuluu': IrtsTuluv('Чөлөөтэй', Color(0xFF0EA5E9)),
  'amralt': IrtsTuluv('Амралт', Color(0xFF8B5CF6)),
  'tasalsan': IrtsTuluv('Тасалсан', Color(0xFFF43F5E)),
};

int _niitKhotsorson(Map m) =>
    ((m['khotsorsonMinut'] as num?) ?? 0).round() +
    ((m['khotsorsonMinutTsainiiTsag'] as num?) ?? 0).round() +
    ((m['khotsorsonMinutChuluu'] as num?) ?? 0).round() +
    ((m['khotsorsonMinutGarakh'] as num?) ?? 0).round();

/// Хоцролтын шалтгаан (нэр, минут) — зөвхөн 0-ээс их хэсгүүд.
/// khotsorsonMinutGarakh нь 23:55-ын cron "Гарах" дараагүйд тавьдаг.
List<(String, int)> khotsroltiinShaltgaan(Map? m) {
  if (m == null) return const [];
  int v(String k) => ((m[k] as num?) ?? 0).round();
  return [
    ('Өглөө', v('khotsorsonMinut')),
    ('Цайнаас', v('khotsorsonMinutTsainiiTsag')),
    ('Чөлөөнөөс', v('khotsorsonMinutChuluu')),
    ('Гарах дараагүй', v('khotsorsonMinutGarakh')),
  ].where((x) => x.$2 > 0).toList();
}

String khotsroltiinShaltgaanTekst(Map? m) =>
    khotsroltiinShaltgaan(m).map((x) => '${x.$1} ${x.$2} мин').join(' · ');

/// Хадгалсан төлөв: tuluv талбар, эсвэл дутуу бол чөлөө/тасалсан/хоцролтоос
/// (irtsWeb utils/irtsPeriods.js khadgalsanTuluv-тай ижил дүрэм).
String? _khadgalsanTuluv(Map m) {
  final t = m['tuluv']?.toString();
  if (t != null && t.isNotEmpty && t != 'tsag_tuhaidaa' && irtsTuluvuud.containsKey(t)) return t;
  final hots = _niitKhotsorson(m);
  final chuluutei = asArray(m['chuluuniiTurul']).isNotEmpty;
  final tasalsantai = asArray(m['tasalsanTurul']).isNotEmpty;
  if (chuluutei || tasalsantai) {
    return hots > 0 ? 'hagas' : (chuluutei ? 'chuluu' : 'tasalsan');
  }
  if (m['irsenTsag'] == null) return null;
  return hots > 0 ? 'khotsorson' : 'kheviin';
}

/// Төлөв (вебийн effectiveTuluv-тай ижил). Өнөөдрийн "чөлөө/хагас" өдрийг
/// одоогийн цагаар харуулна: чөлөөнд байгаа үед "Чөлөөтэй", бусад үед ирсэн
/// цагаар нь (хэвийн/хоцорсон) — ажлаа хийж байхад "Хагас" гэж харагдахгүй.
String? bichlegiinTuluv(Map? irts, {DateTime? odoo}) {
  if (irts == null) return null;
  final tuluv = _khadgalsanTuluv(irts);
  if (tuluv != 'chuluu' && tuluv != 'hagas') return tuluv;
  final now = odoo ?? DateTime.now();
  final ognoo = ognooUnshikh(irts['ognoo']);
  if (ognoo == null || ognoo.year != now.year || ognoo.month != now.month || ognoo.day != now.day) {
    return tuluv;
  }
  if (asArray(irts['tasalsanTurul']).isNotEmpty) return tuluv;
  final ueud = asArray(irts['chuluuniiTurul']);
  if (ueud.isEmpty || ueud.any((u) => u['ekhlekhOgnoo'] == null || u['duusakhOgnoo'] == null)) return tuluv;
  final chuluundBaigaa = (irts['yawsanTsag'] != null && chuluundGarsanChuluu(irts, null) != null) ||
      ueud.any((u) {
        if (u['orsonTsag'] != null) return false;
        final ekh = ognooUnshikh(u['ekhlekhOgnoo'])!;
        final tug = ognooUnshikh(u['duusakhOgnoo'])!;
        return !ekh.isAfter(now) && now.isBefore(tug);
      });
  if (chuluundBaigaa) return 'chuluu';
  if (irts['irsenTsag'] == null) return null;
  return _niitKhotsorson(irts) > 0 ? 'khotsorson' : 'kheviin';
}

// ── Сарын нэгтгэл (Нүүр хуудас, Ирцийн тайланд) ──

class SarynDun {
  SarynDun({
    required this.khuvaart,
    required this.ajillasan,
    required this.khotsorson,
    required this.ertTarsan,
    required this.iluu,
    required this.irsenUdur,
    required this.tasalsanUdur,
    required this.ajlynUdur,
  });

  /// Хуваарьт ажиллах ёстой минут (сарын бүх ажлын өдөр)
  final int khuvaart;
  /// Ажилласан минут (backend-ийн ajillasanMinut)
  final int ajillasan;
  final int khotsorson;
  final int ertTarsan;
  final int iluu;
  final int irsenUdur;
  final int tasalsanUdur;
  final int ajlynUdur;

  int get uldsen => (khuvaart - ajillasan).clamp(0, 1 << 30);
  double get khuvi => khuvaart == 0 ? 0 : (ajillasan / khuvaart).clamp(0.0, 1.0);
}

int _tsagMinut(String? t) {
  if (t == null || !t.contains(':')) return 0;
  final p = t.split(':');
  return (int.tryParse(p[0]) ?? 0) * 60 + (int.tryParse(p[1]) ?? 0);
}

/// Нэг өдрийн хуваарьт минут (цайны цагийг хасна).
/// Жилийн календарь (bayaruud) тооцно — irtsBack fondTsagTootsoolol.js
/// ajlynOdorFondToolyo-тэй ижил: баяр/амралт = 0, хагас өдөр = тал,
/// нөхөн ажиллах өдөр = хуваарийн цаг.
int odriinKhuvaartMinut(Map? barilga, DateTime udur, [List<Map<String, dynamic>> bayaruud = const []]) {
  final angilal = odriinAngilal(barilga, udur, bayaruud);
  final kh = angilal.khuvaari;
  if (kh == null) return 0;
  var m = _tsagMinut(kh['khaakhTsag']) - _tsagMinut(kh['neekhTsag']);
  final tsaiAshiglakh = (barilga?['tokhirgoo'] as Map?)?['tsainiiTsagAshiglakhEsekh'] ?? true;
  if (tsaiAshiglakh == true) {
    m -= (_tsagMinut(kh['tsainiiKhaakhTsag']) - _tsagMinut(kh['tsainiiNeekhTsag'])).clamp(0, 600);
  }
  m = m.clamp(0, 24 * 60);
  return angilal.angilal == 'hagas' ? (m / 2).round() : m;
}

/// Тухайн өдөр ажлын өдөр эсэх (баяр/нөхөн ажиллах/хагас өдрийг тооцсон)
bool ajlynOdorEsekh(Map? barilga, DateTime udur, [List<Map<String, dynamic>> bayaruud = const []]) {
  final a = odriinAngilal(barilga, udur, bayaruud).angilal;
  return a == 'ajil' || a == 'hagas';
}

SarynDun sarynDunTootsoo(List<Map> irtsuud, Map? barilga, DateTime sar,
        {List<Map<String, dynamic>> bayaruud = const []}) =>
    khugatsaanyDunTootsoo(irtsuud, barilga, DateTime(sar.year, sar.month, 1), DateTime(sar.year, sar.month + 1, 1),
        bayaruud: bayaruud);

/// [ekh, tug) хугацааны нэгтгэл (өдөр / 7 хоног / сар)
SarynDun khugatsaanyDunTootsoo(List<Map> irtsuud, Map? barilga, DateTime ekh, DateTime tug,
    {List<Map<String, dynamic>> bayaruud = const []}) {
  var khuvaart = 0, ajlynUdur = 0;
  for (var d = DateTime(ekh.year, ekh.month, ekh.day); d.isBefore(tug); d = DateTime(d.year, d.month, d.day + 1)) {
    final m = odriinKhuvaartMinut(barilga, d, bayaruud);
    if (m > 0) {
      khuvaart += m;
      ajlynUdur++;
    }
  }
  int n(dynamic v) => (v as num?)?.round() ?? 0;
  var ajillasan = 0, khotsorson = 0, ertTarsan = 0, iluu = 0, irsen = 0, tasalsan = 0;
  for (final x in irtsuud) {
    ajillasan += n(x['ajillasanMinut']);
    khotsorson += n(x['khotsorsonMinut']) + n(x['khotsorsonMinutTsainiiTsag']) + n(x['khotsorsonMinutChuluu']);
    ertTarsan += n(x['khotsorsonMinutGarakh']);
    iluu += n(x['iluurCagMinut']);
    if (x['irsenTsag'] != null) irsen++;
    if (bichlegiinTuluv(x) == 'tasalsan') tasalsan++;
  }
  return SarynDun(
    khuvaart: khuvaart,
    ajillasan: ajillasan,
    khotsorson: khotsorson,
    ertTarsan: ertTarsan,
    iluu: iluu,
    irsenUdur: irsen,
    tasalsanUdur: tasalsan,
    ajlynUdur: ajlynUdur,
  );
}

/// 6450 → "107ц 30м"
/// Хоцролтыг үргэлж минутаар (ж: 1276 мин)
String minutTekst(int minut) => '$minut мин';

String tsagMinutTekst(int minut) {
  final h = minut ~/ 60, m = minut % 60;
  if (h == 0) return '$mм';
  return m == 0 ? '$hц' : '$hц $mм';
}


/// Өнөөдрийг агуулсан цалингийн сар: тухайн сарын (ажлын өдрөөр тохируулсан)
/// хугацаанаас өмнө бол өмнөх сар, хойно бол дараах сар.
/// Ж: 12/01, хугацаа 12.04–01.04 бол 11-р сар (11.05–12.03).
DateTime odooginTsalingiinSar(Map? barilga, DateTime odoo,
    {List<Map<String, dynamic>> bayaruud = const []}) {
  final udur = DateTime(odoo.year, odoo.month, odoo.day);
  final ue = tsalingiinUeShat(odoo.year, odoo.month, barilga, bayaruud: bayaruud);
  if (udur.isBefore(ue.first.$2)) return DateTime(odoo.year, odoo.month - 1);
  if (!udur.isBefore(ue.last.$3)) return DateTime(odoo.year, odoo.month + 1);
  return DateTime(odoo.year, odoo.month);
}

/// Хос цалингийн 2 үе шат — irtsBack services/fondTsagTootsoolol.js
/// davkharKhugatsaaTseverAvya-тай ижил дүрэм ([ekh, tug) хэлбэрээр, tug-гүй).
/// Тохиргоогүй бол сарыг 1–15, 16–сүүл гэж хоёр хуваана.
/// буцаах: [(ner, ekh, tug)] — tug нь дараагийн өдөр (оролцохгүй)
List<(String, DateTime, DateTime)> tsalingiinUeShat(int jil, int sar, Map? barilga,
    {List<Map<String, dynamic>> bayaruud = const []}) {
  final t = barilga?['tokhirgoo'] as Map? ?? const {};
  final ehnii = (t['ehniiTsalinOgnoo'] as num?)?.toInt();
  final suuliin = (t['suuliinTsalinOgnoo'] as num?)?.toInt();
  if (t['khoyorTsalinEsekh'] != true || ehnii == null || suuliin == null || ehnii == suuliin) {
    return [
      ('1–15', DateTime(jil, sar, 1), DateTime(jil, sar, 16)),
      ('16–сүүл', DateTime(jil, sar, 16), DateTime(jil, sar + 1, 1)),
    ];
  }
  int tushaa(int j, int s, int o) {
    final urt = DateTime(j, s + 1, 0).day;
    return o < 1 ? 1 : (o > urt ? urt : o);
  }
  final ehniiOdor = tushaa(jil, sar, ehnii);
  final p1Sar = suuliin < ehnii ? DateTime(jil, sar) : DateTime(jil, sar - 1);
  final p1Ekh = DateTime(p1Sar.year, p1Sar.month, tushaa(p1Sar.year, p1Sar.month, suuliin));
  final p2Sar = suuliin > ehnii ? DateTime(jil, sar) : DateTime(jil, sar + 1);
  final p2Tug = DateTime(p2Sar.year, p2Sar.month, tushaa(p2Sar.year, p2Sar.month, suuliin));
  // irtsBack davkharKhugatsaaAvya: цалин бодох өдөр амралтын өдөр (Бя/Ня, баяр)
  // таарвал өмнөх ажлын өдөр рүү урагшилна (ж: 12/5 Бямба → 12/4 Баасан),
  // үе шат нь дараагийн цалин бодох өдрийн өмнөх сүүлийн ажлын өдрөөр дуусна.
  DateTime omnokhAjlyn(DateTime d) {
    var x = DateTime(d.year, d.month, d.day);
    for (var i = 0; i < 31 && !ajlynOdorEsekh(barilga, x, bayaruud); i++) {
      x = DateTime(x.year, x.month, x.day - 1);
    }
    return x;
  }
  DateTime daraaOdor(DateTime d) => DateTime(d.year, d.month, d.day + 1);
  DateTime omnokhOdor(DateTime d) => DateTime(d.year, d.month, d.day - 1);
  final tasalbar1 = omnokhAjlyn(p1Ekh);
  final tasalbarEhnii = omnokhAjlyn(DateTime(jil, sar, ehniiOdor));
  final tasalbar2 = omnokhAjlyn(p2Tug);
  return [
    ('Эхний цалин', tasalbar1, daraaOdor(omnokhAjlyn(omnokhOdor(tasalbarEhnii)))),
    ('Сүүлийн цалин', tasalbarEhnii, daraaOdor(omnokhAjlyn(omnokhOdor(tasalbar2)))),
  ];
}
