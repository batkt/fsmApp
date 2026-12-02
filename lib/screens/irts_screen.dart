import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/cleaning_task.dart';
import '../services/irts_service.dart';
import '../services/irts_socket.dart';
import '../services/push_notification_service.dart';
import '../services/task_service.dart';
import '../services/timezone_service.dart';
import '../theme/app_theme.dart';
import '../utils/irts_logic.dart';
import 'irts_tailan_screen.dart';
import 'profail_tses_screen.dart';
import '../widgets/irts_gazriin_zurag.dart';
import '../widgets/gradient_tolgoi.dart';

const _tabular = [FontFeature.tabularFigures()];
const _brand = Color(0xFFF18F02);
const _garag = ['Даваа', 'Мягмар', 'Лхагва', 'Пүрэв', 'Баасан', 'Бямба', 'Ням'];
const _garagTovch = ['Да', 'Мя', 'Лх', 'Пү', 'Ба', 'Бя', 'Ня'];

String _hm(DateTime? d) =>
    d == null ? '--:--' : '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
String _md(DateTime d) => '${d.month.toString().padLeft(2, '0')}.${d.day.toString().padLeft(2, '0')}';
String _ymd(DateTime d) => '${d.year}.${_md(d)}';

/// Ирц: дээр нь том бүртгэлийн товч, доор нь чирэгддэг самбар
/// (Цаг бүртгэл: өнөөдөр + энэ долоо хоног; Хүсэлт: миний хүсэлтүүд).
class IrtsScreen extends StatefulWidget {
  const IrtsScreen({super.key, this.onLogout});
  /// irts хэрэглэгчид өөр таб байхгүй тул гарах товч энд харагдана
  final VoidCallback? onLogout;
  @override
  State<IrtsScreen> createState() => _IrtsScreenState();
}

class _IrtsScreenState extends State<IrtsScreen> with SingleTickerProviderStateMixin {
  Map<String, dynamic>? _barilga;
  Map<String, dynamic>? _unuudur;
  List<Map<String, dynamic>> _doloo = [];
  List<Map<String, dynamic>> _khuseltuud = [];
  DateTime _odoo = DateTime.now();
  bool _achaallaj = true;
  bool _burtgej = false;
  /// Бүртгэсний дараах богино түр хүлээлт — товч дараагийн үйлдэл (жишээ нь
  /// "Гарах") болж хувирахад давхар товшилтоор санамсаргүй бүртгэхээс сэргийлнэ.
  bool _khuleelt = false;
  Timer? _khuleeltTimer;
  StreamSubscription? _socketSub;
  Timer? _socketDebounce;
  String? _aldaa;
  Timer? _tsag;
  late final AnimationController _impuls =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 2200))..repeat();

  DateTime get _doloonEkh {
    final d = DateTime(_odoo.year, _odoo.month, _odoo.day);
    return d.subtract(Duration(days: d.weekday - 1));
  }

  @override
  void initState() {
    super.initState();
    _achaallaya();
    // Вебээс хүсэлт батлах, ирц засах зэрэгт өөрийн ирц/хүсэлтийг шууд шинэчилнэ
    _socketSub = IrtsSocket.minii.listen((_) {
      _socketDebounce?.cancel();
      _socketDebounce = Timer(const Duration(milliseconds: 500), () {
        if (mounted && !_burtgej) _achaallaya();
      });
    });
    _tsag = Timer.periodic(const Duration(seconds: 20), (_) {
      if (mounted) setState(() => _odoo = DateTime.now());
    });
  }

  @override
  void dispose() {
    _tsag?.cancel();
    _khuleeltTimer?.cancel();
    _socketSub?.cancel();
    _socketDebounce?.cancel();
    _impuls.dispose();
    super.dispose();
  }

  Future<void> _achaallaya() async {
    try {
      // Барилгыг эхэлж тодорхойлно (барилга оноогоогүй Admin бол байгууллагын эхнийх)
      final barilga = await IrtsService.barilgaAvya();
      if (IrtsService.barilgiinId == null) {
        if (!mounted) return;
        setState(() {
          _achaallaj = false;
          _aldaa = 'Байгууллагад барилга бүртгэгдээгүй байна. Удирдлагадаа хандана уу.';
        });
        return;
      }
      final ekh = _doloonEkh;
      final res = await Future.wait([
        IrtsService.unuudriinIrts(),
        IrtsService.khugatsaanyIrts(ekh, ekh.add(const Duration(days: 7))),
        IrtsService.miniiKhuseltuud(),
      ]);
      if (!mounted) return;
      setState(() {
        _barilga = barilga;
        _unuudur = res[0] as Map<String, dynamic>?;
        _doloo = res[1] as List<Map<String, dynamic>>;
        _khuseltuud = res[2] as List<Map<String, dynamic>>;
        _aldaa = null;
        _achaallaj = false;
        _odoo = DateTime.now();
      });
      _tsainiiSanuulga();
      _chuluuniiSanuulga();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _achaallaj = false;
        _aldaa = e is IrtsAldaa ? e.message : 'Ирцийн сервертэй холбогдож чадсангүй. Интернэтээ шалгаад дахин оролдоно уу.';
      });
    }
  }

  /// Цайны цаг эхлэх/дуусах үед утсанд сануулга товлоно.
  /// - Эхлэх: ирсэн, гараагүй, цайнд гараагүй, тэр үед чөлөөтэй биш бол.
  /// - Дуусах: цайнд гарсан боловч буцаж ороогүй бол.
  void _tsainiiSanuulga() {
    final irts = _unuudur;
    final now = DateTime.now();
    final tokhirgoo = _barilga?['tokhirgoo'] as Map? ?? const {};
    final tsag = odriinKhuvaari(_barilga, now);
    final ekh = tsagiigOgnoo(tsag?['tsainiiNeekhTsag'], now);
    final tug = tsagiigOgnoo(tsag?['tsainiiKhaakhTsag'], now);
    final idevkhtei = (tokhirgoo['tsainiiTsagAshiglakhEsekh'] ?? true) == true &&
        irts?['irsenTsag'] != null &&
        irts?['yawsanTsag'] == null &&
        irts?['amralt'] == null &&
        irts?['tuluv'] != 'amralt';
    final tsaiGarsan = irts?['tsainiiGarsanTsag'] != null;
    final tsaiIrsen = irts?['tsainiiIrsenTsag'] != null;
    // Цайны цаг эхлэхэд батлагдсан чөлөөтэй бол "цайны цаг боллоо" хэрэггүй
    final chuluundBaina = ekh != null &&
        asArray(irts?['chuluuniiTurul']).any((u) {
          final e = ognooUnshikh(u['ekhlekhOgnoo']);
          final d = ognooUnshikh(u['duusakhOgnoo']);
          return e != null && d != null && !ekh.isBefore(e) && ekh.isBefore(d);
        });
    PushNotificationService.tsainiiSanuulgaTovlokh(
      neekh: idevkhtei && !tsaiGarsan && !chuluundBaina ? ekh : null,
      khaakh: idevkhtei && tsaiGarsan && !tsaiIrsen ? tug : null,
    );
  }

  /// Батлагдсан чөлөөний гарах / орох цагт сануулга товлоно (өнөөдөр + 7 хоног).
  /// - Гарах: чөлөө ажлын эхлэх цагаас хойш эхэлдэг бөгөөд одоохондоо гараагүй бол.
  /// - Орох: чөлөө ажил тарахаас өмнө дуусдаг бөгөөд буцаж ороогүй бол.
  void _chuluuniiSanuulga() {
    final now = DateTime.now();
    final unuudur = DateTime(now.year, now.month, now.day);
    final garakh = <DateTime>[];
    final orokh = <DateTime>[];

    void nemekh(DateTime ekh, DateTime tug, {bool garsan = false, bool orson = false}) {
      final kh = odriinKhuvaari(_barilga, ekh);
      final neekh = tsagiigOgnoo(kh?['neekhTsag'], ekh);
      final khaakh = tsagiigOgnoo(kh?['khaakhTsag'], ekh);
      if (!garsan && (neekh == null || ekh.isAfter(neekh))) garakh.add(ekh);
      if (!orson && (khaakh == null || tug.isBefore(khaakh))) orokh.add(tug);
    }

    // 1) Өнөөдрийн ирцэд бүртгэгдсэн чөлөө (гарсан/орсон эсэх мэдэгдэнэ)
    final irts = _unuudur;
    final unuudriinChuluu = <String>{};
    final chuluundGarsan = irts != null ? chuluundGarsanChuluu(irts, null) : null;
    for (final u in asArray(irts?['chuluuniiTurul'])) {
      final ekh = ognooUnshikh(u['ekhlekhOgnoo']);
      final tug = ognooUnshikh(u['duusakhOgnoo']);
      if (ekh == null || tug == null) continue;
      unuudriinChuluu.add('${ekh.toIso8601String()}|${tug.toIso8601String()}');
      nemekh(ekh, tug,
          garsan: chuluuniiGarsanTsag(u, irts, DateTime.now()) != null || identical(u, chuluundGarsan),
          orson: u['orsonTsag'] != null);
    }

    // 2) Батлагдсан чөлөөний хүсэлтүүд (ирцэд хараахан ороогүй өдрүүд)
    for (final h in _khuseltuud) {
      if (h['turulKhuselt'] != 'chuluu' || h['tuluv'] != 'zuvshurulusen') continue;
      final a = ognooUnshikh(h['ognoo']);
      if (a == null) continue;
      final b = ognooUnshikh(h['duusakhOgnoo']) ?? a;
      for (var d = DateTime(a.year, a.month, a.day);
          !d.isAfter(DateTime(b.year, b.month, b.day));
          d = d.add(const Duration(days: 1))) {
        if (d.isBefore(unuudur) || d.difference(unuudur).inDays > 7) continue;
        final ekh = tsagiigOgnoo(h['ekhlekhTsag']?.toString(), d);
        final tug = tsagiigOgnoo(h['duusakhTsag']?.toString(), d);
        if (ekh == null || tug == null || !tug.isAfter(ekh)) continue;
        if (unuudriinChuluu.contains('${ekh.toIso8601String()}|${tug.toIso8601String()}')) continue;
        // Өнөөдөр ирцэд аль хэдийн орсон чөлөөтэй давхцвал алгасна
        if (d == unuudur && unuudriinChuluu.isNotEmpty) continue;
        nemekh(ekh, tug);
      }
    }

    PushNotificationService.chuluuniiSanuulgaTovlokh(garakh: garakh, orokh: orokh);
  }

  /// Өнөөдөр "Хийгдэж байна" төлөвтэй үлдсэн өөрийн ажлууд.
  /// FSM эрхгүй эсвэл сервертэй холбогдож чадаагүй бол хоосон.
  Future<List<CleaningTask>> _khiigdejBuiAjluud() async {
    try {
      final unuudur = TimezoneService.nowMongolia();
      final ajluud = await TaskService.assignedTasks().timeout(const Duration(seconds: 8));
      return ajluud
          .map(CleaningTask.fromApi)
          .where((t) => t.status == TaskStatus.inProgress && t.isOnDay(unuudur))
          .toList();
    } catch (_) {
      return const [];
    }
  }

  /// Орой гарахаас өмнө "Хийгдэж байна" ажил байвал шалтгаан бичүүлнэ.
  /// null — гарахыг цуцалсан; (shaltgaan: null) — дуусаагүй ажил алга;
  /// (shaltgaan: '...') — шалтгаантай гарна (ирцэд хадгалагдана).
  Future<({String? shaltgaan, List<String> ajluud})?> _garakhShalgakh() async {
    final ajluud = await _khiigdejBuiAjluud();
    if (ajluud.isEmpty || !mounted) return (shaltgaan: null, ajluud: const <String>[]);
    final c = context.colors;
    final shaltgaanCtrl = TextEditingController();
    final shaltgaan = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) {
          final bichsen = shaltgaanCtrl.text.trim().isNotEmpty;
          return AlertDialog(
            backgroundColor: c.cardBackground,
            icon: Icon(Icons.warning_amber_rounded, color: _brand, size: 32),
            title: Text('Дуусаагүй ажил байна',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w500, color: c.primary)),
            content: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Өнөөдрийн дараах ажил "Хийгдэж байна" төлөвтэй байна. Дуусгаагүй бол шалтгаанаа бичээд гарна уу.',
                    style: TextStyle(fontSize: 14, color: c.mutedForeground)),
                const SizedBox(height: 12),
                for (final t in ajluud.take(5))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(children: [
                      Icon(Icons.play_circle_outline_rounded, size: 18, color: _brand),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(t.title,
                            maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, color: c.primary)),
                      ),
                    ]),
                  ),
                if (ajluud.length > 5)
                  Text('+${ajluud.length - 5} бусад', style: TextStyle(fontSize: 12, color: c.mutedForeground)),
                const SizedBox(height: 12),
                TextField(
                  controller: shaltgaanCtrl,
                  maxLines: 3,
                  minLines: 2,
                  maxLength: 300,
                  onChanged: (_) => setD(() {}),
                  style: TextStyle(fontSize: 14, color: c.primary),
                  decoration: InputDecoration(
                    hintText: 'Яагаад дуусгаагүй вэ? (заавал)',
                    hintStyle: TextStyle(fontSize: 14, color: c.mutedForeground),
                    isDense: true,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(color: _brand),
                    ),
                  ),
                ),
              ]),
            ),
            actionsAlignment: MainAxisAlignment.spaceBetween,
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text('Буцах', style: TextStyle(fontSize: 14, color: c.mutedForeground)),
              ),
              ElevatedButton(
                onPressed: bichsen ? () => Navigator.pop(ctx, shaltgaanCtrl.text.trim()) : null,
                style: ElevatedButton.styleFrom(backgroundColor: _brand, foregroundColor: Colors.white, elevation: 0),
                child: const Text('Шалтгаантай гарах', style: TextStyle(fontSize: 14)),
              ),
            ],
          );
        },
      ),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => shaltgaanCtrl.dispose());
    if (shaltgaan == null || shaltgaan.isEmpty) return null;
    return (shaltgaan: shaltgaan, ajluud: ajluud.map((t) => t.title).toList());
  }

  Future<void> _burtguulye(IrtsUildel uildel) async {
    final turul = uildel.turul;
    if (turul == null || _burtgej || _khuleelt) return;
    setState(() => _burtgej = true);
    // Орой гарахад өнөөдрийн "Хийгдэж байна" ажлыг шалгана (чөлөөнд гарахад биш)
    String? duusaagviShaltgaan;
    List<String> duusaagviAjluud = const [];
    if (uildel == IrtsUildel.garakh) {
      final shalgalt = await _garakhShalgakh();
      if (shalgalt == null) {
        if (mounted) setState(() => _burtgej = false);
        return;
      }
      duusaagviShaltgaan = shalgalt.shaltgaan;
      duusaagviAjluud = shalgalt.ajluud;
    }
    try {
      await IrtsService.burtguulye(turul,
          duusaagviShaltgaan: duusaagviShaltgaan, duusaagviAjluud: duusaagviAjluud);
      if (mounted) {
        _khuleelt = true;
        _khuleeltTimer?.cancel();
        _khuleeltTimer = Timer(const Duration(seconds: 3), () {
          if (mounted) setState(() => _khuleelt = false);
        });
      }
      await _achaallaya();
      if (mounted) _medegdel('${uildel.burtgesen}, ${_hm(DateTime.now())}');
    } catch (e) {
      if (mounted) _medegdel(e.toString(), aldaa: true);
    } finally {
      if (mounted) setState(() => _burtgej = false);
    }
  }

  void _medegdel(String text, {bool aldaa = false}) {
    final c = context.colors;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(text),
      behavior: SnackBarBehavior.floating,
      backgroundColor: aldaa ? c.destructive : c.primary,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (MediaQuery.of(context).disableAnimations) {
      _impuls.stop();
    } else if (!_impuls.isAnimating) {
      _impuls.repeat();
    }
    if (_achaallaj) {
      return Scaffold(
        backgroundColor: c.loginBackground,
        body: const Center(child: CircularProgressIndicator(color: _brand)),
      );
    }
    final uildel = iluuTsagtaiUildel(
        irtsiinUildel(irts: _unuudur, barilga: _barilga, odoo: _odoo), _khuseltuud, _odoo);
    Widget deed(double doodZai) => _DeedKhesek(
      doodZai: doodZai,
      odoo: _odoo,
      barilga: _barilga,
      uildel: uildel,
      burtgej: _burtgej || _khuleelt,
      impuls: _impuls,
      onTap: () => _burtguulye(uildel),
      onLogout: widget.onLogout,
      aldaa: _aldaa,
      onDakhin: _achaallaya,
    );
    Widget samba(ScrollController? sc) => _Samba(
          scroll: sc,
          odoo: _odoo,
          barilga: _barilga,
          irts: _unuudur,
          doloo: _doloo,
          doloonEkh: _doloonEkh,
          khuseltuud: _khuseltuud,
          onRefresh: _achaallaya,
        );

    return Scaffold(
      backgroundColor: c.loginBackground,
      body: LayoutBuilder(builder: (context, box) {
        // iPad, Fold дэлгэсэн, хэвтээ утас: зүүн талд товч, баруун талд самбар
        if (box.maxWidth >= 720 || box.maxWidth > box.maxHeight * 1.3) {
          return Row(children: [
            Expanded(flex: 5, child: deed(0)),
            Expanded(
              flex: 6,
              child: SafeArea(
                left: false,
                child: Container(
                  margin: const EdgeInsets.fromLTRB(0, 12, 12, 12),
                  decoration: BoxDecoration(color: c.cardBackground, borderRadius: BorderRadius.circular(28)),
                  child: ClipRRect(borderRadius: BorderRadius.circular(28), child: samba(null)),
                ),
              ),
            ),
          ]);
        }
        // Timely шиг: газрын зураг бүтэн дэлгэц, самбар доор хураагдсан
        // (табууд + "Өнөөдөр" л харагдана), дээш чирэхэд дэлгэрнэ.
        const kharagdakh = 156.0;
        final ekhKhemjee = (kharagdakh / box.maxHeight).clamp(0.12, 0.5);
        return Stack(children: [
          Positioned.fill(child: deed(kharagdakh - 28)),
          DraggableScrollableSheet(
            initialChildSize: ekhKhemjee,
            minChildSize: ekhKhemjee,
            maxChildSize: 0.92,
            snap: true,
            builder: (context, sc) => Container(
              decoration: BoxDecoration(
                color: c.cardBackground,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
                boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.08), blurRadius: 20, offset: const Offset(0, -4))],
              ),
              child: samba(sc),
            ),
          ),
        ]);
      }),
    );
  }
}

/// Дээд хэсэг: барилга, цаг, том дугуй бүртгэлийн товч
class _DeedKhesek extends StatelessWidget {
  const _DeedKhesek({
    required this.odoo,
    required this.barilga,
    required this.uildel,
    required this.burtgej,
    required this.impuls,
    required this.onTap,
    required this.onDakhin,
    this.doodZai = 0,
    this.onLogout,
    this.aldaa,
  });
  final DateTime odoo;
  final Map? barilga;
  final IrtsUildel uildel;
  final bool burtgej;
  final Animation<double> impuls;
  final VoidCallback onTap;
  final VoidCallback onDakhin;
  /// Доод самбарын харагдах өндөр — товч, газрын зургийн товчнууд түүний дээр байрлана
  final double doodZai;
  final VoidCallback? onLogout;
  final String? aldaa;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final idevkhtei = uildel.turul != null && !burtgej;
    // Үйлдэл бүр өөрийн өнгөтэй: Орох — цэнхэр, Цай — шар/ногоон, Гарах — улбар
    final gradient = !idevkhtei
        ? const [Color(0xFFCBD5E1), Color(0xFF94A3B8)]
        : switch (uildel) {
            IrtsUildel.orokh || IrtsUildel.chuluunaasOrokh || IrtsUildel.orokhIluu => const [Color(0xFFF6B003), _brand],
            IrtsUildel.tsainiiGarakh => const [Color(0xFFFBBF24), Color(0xFFEA8A0C)],
            IrtsUildel.tsainiiOrokh => const [Color(0xFF2DD4BF), Color(0xFF0F8F86)],
            IrtsUildel.garakhChuluu => const [Color(0xFF38BDF8), Color(0xFF0369A1)],
            _ => const [Color(0xFFFF8A65), Color(0xFFE5484D)],
          };
    final ungu = gradient.last;
    final ikon = switch (uildel) {
      IrtsUildel.orokh || IrtsUildel.chuluunaasOrokh => Icons.login_rounded,
      IrtsUildel.orokhIluu => Icons.more_time_rounded,
      IrtsUildel.tsainiiGarakh => Icons.coffee_rounded,
      IrtsUildel.tsainiiOrokh => Icons.work_outline_rounded,
      IrtsUildel.garakh || IrtsUildel.garakhChuluu || IrtsUildel.garakhHulee => Icons.logout_rounded,
      IrtsUildel.garakhIluu => Icons.more_time_rounded,
      IrtsUildel.amralt => Icons.beach_access_rounded,
      _ => Icons.check_rounded,
    };
    final tailbar = switch (uildel) {
      IrtsUildel.garakhHulee => 'Цайны дараа хэсэг хугацаанд гарах боломжгүй',
      IrtsUildel.chuluunaasOrokh => 'Чөлөөнөөс буцаж ирснээ бүртгүүлнэ',
      IrtsUildel.orokhIluu => 'Зөвшөөрөгдсөн илүү цагаа эхлэхэд дарна',
      IrtsUildel.garakhIluu => 'Илүү цаг дуусахад дарж бүртгүүлнэ',
      _ => null,
    };
    final tovchNer = switch (uildel) {
      IrtsUildel.duussan => 'Дууссан',
      IrtsUildel.amralt => 'Амралт',
      _ => uildel.tovch,
    };

    // Арын давхарга: OpenStreetMap газрын зураг (миний байршил, оффисын бүс)
    return Stack(children: [
      Positioned.fill(child: IrtsGazriinZurag(doodZai: doodZai + 36)),
      SafeArea(
        top: false,
        bottom: false,
        right: false,
        child: LayoutBuilder(builder: (context, box) {
          final r = (math.min(box.maxHeight, box.maxWidth) * 0.17).clamp(46.0, 80.0);
          return Column(children: [
            GradientTolgoi(
              garchig: 'Ирц',
              butsakh: false,
              garchigWidget: Row(children: [
                const Icon(Icons.location_on_rounded, size: 18, color: Colors.white),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    barilga?['ner']?.toString() ?? 'Барилга',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ]),
              uildluud: [
                if (onLogout != null)
                  GradientTolgoi.tovch(
                    icon: Icons.person_outline_rounded,
                    tailbar: 'Профайл',
                    onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => ProfailTsesScreen(onLogout: onLogout!, irtsKharagdakh: true),
                    )),
                  ),
              ],
            ),
            if (aldaa != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                child: Material(
                  color: c.destructive.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(14),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
                    child: Row(children: [
                      Expanded(child: Text(aldaa!, style: TextStyle(fontSize: 14, color: c.destructive))),
                      TextButton(onPressed: onDakhin, child: const Text('Дахин ачаалах')),
                    ]),
                  ),
                ),
              ),
            Expanded(
              child: Align(
                alignment: Alignment.bottomCenter,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460),
                  child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    // Бүртгэлийн карт: цаг + том товч (газрын зургийн тэмдэгт шиг дугуй биш)
                    _BurtgelTovch(
                      r: r,
                      gradient: gradient,
                      ungu: ungu,
                      ikon: ikon,
                      ner: tovchNer,
                      tsag: _hm(odoo),
                      idevkhtei: idevkhtei,
                      burtgej: burtgej,
                      impuls: impuls,
                      onTap: onTap,
                    ),
                    if (tailbar != null) ...[
                      const SizedBox(height: 8),
                      Center(
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(99)),
                          child: Text(tailbar, textAlign: TextAlign.center, style: TextStyle(fontSize: 14, color: c.mutedForeground)),
                        ),
                      ),
                    ],
                  ]),
                ),
                ),
              ),
            ),
            SizedBox(height: doodZai + 36),
          ]);
        }),
      ),
    ]);
  }
}

/// Бүртгэлийн том товч: градиент дугуй, зөөлөн импульс, дарахад жижгэрнэ
class _BurtgelTovch extends StatefulWidget {
  const _BurtgelTovch({
    required this.r,
    required this.gradient,
    required this.ungu,
    required this.ikon,
    required this.ner,
    required this.tsag,
    required this.idevkhtei,
    required this.burtgej,
    required this.impuls,
    required this.onTap,
  });
  final double r;
  final List<Color> gradient;
  final Color ungu;
  final IconData ikon;
  final String ner, tsag;
  final bool idevkhtei, burtgej;
  final Animation<double> impuls;
  final VoidCallback onTap;
  @override
  State<_BurtgelTovch> createState() => _BurtgelTovchState();
}

class _BurtgelTovchState extends State<_BurtgelTovch> {
  bool _darsan = false;

  static const _garag = ['Даваа', 'Мягмар', 'Лхагва', 'Пүрэв', 'Баасан', 'Бямба', 'Ням'];

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ungu = widget.ungu;
    final odoo = DateTime.now();
    return Semantics(
      button: true,
      enabled: widget.idevkhtei,
      label: widget.ner,
      child: Container(
        padding: const EdgeInsets.fromLTRB(18, 14, 12, 14),
        decoration: BoxDecoration(
          color: c.cardBackground,
          borderRadius: BorderRadius.circular(26),
          boxShadow: [
            BoxShadow(color: Colors.black.withValues(alpha: 0.10), blurRadius: 24, offset: const Offset(0, 10)),
          ],
        ),
        child: Row(children: [
          // Цаг, огноо
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(widget.tsag,
                  style: TextStyle(
                    fontSize: 32,
                    height: 1.1,
                    fontWeight: FontWeight.w500,
                    letterSpacing: -0.5,
                    color: c.primary,
                    fontFeatures: _tabular,
                  )),
              const SizedBox(height: 2),
              Text('${_garag[odoo.weekday - 1]}, ${odoo.month}-р сарын ${odoo.day}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 14, color: c.mutedForeground)),
            ]),
          ),
          const SizedBox(width: 10),
          // Үйлдлийн товч
          GestureDetector(
            onTapDown: widget.idevkhtei ? (_) => setState(() => _darsan = true) : null,
            onTapCancel: () => setState(() => _darsan = false),
            onTapUp: (_) => setState(() => _darsan = false),
            onTap: widget.idevkhtei
                ? () {
                    HapticFeedback.mediumImpact();
                    widget.onTap();
                  }
                : null,
            child: AnimatedScale(
              scale: _darsan ? 0.95 : 1,
              duration: const Duration(milliseconds: 120),
              curve: Curves.easeOut,
              child: AnimatedBuilder(
                animation: widget.impuls,
                builder: (_, child) => Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: widget.idevkhtei
                        ? [
                            BoxShadow(
                              color: ungu.withValues(alpha: 0.25 + 0.20 * (1 - (widget.impuls.value - 0.5).abs() * 2)),
                              blurRadius: 18,
                              offset: const Offset(0, 6),
                            ),
                          ]
                        : null,
                  ),
                  child: child,
                ),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  height: 64,
                  constraints: const BoxConstraints(minWidth: 132),
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: widget.gradient),
                  ),
                  child: widget.burtgej
                      ? const Center(
                          child: SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.4),
                          ),
                        )
                      : Row(mainAxisSize: MainAxisSize.min, children: [
                          Container(
                            padding: const EdgeInsets.all(7),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.22),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(widget.ikon, color: Colors.white, size: 20),
                          ),
                          const SizedBox(width: 10),
                          Text(widget.ner,
                              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w500, color: Colors.white)),
                        ]),
                ),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

/// Доод самбар: Цаг бүртгэл (хүсэлт нь Нүүр → Хүсэлт хуудсанд)
class _Samba extends StatelessWidget {
  const _Samba({
    required this.scroll,
    required this.odoo,
    required this.barilga,
    required this.irts,
    required this.doloo,
    required this.doloonEkh,
    required this.khuseltuud,
    required this.onRefresh,
  });
  final ScrollController? scroll;
  final DateTime odoo;
  final Map? barilga;
  final Map? irts;
  final List<Map<String, dynamic>> doloo;
  final DateTime doloonEkh;
  final List<Map<String, dynamic>> khuseltuud;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(children: [
      Expanded(
        child: RefreshIndicator(
          color: _brand,
          onRefresh: onRefresh,
          child: ListView(
            controller: scroll,
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
            children: [
              if (scroll != null)
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 14),
                    decoration: BoxDecoration(color: c.border, borderRadius: BorderRadius.circular(2)),
                  ),
                ),
              // Хүсэлт энд биш — Нүүр хуудасны "Хүсэлт" хэсгээс тусдаа хуудсаар нээгдэнэ
              ..._tsagBurtgel(context, c),
            ],
          ),
        ),
      ),
    ]);
  }

  List<Widget> _tsagBurtgel(BuildContext context, AppColorScheme c) {
    final kh = odriinKhuvaari(barilga, odoo);
    final irsen = ognooUnshikh(irts?['irsenTsag']);
    // Чөлөөнд гарсан (буцаж ороогүй) бол yawsanTsag нь чөлөөний гарсан цаг
    final chuluundGarsan = irts != null ? chuluundGarsanChuluu(irts, null) : null;
    final yawsan = chuluundGarsan != null ? null : ognooUnshikh(irts?['yawsanTsag']);
    var ajillasan = (irts?['ajillasanMinut'] as num?)?.round() ?? 0;
    if (ajillasan == 0 && irsen != null) ajillasan = (yawsan ?? odoo).difference(irsen).inMinutes.clamp(0, 24 * 60);
    final tuluv = bichlegiinTuluv(irts, odoo: odoo);
    final tsaiGarsan = ognooUnshikh(irts?['tsainiiGarsanTsag']);
    final tsaiOrson = ognooUnshikh(irts?['tsainiiIrsenTsag']);
    final chuluunuud = asArray(irts?['chuluuniiTurul']);
    final doloonMap = {
      for (final x in doloo)
        if (ognooUnshikh(x['ognoo']) != null) _md(ognooUnshikh(x['ognoo'])!): x,
    };
    return [
      Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Text('Өнөөдөр', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w500, color: c.primary)),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            '${_ymd(odoo)} (${_garagTovch[odoo.weekday - 1]})  ${kh == null ? 'Хуваарьгүй' : '${kh['neekhTsag']}–${kh['khaakhTsag']}'}',
            textAlign: TextAlign.right,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 14, color: c.mutedForeground, fontFeatures: _tabular),
          ),
        ),
      ]),
      const SizedBox(height: 8),
      _UtgaMur(ner: 'Ирсэн цаг', utga: _hm(irsen)),
      if (tsaiGarsan != null || tsaiOrson != null)
        _UtgaMur(ner: 'Цай (гарсан · орсон)', utga: '${_hm(tsaiGarsan)} · ${_hm(tsaiOrson)}'),
      for (final u in chuluunuud)
        _UtgaMur(
          ner: 'Чөлөө ${_hm(ognooUnshikh(u['ekhlekhOgnoo']))}–${_hm(ognooUnshikh(u['duusakhOgnoo']))}',
          utga: '${_hm(identical(u, chuluundGarsan) ? ognooUnshikh(irts?['yawsanTsag']) : chuluuniiGarsanTsag(u, irts, odoo))}'
              ' · ${_hm(ognooUnshikh(u['orsonTsag']))}',
          ungu: const Color(0xFF0EA5E9),
        ),
      _UtgaMur(ner: 'Явсан цаг', utga: _hm(yawsan)),
      _UtgaMur(ner: 'Ажилласан цаг', utga: tsagMinutTekst(ajillasan)),
      if (tuluv != null) _UtgaMur(ner: 'Төлөв', utga: irtsTuluvuud[tuluv]!.ner, ungu: irtsTuluvuud[tuluv]!.ungu),
      // Яагаад хоцорсон: өглөө / цайнаас / гарах дараагүй
      for (final (ner, min) in khotsroltiinShaltgaan(irts))
        _UtgaMur(ner: 'Хоцролт · $ner', utga: '$min мин', ungu: irtsTuluvuud['khotsorson']!.ungu),
      const SizedBox(height: 22),
      Row(children: [
        Expanded(
          child: Text('Энэ долоо хоногийн ирц', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w500, color: c.primary)),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const IrtsTailanScreen())),
          style: TextButton.styleFrom(foregroundColor: _brand, padding: const EdgeInsets.symmetric(horizontal: 6)),
          child: const Row(mainAxisSize: MainAxisSize.min, children: [
            Text('Дэлгэрэнгүй', style: TextStyle(fontWeight: FontWeight.w500)),
            Icon(Icons.chevron_right_rounded, size: 20),
          ]),
        ),
      ]),
      Text('${_ymd(doloonEkh)} - ${_ymd(doloonEkh.add(const Duration(days: 6)))}',
          style: TextStyle(fontSize: 14, color: c.mutedForeground, fontFeatures: _tabular)),
      const SizedBox(height: 10),
      Container(
        decoration: BoxDecoration(border: Border.all(color: c.border), borderRadius: BorderRadius.circular(16)),
        clipBehavior: Clip.antiAlias,
        child: Column(children: [
          Container(
            color: _brand.withValues(alpha: 0.08),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            child: _DolooMur(
              udur: Text('Өдөр', style: _gTolgoi(c)),
              irsen: Text('Ирсэн', style: _gTolgoi(c)),
              yawsan: Text('Явсан', style: _gTolgoi(c)),
              aj: Text('А/цаг', style: _gTolgoi(c)),
              tuluv: Text('Төлөв', style: _gTolgoi(c), textAlign: TextAlign.center),
            ),
          ),
          for (var i = 0; i < 7; i++) _dolooMur(c, doloonEkh.add(Duration(days: i)), doloonMap),
        ]),
      ),
    ];
  }

  Widget _dolooMur(AppColorScheme c, DateTime d, Map<String, Map<String, dynamic>> doloonMap) {
    final x = doloonMap[_md(d)];
    final ajlyn = odriinKhuvaari(barilga, d) != null;
    final ireedui = d.isAfter(odoo);
    final t = bichlegiinTuluv(x, odoo: odoo);
    // Ирцийн бичлэггүй өдөр батлагдсан чөлөө / амралт байвал "Ирээгүй" биш
    final khuselt = t == null ? _batlagdsanKhuselt(d) : null;
    final (tuluvNer, tuluvUngu) = t != null
        ? (irtsTuluvuud[t]!.ner, irtsTuluvuud[t]!.ungu)
        : khuselt != null
            ? khuselt
            : !ajlyn
                ? ('Амралт', const Color(0xFF94A3B8))
                : ireedui
                    ? ('—', const Color(0xFF94A3B8))
                    : ('Ирээгүй', const Color(0xFFF43F5E));
    final aj = (x?['ajillasanMinut'] as num?)?.round() ?? 0;
    final unuudur = _md(d) == _md(odoo);

    // Чөлөөнд "Гарах" дарсан ч буцаж ороогүй бол yawsanTsag нь чөлөөний гарсан цаг
    final chuluundGarsan = x != null ? chuluundGarsanChuluu(x, null) : null;
    final yawsan = chuluundGarsan != null ? null : ognooUnshikh(x?['yawsanTsag']);
    final delgerengui = <Widget>[];
    final tsaiGarsan = ognooUnshikh(x?['tsainiiGarsanTsag']);
    final tsaiOrson = ognooUnshikh(x?['tsainiiIrsenTsag']);
    if (tsaiGarsan != null || tsaiOrson != null) {
      delgerengui.add(_delgerenguiMur(c, Icons.coffee_rounded, const Color(0xFFEA8A0C), 'Цай',
          'гарсан ${_hm(tsaiGarsan)} · орсон ${_hm(tsaiOrson)}'));
    }
    final khotsrolt = khotsroltiinShaltgaanTekst(x);
    if (khotsrolt.isNotEmpty) {
      delgerengui.add(_delgerenguiMur(c, Icons.schedule_rounded, irtsTuluvuud['khotsorson']!.ungu, 'Хоцролт', khotsrolt));
    }
    for (final u in asArray(x?['chuluuniiTurul'])) {
      final ekh = ognooUnshikh(u['ekhlekhOgnoo']);
      final tug = ognooUnshikh(u['duusakhOgnoo']);
      final garsan = identical(u, chuluundGarsan)
          ? ognooUnshikh(x?['yawsanTsag'])
          : chuluuniiGarsanTsag(u, x, odoo);
      final orson = ognooUnshikh(u['orsonTsag']);
      final khuvaar = ekh != null && tug != null ? '${_hm(ekh)}–${_hm(tug)}' : '';
      final bodit = garsan != null || orson != null ? ' · гарсан ${_hm(garsan)} · орсон ${_hm(orson)}' : '';
      delgerengui.add(_delgerenguiMur(c, Icons.event_available_rounded, const Color(0xFF0EA5E9), 'Чөлөө', '$khuvaar$bodit'));
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      decoration: BoxDecoration(
        color: unuudur ? _brand.withValues(alpha: 0.05) : null,
        border: Border(top: BorderSide(color: c.border)),
      ),
      child: Column(children: [
       _DolooMur(
        udur: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(_md(d), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: c.primary, fontFeatures: _tabular)),
          Text(_garag[d.weekday - 1], style: TextStyle(fontSize: 12, color: c.mutedForeground)),
        ]),
        irsen: Text(_hm(ognooUnshikh(x?['irsenTsag'])), style: _gUtga(c)),
        yawsan: Text(_hm(yawsan), style: _gUtga(c)),
        aj: Text(aj > 0 ? tsagMinutTekst(aj) : '--', style: _gUtga(c)),
        tuluv: Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          decoration: BoxDecoration(color: tuluvUngu.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(8)),
          child: Text(tuluvNer,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: tuluvUngu)),
        ),
       ),
       if (delgerengui.isNotEmpty) ...[
         const SizedBox(height: 6),
         ...delgerengui,
       ],
      ]),
    );
  }

  /// Өдрийн доорх нэмэлт мөр: цай / чөлөөний гарсан-орсон цаг
  Widget _delgerenguiMur(AppColorScheme c, IconData icon, Color ungu, String ner, String utga) {
    return Padding(
      padding: const EdgeInsets.only(top: 3),
      child: Row(children: [
        Icon(icon, size: 13, color: ungu),
        const SizedBox(width: 5),
        Text(ner, style: TextStyle(fontSize: 12, color: ungu)),
        const SizedBox(width: 6),
        Expanded(
          child: Text(utga,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: c.mutedForeground, fontFeatures: _tabular)),
        ),
      ]),
    );
  }

  /// Ирцийн бичлэггүй өдрийг хамарсан батлагдсан хүсэлт → (нэр, өнгө)
  (String, Color)? _batlagdsanKhuselt(DateTime d) {
    final udur = DateTime(d.year, d.month, d.day);
    bool khamarsan(DateTime? a, DateTime? b) {
      if (a == null) return false;
      final ekh = DateTime(a.year, a.month, a.day);
      final tug = b == null ? ekh : DateTime(b.year, b.month, b.day);
      return !udur.isBefore(ekh) && !udur.isAfter(tug);
    }

    for (final h in khuseltuud) {
      if (h['tuluv'] != 'zuvshurulusen') continue;
      final turul = h['turulKhuselt'];
      if (turul == 'iluuTsag') continue;
      if (turul == 'chuluu') {
        if (khamarsan(ognooUnshikh(h['ognoo']), ognooUnshikh(h['duusakhOgnoo']))) {
          return (irtsTuluvuud['chuluu']!.ner, irtsTuluvuud['chuluu']!.ungu);
        }
      } else if (khamarsan(ognooUnshikh(h['ekhlekhOgnoo']), ognooUnshikh(h['duusakhOgnoo']))) {
        return (h['turul'] == 'uvchiin' ? 'Өвчтэй' : 'Амралт', irtsTuluvuud['amralt']!.ungu);
      }
    }
    return null;
  }

}

TextStyle _gTolgoi(AppColorScheme c) => TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: c.primary);
TextStyle _gUtga(AppColorScheme c) => TextStyle(fontSize: 14, color: c.primary, fontFeatures: _tabular);

class _DolooMur extends StatelessWidget {
  const _DolooMur({required this.udur, required this.irsen, required this.yawsan, required this.aj, required this.tuluv});
  final Widget udur, irsen, yawsan, aj, tuluv;
  @override
  Widget build(BuildContext context) {
    Widget fit(Widget w) => FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: w);
    return Row(children: [
      Expanded(flex: 5, child: udur),
      Expanded(flex: 4, child: fit(irsen)),
      Expanded(flex: 4, child: fit(yawsan)),
      Expanded(flex: 4, child: fit(aj)),
      Expanded(flex: 6, child: tuluv),
    ]);
  }
}

class _UtgaMur extends StatelessWidget {
  const _UtgaMur({required this.ner, required this.utga, this.ungu});
  final String ner, utga;
  final Color? ungu;
  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(children: [
        Expanded(child: Text(ner, style: TextStyle(fontSize: 16, color: c.mutedForeground))),
        Text(utga, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500, color: ungu ?? c.primary, fontFeatures: _tabular)),
      ]),
    );
  }
}
