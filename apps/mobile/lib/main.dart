import 'package:flutter/material.dart';

void main() {
  runApp(const TechnicianAiApp());
}

class TechnicianAiApp extends StatelessWidget {
  const TechnicianAiApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'TECHNICIAN AI',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF176B87),
          brightness: Brightness.light,
        ),
        useMaterial3: true,
      ),
      home: const Directionality(
        textDirection: TextDirection.rtl,
        child: TechnicianHomePage(),
      ),
    );
  }
}

class TechnicianHomePage extends StatelessWidget {
  const TechnicianHomePage({super.key});

  static const specialties = <String>[
    'صيانة الهواتف المحمولة',
    'صيانة الكمبيوتر واللابتوب',
    'الشاشات والتلفزيونات',
    'الأجهزة المنزلية',
    'السيارات',
    'الإلكترونيات العامة',
    'الشبكات والاتصالات',
    'الطابعات وأجهزة المكتب',
    'الكهرباء والطاقة',
    'الكاميرات وأنظمة المراقبة',
    'أجهزة الألعاب',
    'الأجهزة الطبية غير الحرجة',
    'المعدات الصناعية',
    'أجهزة الصوت والمسرح المنزلي',
    'الساعات الذكية والأجهزة القابلة للارتداء',
    'التكييف والتبريد',
    'ملحقات الكمبيوتر',
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('TECHNICIAN AI'),
        actions: [
          IconButton(
            tooltip: 'الإعدادات',
            onPressed: () {},
            icon: const Icon(Icons.settings_outlined),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'مساعدك الفني وإدارة ورشتك',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'منصة متعددة التخصصات لتنظيم أعمال الصيانة '
                    'والوصول إلى أدوات الفنيين.',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'التخصصات المتاحة',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          ...specialties.map(
            (specialty) => Card(
              child: ListTile(
                leading: const CircleAvatar(
                  child: Icon(Icons.build_outlined),
                ),
                title: Text(specialty),
                trailing: const Icon(Icons.chevron_left),
                onTap: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        'سيتم تفعيل وحدة $specialty ضمن مراحل التطوير.',
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'نسخة تأسيسية: وحدات الورشة وتسجيل الدخول والاشتراكات '
            'والاتصال بالخلفية قيد التنفيذ.',
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
