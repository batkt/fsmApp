/// CV-ийн хэсэг бүрийн жин — irtsBack controllers/miniiCv.js-ийн CV_JIN-тэй ижил (нийт 100).
class CvKheseg {
  const CvKheseg(this.key, this.ner, this.khuvi, {this.negjKhuvi, this.deed});
  final String key;
  final String ner;
  /// Бүтэн бөглөхөд нэмэгдэх хувь
  final int khuvi;
  /// Мөр бүрт нэмэгдэх хувь (ур чадвар, яаралтай холбоо)
  final int? negjKhuvi;
  final int? deed;
}

const cvKhesguud = <CvKheseg>[
  CvKheseg('zurag', 'Зураг', 10),
  CvKheseg('minyTukhai', 'Миний тухай', 3),
  CvKheseg('sonirkhojBuiAjil', 'Сонирхож буй ажлын байр', 5),
  CvKheseg('tsalingiinKhuleelt', 'Цалингийн хүлээлт', 3),
  CvKheseg('bolovsrol', 'Боловсрол', 15),
  CvKheseg('ajliinTurshlaga', 'Ажлын туршлага', 16),
  CvKheseg('gadaadKhel', 'Гадаад хэл', 6),
  CvKheseg('kompyuter', 'Компьютерийн мэдлэг', 10, negjKhuvi: 2, deed: 5),
  CvKheseg('khuviinUrChadvar', 'Хувийн ур чадвар', 10, negjKhuvi: 2, deed: 5),
  CvKheseg('mergejliinUrChadvar', 'Мэргэжлийн ур чадвар', 10, negjKhuvi: 2, deed: 5),
  CvKheseg('surgalt', 'Сургалт, сертификат', 5),
  CvKheseg('yaraltaiKholboo', 'Яаралтай үед холбоо барих', 4, negjKhuvi: 2, deed: 2),
  CvKheseg('khayag', 'Хаяг', 3),
];

/// Тухайн хэсгээс авсан хувь
int cvKhesgiinKhuvi(CvKheseg k, Map<String, dynamic> ajiltan) {
  final cv = (ajiltan['cv'] as Map?) ?? const {};
  bool khoosonBish(dynamic v) =>
      v != null && (v is! String || v.trim().isNotEmpty) && (v is! List || v.isNotEmpty) && (v is! num || v > 0);
  switch (k.key) {
    case 'zurag':
      return khoosonBish(ajiltan['zurgiinNer']) ? k.khuvi : 0;
    case 'khayag':
      return khoosonBish(ajiltan['khayag']) ? k.khuvi : 0;
  }
  final v = cv[k.key];
  if (k.negjKhuvi != null) {
    final too = v is List ? v.length : 0;
    return (too > k.deed! ? k.deed! : too) * k.negjKhuvi!;
  }
  return khoosonBish(v) ? k.khuvi : 0;
}

int cvNiitKhuvi(Map<String, dynamic> ajiltan) {
  var k = 0;
  for (final h in cvKhesguud) {
    k += cvKhesgiinKhuvi(h, ajiltan);
  }
  return k > 100 ? 100 : k;
}


/// Заавал бөглөх хэсгүүд (бусад нь сайн дурын, зөвхөн хувийг нэмэгдүүлнэ)
const cvZaavalTulkhuur = {'yaraltaiKholboo', 'khayag'};
/// Яаралтай үед холбоо барих — заавал 2 хүн
const cvYaraltaiKholbooToo = 2;

bool cvKhesegBugluguu(CvKheseg k, Map<String, dynamic> ajiltan) {
  if (k.key == 'yaraltaiKholboo') {
    final v = ((ajiltan['cv'] as Map?) ?? const {})['yaraltaiKholboo'];
    return v is List && v.length >= cvYaraltaiKholbooToo;
  }
  return cvKhesgiinKhuvi(k, ajiltan) > 0;
}

/// Бөглөөгүй заавал хэсгүүдийн нэр
List<String> cvZaavalDutuu(Map<String, dynamic> ajiltan) => [
      for (final k in cvKhesguud)
        if (cvZaavalTulkhuur.contains(k.key) && !cvKhesegBugluguu(k, ajiltan)) k.ner,
    ];
