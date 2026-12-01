import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:socket_io_client/socket_io_client.dart' as IO;

import 'irts_service.dart';

/// irtsBack-ийн Socket.IO-д холбогдож байгууллагын `baiguullaga<id>` сувгийн
/// дохиог (ирц шинэчлэгдсэн, чөлөө/амралт/илүү цагийн хүсэлт, шийдвэр) сонсоно.
/// Дэлгэцүүд [stream]-д бүртгүүлж өөрсдийн өгөгдлийг дахин ачаална.
class IrtsSocket {
  static IO.Socket? _socket;
  static String? _suvag;
  static String? _url;
  static final _controller = StreamController<Map<String, dynamic>>.broadcast();

  /// Бүх дохио
  static Stream<Map<String, dynamic>> get stream {
    _kholbogdokh();
    return _controller.stream;
  }

  /// Зөвхөн тухайн ажилтанд хамаатай (эсвэл ажилтан заагаагүй) дохио
  static Stream<Map<String, dynamic>> get minii => stream.where(_miniiEsekh);

  static bool _miniiEsekh(Map<String, dynamic> d) {
    final minii = IrtsService.ajiltan?.id;
    if (minii == null) return true;
    final iduud = d['ajiltniiIduud'];
    if (iduud is List) return iduud.map((e) => e.toString()).contains(minii);
    final id = d['ajiltniiId'];
    return id == null || id.toString() == minii;
  }

  static void _kholbogdokh() {
    final baiguullagiinId = IrtsService.baiguullagiinId;
    if (baiguullagiinId == null) return;
    // irtsBack-ийн REST хаяг ".../api" бол socket нь үндсэн хаяг дээр
    final url = IrtsService.baseUrl.replaceFirst(RegExp(r'/api/?$'), '');
    final suvag = 'baiguullaga$baiguullagiinId';
    if (_socket != null && _url == url && _suvag == suvag) return;
    salgakh();
    _url = url;
    _suvag = suvag;
    _socket = IO.io(
      url,
      IO.OptionBuilder().setTransports(['websocket']).enableAutoConnect().enableReconnection().build(),
    );
    _socket!.on(suvag, (data) {
      if (data is Map) _controller.add(Map<String, dynamic>.from(data));
    });
    // Дахин холбогдоход тасарсан хугацааны өөрчлөлтийг алдахгүйн тулд дохио өгнө
    _socket!.onReconnect((_) => _controller.add(const {'turul': 'dakhinKholbogdson'}));
    _socket!.onConnectError((e) => debugPrint('[IrtsSocket] connect error: $e'));
  }

  /// Гарах үед дуудна
  static void salgakh() {
    _socket?.dispose();
    _socket = null;
    _suvag = null;
    _url = null;
  }
}
