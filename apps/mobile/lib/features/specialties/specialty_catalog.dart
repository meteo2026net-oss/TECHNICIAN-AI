/// Canonical in-app catalog. Subscription entitlement is evaluated server-side;
/// this list is presentation metadata only and must never grant access by itself.
class Specialty {
  const Specialty({
    required this.id,
    required this.nameAr,
    required this.nameEn,
    required this.descriptionAr,
    this.restrictedScope,
  });

  final String id;
  final String nameAr;
  final String nameEn;
  final String descriptionAr;
  final String? restrictedScope;

  bool get hasRestrictedScope => restrictedScope != null;
}

abstract final class SpecialtyCatalog {
  static const List<Specialty> all = [
    Specialty(id: 'smartphones', nameAr: 'الهواتف المحمولة والأجهزة اللوحية', nameEn: 'Smartphones & tablets', descriptionAr: 'إدارة ملفات الأجهزة وطلبات الصيانة وقطع الغيار.'),
    Specialty(id: 'computers', nameAr: 'الكمبيوتر واللابتوب', nameEn: 'Computers & laptops', descriptionAr: 'إدارة أجهزة الكمبيوتر وطلبات الخدمة.'),
    Specialty(id: 'screens_tv', nameAr: 'الشاشات والتلفزيونات', nameEn: 'Screens & TVs', descriptionAr: 'إدارة الشاشات والتلفزيونات وملفات العملاء.'),
    Specialty(id: 'home_appliances', nameAr: 'الأجهزة المنزلية', nameEn: 'Home appliances', descriptionAr: 'إدارة طلبات صيانة الأجهزة المنزلية.'),
    Specialty(id: 'automotive', nameAr: 'السيارات', nameEn: 'Automotive', descriptionAr: 'إدارة ملفات المركبات وأوامر الخدمة.'),
    Specialty(id: 'electronics', nameAr: 'الإلكترونيات العامة', nameEn: 'General electronics', descriptionAr: 'إدارة الأجهزة والمنتجات الإلكترونية.'),
    Specialty(id: 'networking', nameAr: 'الشبكات والاتصالات', nameEn: 'Networking & telecom', descriptionAr: 'إدارة معدات الشبكات وطلبات الدعم.'),
    Specialty(id: 'printers', nameAr: 'الطابعات وأجهزة المكتب', nameEn: 'Printers & office equipment', descriptionAr: 'إدارة الطابعات وأجهزة المكتب.'),
    Specialty(id: 'electrical_energy', nameAr: 'الكهرباء والطاقة', nameEn: 'Electrical & energy', descriptionAr: 'إدارة سجلات الخدمة والمعدات ضمن إجراءات السلامة المعتمدة.'),
    Specialty(id: 'cctv', nameAr: 'الكاميرات وأنظمة المراقبة', nameEn: 'CCTV & surveillance', descriptionAr: 'إدارة مواقع الأنظمة والأجهزة وطلبات الخدمة.'),
    Specialty(id: 'gaming', nameAr: 'أجهزة الألعاب', nameEn: 'Gaming devices', descriptionAr: 'إدارة أجهزة الألعاب وملحقاتها.'),
    Specialty(id: 'medical_noncritical', nameAr: 'الأجهزة الطبية غير الحرجة', nameEn: 'Non-critical medical devices', descriptionAr: 'إدارة سجلات الأجهزة غير الحرجة فقط.', restrictedScope: 'غير مخصص للأجهزة الطبية الحرجة أو القرارات السريرية أو أعمال الصيانة التي تتطلب اعتماداً متخصصاً.'),
    Specialty(id: 'industrial', nameAr: 'المعدات الصناعية', nameEn: 'Industrial equipment', descriptionAr: 'إدارة أصول المعدات وطلبات الخدمة ضمن إجراءات المنشأة.'),
    Specialty(id: 'audio_theater', nameAr: 'أجهزة الصوت والمسرح المنزلي', nameEn: 'Audio & home theater', descriptionAr: 'إدارة أجهزة الصوت وملحقاتها.'),
    Specialty(id: 'wearables', nameAr: 'الساعات الذكية والأجهزة القابلة للارتداء', nameEn: 'Wearables', descriptionAr: 'إدارة الأجهزة القابلة للارتداء وطلبات الخدمة.'),
    Specialty(id: 'hvac', nameAr: 'التكييف والتبريد', nameEn: 'HVAC & refrigeration', descriptionAr: 'إدارة وحدات التكييف والتبريد وسجلات الخدمة.'),
    Specialty(id: 'computer_accessories', nameAr: 'ملحقات الكمبيوتر', nameEn: 'Computer accessories', descriptionAr: 'إدارة ملحقات الكمبيوتر والأجهزة الطرفية.'),
  ];

  static Specialty? byId(String id) {
    for (final specialty in all) {
      if (specialty.id == id) return specialty;
    }
    return null;
  }

  static List<Specialty> resolveSelection(Iterable<String> ids) {
    final requested = ids.toSet();
    final known = all.where((item) => requested.contains(item.id)).toList();
    if (known.length != requested.length) {
      final unknown = requested.difference(all.map((item) => item.id).toSet());
      throw ArgumentError('Unknown specialty IDs: ${unknown.join(', ')}');
    }
    return List.unmodifiable(known);
  }
}
