import 'package:flutter/material.dart';

import '../services/irts_service.dart';

/// Ажилтны профайлын зураг (апп-аас оруулсан) — irtsBack
/// /ajiltniiProfileZurag/:id. Зураггүй эсвэл ачаалагдаагүй бол доор нь
/// нэрийн эхний үсэг (эсвэл [child]) харагдана.
class AjiltanZurag extends StatelessWidget {
  const AjiltanZurag({
    super.key,
    required this.id,
    this.ner = '',
    this.radius = 20,
    this.backgroundColor,
    this.textColor,
    this.textStyle,
    this.child,
  });

  final String? id;
  final String ner;
  final double radius;
  final Color? backgroundColor;
  final Color? textColor;
  final TextStyle? textStyle;
  final Widget? child;

  static final _zuraggui = <String>{};

  static String? url(String? id) {
    if (id == null || !RegExp(r'^[a-fA-F0-9]{24}$').hasMatch(id)) return null;
    return '${IrtsService.baseUrl}/ajiltniiProfileZurag/$id';
  }

  /// Шинэ зураг оруулсны дараа хуучин cache-ийг цэвэрлэнэ
  static void shinechlekh(String? id) {
    final u = url(id);
    if (u == null) return;
    _zuraggui.remove(u);
    NetworkImage(u).evict();
  }

  static String useg(String ner) {
    final t = ner.trim().replaceFirst(RegExp(r'^.\.'), '');
    return t.isEmpty ? '?' : t[0].toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final u = url(id);
    final zuragtai = u != null && !_zuraggui.contains(u);
    return CircleAvatar(
      radius: radius,
      backgroundColor: backgroundColor,
      foregroundImage: zuragtai ? NetworkImage(u) : null,
      onForegroundImageError: zuragtai ? (_, __) => _zuraggui.add(u) : null,
      child: child ??
          Text(
            useg(ner),
            style: textStyle ??
                TextStyle(fontSize: radius * 0.8, fontWeight: FontWeight.w500, color: textColor),
          ),
    );
  }
}
