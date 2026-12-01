import 'dart:async';

import 'package:flutter/material.dart';

import '../services/irts_service.dart';
import '../services/irts_socket.dart';
import '../theme/app_theme.dart';
import 'amraltiin_khuvaari_screen.dart';
import 'khuselt_ilgeekh_screen.dart';
import 'udirdlaga_screen.dart' show KhuseltKart, tatgalzakhShaltgaanAsuuya;

const _brand = Color(0xFFF18F02);

/// Хүсэлт: Нүүр хуудаснаас тусдаа хуудсаар нээгдэнэ.
/// - "Батлах": батлах эрхтэй (Admin эсвэл чөлөө / амралт / илүү цаг батлах
///   эрхтэй) хэрэглэгчид бусдын хүсэлтийг зөвшөөрөх / татгалзах.
/// - "Миний хүсэлт": өөрийн хүсэлтүүд + шинэ хүсэлт илгээх (Admin-д байхгүй —
///   Admin ирц бүртгэдэггүй).
class KhuseltScreen extends StatefulWidget {
  const KhuseltScreen({super.key});
  @override
  State<KhuseltScreen> createState() => _KhuseltScreenState();
}

class _KhuseltScreenState extends State<KhuseltScreen> {
  bool _achaallaj = true;
  String? _aldaa;
  Set<String> _erkhuud = {};
  List<Map<String, dynamic>> _bukh = [];
  List<Map<String, dynamic>> _minii = [];
  int _tab = 0; // 0 = эхний харагдах таб (_tabuud-ын индекс)
  StreamSubscription? _socketSub;
  Timer? _socketDebounce;

  bool get _admin => IrtsService.adminEsekh;
  bool get _batlakh => _erkhuud.isNotEmpty;
  bool get _miniiKhereg => !_admin;

  /// Харагдах табууд: ('batlakh' | 'minii')
  List<String> get _tabuud => [if (_batlakh) 'batlakh', if (_miniiKhereg) 'minii'];

  /// Батлах эрхтэй төрлийн, өөрийнхөөс бусад хүсэлтүүд
  List<Map<String, dynamic>> get _batlakhJagsaalt {
    final minii = IrtsService.ajiltan?.id;
    return _bukh
        .where((h) => _erkhuud.contains(h['turulKhuselt']) && h['ajiltniiId']?.toString() != minii)
        .toList();
  }

  int get _khuleegdejToo => _batlakhJagsaalt.where((h) => h['tuluv'] == 'huvlaj_baina').length;

  @override
  void initState() {
    super.initState();
    _achaallaya();
    // Шинэ хүсэлт ирэх, вебээс шийдвэрлэхэд шууд шинэчилнэ
    _socketSub = IrtsSocket.stream.listen((_) {
      _socketDebounce?.cancel();
      _socketDebounce = Timer(const Duration(milliseconds: 500), () {
        if (mounted) _achaallaya(chimeegui: true);
      });
    });
  }

  @override
  void dispose() {
    _socketSub?.cancel();
    _socketDebounce?.cancel();
    super.dispose();
  }

  Future<void> _achaallaya({bool chimeegui = false}) async {
    if (!chimeegui) setState(() => _achaallaj = true);
    try {
      await IrtsService.barilgaAvya();
      final erkhuud = await IrtsService.batlakhErkhuud();
      final res = await Future.wait([
        erkhuud.isNotEmpty ? IrtsService.bukhKhuseltuud() : Future.value(<Map<String, dynamic>>[]),
        _miniiKhereg ? IrtsService.miniiKhuseltuud() : Future.value(<Map<String, dynamic>>[]),
      ]);
      if (!mounted) return;
      setState(() {
        _erkhuud = erkhuud;
        _bukh = res[0];
        _minii = res[1];
        _aldaa = null;
        _achaallaj = false;
        if (_tab >= _tabuud.length) _tab = 0;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _aldaa = e is IrtsAldaa ? e.message : 'Ирцийн сервертэй холбогдож чадсангүй.';
        _achaallaj = false;
      });
    }
  }

  Future<void> _shiidvel(Map h, String tuluv) async {
    String? shaltgaan;
    if (tuluv == 'tatgalzsan') {
      shaltgaan = await tatgalzakhShaltgaanAsuuya(context);
      if (shaltgaan == null) return;
    }
    try {
      await IrtsService.khuseltShiidvel(h, tuluv, shaltgaan: shaltgaan);
      _medegdel(tuluv == 'zuvshurulusen' ? 'Зөвшөөрлөө' : 'Татгалзлаа');
      await _achaallaya(chimeegui: true);
    } catch (e) {
      _medegdel(e.toString(), aldaa: true);
    }
  }

  Future<void> _khuseltIlgeekh() async {
    final nukhunErkhtei = await IrtsService.nukhunChuluuErkhtei();
    if (!mounted) return;
    final turul = await khuseltTurulSongokh(context,
        eeljKhaalttai: eeljiinAmraltAvsan(_minii), nukhunErkhtei: nukhunErkhtei);
    if (turul == null || !mounted) return;
    final ilgeesen = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => KhuseltIlgeekhScreen(turul: turul)),
    );
    if (ilgeesen == true) {
      _medegdel('Хүсэлт илгээгдлээ');
      setState(() => _tab = _tabuud.indexOf('minii').clamp(0, 9));
      _achaallaya(chimeegui: true);
    }
  }

  void _medegdel(String text, {bool aldaa = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(text),
      behavior: SnackBarBehavior.floating,
      backgroundColor: aldaa ? context.colors.destructive : null,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tabuud = _tabuud;
    final odoogiin = tabuud.isEmpty ? null : tabuud[_tab.clamp(0, tabuud.length - 1)];
    return Scaffold(
      backgroundColor: c.loginBackground,
      appBar: AppBar(
        title: const Text('Хүсэлт', style: TextStyle(fontWeight: FontWeight.w500)),
        backgroundColor: c.loginBackground,
        surfaceTintColor: Colors.transparent,
        actions: [
          if (_erkhuud.contains('amralt'))
            IconButton(
              tooltip: 'Амралтын хуваарь',
              icon: const Icon(Icons.calendar_month_rounded),
              onPressed: () => Navigator.of(context)
                  .push(MaterialPageRoute(builder: (_) => const AmraltiinKhuvaariScreen())),
            ),
        ],
      ),
      body: _achaallaj
          ? const Center(child: CircularProgressIndicator(color: _brand))
          : _aldaa != null
              ? _Aldaa(text: _aldaa!, onDakhin: _achaallaya)
              : Column(children: [
                  if (tabuud.length > 1)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                      child: Container(
                        height: 44,
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(color: c.secondary, borderRadius: BorderRadius.circular(99)),
                        child: Row(children: [
                          for (var i = 0; i < tabuud.length; i++)
                            _Tab(
                              ner: tabuud[i] == 'batlakh' ? 'Батлах' : 'Миний хүсэлт',
                              too: tabuud[i] == 'batlakh' ? _khuleegdejToo : 0,
                              songogdson: tabuud[i] == odoogiin,
                              onTap: () => setState(() => _tab = i),
                            ),
                        ]),
                      ),
                    ),
                  Expanded(
                    child: RefreshIndicator(
                      color: _brand,
                      onRefresh: _achaallaya,
                      child: ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                        children: switch (odoogiin) {
                          'batlakh' => _batlakhKhesek(c),
                          'minii' => _miniiKhesek(c),
                          _ => [_Khooson(text: 'Танд харах хүсэлт алга.')],
                        },
                      ),
                    ),
                  ),
                  if (odoogiin == 'minii')
                    SafeArea(
                      top: false,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
                        child: SizedBox(
                          width: double.infinity,
                          height: 54,
                          child: FilledButton.icon(
                            onPressed: _khuseltIlgeekh,
                            style: FilledButton.styleFrom(backgroundColor: _brand, shape: const StadiumBorder()),
                            icon: const Icon(Icons.add_rounded),
                            label: const Text('Хүсэлт илгээх', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500)),
                          ),
                        ),
                      ),
                    ),
                ]),
    );
  }

  List<Widget> _batlakhKhesek(AppColorScheme c) {
    final jagsaalt = _batlakhJagsaalt;
    final khuleegdej = jagsaalt.where((h) => h['tuluv'] == 'huvlaj_baina').toList();
    final shiidsen = jagsaalt.where((h) => h['tuluv'] != 'huvlaj_baina').take(30).toList();
    return [
      if (khuleegdej.isEmpty)
        const _Khooson(text: 'Шийдвэрлэх хүсэлт алга.')
      else
        for (final h in khuleegdej)
          KhuseltKart(
            h: h,
            onZuvshuurukh: () => _shiidvel(h, 'zuvshurulusen'),
            onTatgalzakh: () => _shiidvel(h, 'tatgalzsan'),
          ),
      if (shiidsen.isNotEmpty) ...[
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
          child: Text('Шийдвэрлэсэн', style: TextStyle(fontSize: 14, color: c.mutedForeground)),
        ),
        for (final h in shiidsen) KhuseltKart(h: h),
      ],
    ];
  }

  List<Widget> _miniiKhesek(AppColorScheme c) {
    if (_minii.isEmpty) {
      return const [_Khooson(text: 'Хүсэлт алга.\nЧөлөө, амралт, илүү цаг авах бол доорх товчоор хүсэлт илгээнэ үү.')];
    }
    return [for (final h in _minii) KhuseltKart(h: h)];
  }
}

class _Tab extends StatelessWidget {
  const _Tab({required this.ner, required this.songogdson, required this.onTap, this.too = 0});
  final String ner;
  final bool songogdson;
  final VoidCallback onTap;
  final int too;
  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: songogdson ? c.cardBackground : Colors.transparent,
            borderRadius: BorderRadius.circular(99),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Text(ner,
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: songogdson ? _brand : c.mutedForeground)),
            if (too > 0) ...[
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(color: const Color(0xFFE11D48), borderRadius: BorderRadius.circular(99)),
                child: Text('$too', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: Colors.white)),
              ),
            ],
          ]),
        ),
      ),
    );
  }
}

class _Khooson extends StatelessWidget {
  const _Khooson({required this.text});
  final String text;
  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40),
      child: Column(children: [
        Icon(Icons.inbox_outlined, size: 56, color: c.mutedForeground.withValues(alpha: 0.4)),
        const SizedBox(height: 10),
        Text(text, textAlign: TextAlign.center, style: TextStyle(fontSize: 14, color: c.mutedForeground)),
      ]),
    );
  }
}

class _Aldaa extends StatelessWidget {
  const _Aldaa({required this.text, required this.onDakhin});
  final String text;
  final Future<void> Function() onDakhin;
  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(text, textAlign: TextAlign.center, style: TextStyle(color: c.mutedForeground)),
          const SizedBox(height: 12),
          OutlinedButton(onPressed: onDakhin, child: const Text('Дахин оролдох')),
        ]),
      ),
    );
  }
}
