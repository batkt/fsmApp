import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// AI-ийн хөвөгч товч — бүх хуудсанд ижил харагдана (градиент + ✨ дүрс).
/// Чирж байрлуулахын тулд хуудасны body-г [AiTovchBairluulagch]-аар ороож,
/// энэ товчийг `tovch`-оор дамжуулна (Scaffold.floatingActionButton БИШ).
class AiTovch extends StatelessWidget {
  const AiTovch({super.key, required this.onTap, this.tooltip = 'AI туслах'});
  final VoidCallback onTap;
  final String tooltip;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: '$tooltip · чирж байрлуулна',
      child: Material(
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        elevation: 6,
        shadowColor: const Color(0xFFF18F02).withValues(alpha: 0.5),
        child: Ink(
          width: _khemjee,
          height: _khemjee,
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFFF6B003), Color(0xFFF18F02), Color(0xFF6D5DFC)],
            ),
          ),
          child: InkWell(
            onTap: onTap,
            child: const Icon(
              Icons.auto_awesome_rounded,
              color: Colors.white,
              size: 26,
            ),
          ),
        ),
      ),
    );
  }
}

const _khemjee = 56.0;
const _zai = 8.0;
const _anhdagch = Offset(16, 16); // (баруун, доод) захаас
const _tulkhuurR = 'aiTovchRight';
const _tulkhuurB = 'aiTovchBottom';

/// Товчны байрлал (dx = баруун захаас, dy = доод захаас). Бүх хуудас хуваалцана.
final ValueNotifier<Offset> _bairlal = ValueNotifier(_anhdagch);
bool _achaalsan = false;

Future<void> _achaalakh() async {
  if (_achaalsan) return;
  _achaalsan = true;
  final p = await SharedPreferences.getInstance();
  final r = p.getDouble(_tulkhuurR), b = p.getDouble(_tulkhuurB);
  if (r != null && b != null) _bairlal.value = Offset(r, b);
}

Future<void> _khadgalakh(Offset o) async {
  final p = await SharedPreferences.getInstance();
  await p.setDouble(_tulkhuurR, o.dx);
  await p.setDouble(_tulkhuurB, o.dy);
}

/// [child] (хуудасны body) дээр [tovch]-ийг чирэгдэх байдлаар байрлуулна.
/// Stack + Positioned ашигладаг тул товчны дарах хэсэг нь харагдаж буй
/// байрлалтайгаа хамт шилжинэ (Transform ашиглавал анхны буланд үлддэг).
class AiTovchBairluulagch extends StatefulWidget {
  const AiTovchBairluulagch({super.key, required this.child, this.tovch});
  final Widget child;
  final Widget? tovch;

  @override
  State<AiTovchBairluulagch> createState() => _AiTovchBairluulagchState();
}

class _AiTovchBairluulagchState extends State<AiTovchBairluulagch> {
  @override
  void initState() {
    super.initState();
    _achaalakh();
  }

  @override
  Widget build(BuildContext context) {
    final tovch = widget.tovch;
    if (tovch == null) return widget.child;
    return LayoutBuilder(
      builder: (context, c) {
        final dood = MediaQuery.paddingOf(context).bottom;
        // Дэлгэц (body) дотроос гарахгүй
        Offset khyazgaarlakh(Offset o) => Offset(
          o.dx
              .clamp(
                _zai,
                (c.maxWidth - _khemjee - _zai).clamp(_zai, double.infinity),
              )
              .toDouble(),
          o.dy
              .clamp(
                _zai,
                (c.maxHeight - _khemjee - _zai - dood).clamp(
                  _zai,
                  double.infinity,
                ),
              )
              .toDouble(),
        );
        return Stack(
          children: [
            Positioned.fill(child: widget.child),
            ValueListenableBuilder<Offset>(
              valueListenable: _bairlal,
              builder: (context, b, child) {
                final o = khyazgaarlakh(b);
                return Positioned(
                  right: o.dx,
                  bottom: o.dy + dood,
                  child: GestureDetector(
                    onPanUpdate: (d) {
                      // Нэг фрэймд хэд хэдэн шинэчлэл ирж болох тул одоогийн утгаас бодно
                      final v = khyazgaarlakh(_bairlal.value);
                      _bairlal.value = khyazgaarlakh(
                        Offset(v.dx - d.delta.dx, v.dy - d.delta.dy),
                      );
                    },
                    onPanEnd: (_) => _khadgalakh(_bairlal.value),
                    child: child,
                  ),
                );
              },
              child: tovch,
            ),
          ],
        );
      },
    );
  }
}
