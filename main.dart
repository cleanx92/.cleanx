// pubspec.yaml:  shared_preferences: ^2.2.0
//                flutter_localizations:
//                  sdk: flutter
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

const ink = Color(0xFF082F36), teal = Color(0xFF007C89), foam = Color(0xFFEFF7F6);
const lime = Color(0xFFC8F25C), red = Color(0xFFC2413B), green = Color(0xFF087F5B);

void main() => runApp(MaterialApp(
      title: 'مغسلة كلين إكس',
      debugShowCheckedModeBanner: false,
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: teal),
        scaffoldBackgroundColor: foam,
        inputDecorationTheme: const InputDecorationTheme(
            filled: true, fillColor: Colors.white, border: OutlineInputBorder()),
      ),
      home: const Home(),
    ));

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  Map<String, dynamic> data = {'cur': 'د.ل', 'services': [], 'recs': []};
  int tab = 0, period = 0;
  String pay = 'نقداً';
  bool ready = false;

  List get services => data['services'];
  List get recs => data['recs'];

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      final s = p.getString('cleanx');
      if (s != null) data = jsonDecode(s);
      setState(() => ready = true);
    });
  }

  Future<void> change(VoidCallback f) async {
    setState(f);
    final p = await SharedPreferences.getInstance();
    await p.setString('cleanx', jsonEncode(data));
  }

  void say(String m) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(m)));

  String two(int n) => n.toString().padLeft(2, '0');
  String get today {
    final n = DateTime.now();
    return '${n.year}-${two(n.month)}-${two(n.day)}';
  }

  String money(num n) => '${n.toStringAsFixed(n % 1 == 0 ? 0 : 2)} ${data['cur']}';

  List get shown => recs.where((r) {
        if (period == 0) return r['d'] == today;
        if (period == 1) return r['d'].startsWith(today.substring(0, 7));
        return true;
      }).toList();

  num total(String kind) =>
      shown.where((r) => r['k'] == kind).fold<num>(0, (a, r) => a + r['a']);

  void addRec(String kind, String title, num amount, String method) {
    final n = DateTime.now();
    change(() => recs.add({
          'id': n.millisecondsSinceEpoch, 'k': kind, 't': title, 'a': amount,
          'm': method, if (kind == 's') 'pay': method,
          'd': today, 'h': '${two(n.hour)}:${two(n.minute)}',
        }));
    say('تم الحفظ');
  }

  /// نافذة إدخال بحقلين
  Future<List<String>?> ask(String title, String a, String b,
      {String va = '', String vb = ''}) {
    final x = TextEditingController(text: va), y = TextEditingController(text: vb);
    return showDialog<List<String>>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(title),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: x, decoration: InputDecoration(labelText: a)),
          const SizedBox(height: 8),
          TextField(
              controller: y,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(labelText: b)),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('إلغاء')),
          FilledButton(
              onPressed: () => Navigator.pop(c, [x.text.trim(), y.text.trim()]),
              child: const Text('حفظ')),
        ],
      ),
    );
  }

  Future<void> editService([int? i]) async {
    final s = i == null ? null : services[i];
    final r = await ask(s == null ? 'خدمة جديدة' : 'تعديل الخدمة', 'الاسم', 'السعر',
        va: s?['n'] ?? '', vb: s?['p'].toString() ?? '');
    final p = num.tryParse(r?[1] ?? '');
    if (r == null) return;
    if (r[0].isEmpty || p == null || p < 0) return say('أدخل اسماً وسعراً صحيحاً');
    final v = {'n': r[0], 'p': p};
    change(() => i == null ? services.add(v) : services[i] = v);
  }

  Future<void> addExpense() async {
    final r = await ask('مصروف جديد', 'البيان', 'المبلغ');
    if (r == null) return;
    final a = num.tryParse(r[1]);
    if (r[0].isEmpty || a == null || a <= 0) return say('أدخل البيان والمبلغ');
    addRec('e', r[0], a, 'أخرى');
  }

  Future<void> restore() async {
    final r = await showDialog<String>(
        context: context,
        builder: (c) {
          final t = TextEditingController();
          return AlertDialog(
            title: const Text('الصق النسخة الاحتياطية'),
            content: TextField(controller: t, maxLines: 5),
            actions: [
              FilledButton(
                  onPressed: () => Navigator.pop(c, t.text),
                  child: const Text('استبدال بياناتي'))
            ],
          );
        });
    if (r == null) return;
    try {
      final j = jsonDecode(r);
      final d = Map<String, dynamic>.from(j['data']);
      if (j['app'] != 'cleanx' || d['recs'] is! List || d['services'] is! List) {
        throw const FormatException();
      }
      change(() => data = d);
      say('تم استرجاع البيانات');
    } catch (_) {
      say('النص ليس نسخة احتياطية صالحة');
    }
  }

  Widget header() => Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
            color: ink, borderRadius: BorderRadius.circular(28)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('صافي الربح', style: TextStyle(color: Colors.white70)),
          Text(money(total('s') - total('e')),
              style: const TextStyle(
                  color: lime, fontSize: 42, fontWeight: FontWeight.w900)),
          Text(
              'الإيرادات ${money(total('s'))}\nالمصروفات ${money(total('e'))}\n'
              'عدد السيارات ${shown.where((r) => r['k'] == 's').length}',
              style: const TextStyle(color: Colors.white, height: 1.8)),
          const SizedBox(height: 12),
          SegmentedButton<int>(
            style: SegmentedButton.styleFrom(
                backgroundColor: Colors.white, selectedBackgroundColor: lime),
            segments: const [
              ButtonSegment(value: 0, label: Text('اليوم')),
              ButtonSegment(value: 1, label: Text('الشهر')),
              ButtonSegment(value: 2, label: Text('الكل')),
            ],
            selected: {period},
            onSelectionChanged: (s) => setState(() => period = s.first),
          ),
        ]),
      );

  /// ضغطة واحدة على الخدمة تسجل الغسلة
  List<Widget> sales() => [
        header(),
        const SizedBox(height: 20),
        const Text('اضغط على الخدمة لتسجيلها',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        Wrap(spacing: 8, children: [
          for (final m in ['نقداً', 'بطاقة', 'تحويل'])
            ChoiceChip(
                label: Text(m),
                selected: pay == m,
                onSelected: (_) => setState(() => pay = m)),
        ]),
        const SizedBox(height: 8),
        if (services.isEmpty)
          FilledButton(
              onPressed: () => editService(), child: const Text('أضف أول خدمة')),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          childAspectRatio: 1.5,
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          children: [
            for (final s in services)
              FilledButton(
                style: FilledButton.styleFrom(
                    backgroundColor: teal,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20))),
                onPressed: () => addRec('s', s['n'], s['p'], pay),
                child: Text('${s['n']}\n${money(s['p'])}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 17)),
              ),
          ],
        ),
      ];

  List<Widget> log() => [
        header(),
        const SizedBox(height: 12),
        FilledButton.icon(
            onPressed: addExpense,
            icon: const Icon(Icons.add),
            label: const Text('إضافة مصروف')),
        if (shown.isEmpty)
          const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: Text('لا توجد عمليات في هذه الفترة'))),
        for (final r in shown.reversed)
          Card(
            color: Colors.white,
            child: ListTile(
              title: Text(r['t']),
              subtitle: Text('${r['d']}  ${r['h']}  ${r['m']}'),
              trailing: Text('${r['k'] == 's' ? '+' : '−'} ${money(r['a'])}',
                  style: TextStyle(
                      color: r['k'] == 's' ? green : red,
                      fontWeight: FontWeight.bold)),
              onLongPress: () {
                change(() => recs.remove(r));
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                    content: const Text('تم الحذف'),
                    action: SnackBarAction(
                        label: 'تراجع',
                        onPressed: () => change(() => recs.add(r)))));
              },
            ),
          ),
        if (shown.isNotEmpty) const Center(child: Text('اضغط مطولاً للحذف')),
      ];

  List<Widget> settings() => [
        const Text('قائمة الأسعار',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
        for (var i = 0; i < services.length; i++)
          ListTile(
            title: Text(services[i]['n']),
            subtitle: Text(money(services[i]['p'])),
            onTap: () => editService(i),
            trailing: IconButton(
                tooltip: 'حذف',
                icon: const Icon(Icons.delete_outline),
                onPressed: () => change(() => services.removeAt(i))),
          ),
        OutlinedButton(
            onPressed: () => editService(), child: const Text('إضافة خدمة')),
        const SizedBox(height: 24),
        OutlinedButton(
            onPressed: restore, child: const Text('استرجاع نسخة احتياطية')),
      ];

  @override
  Widget build(BuildContext context) {
    if (!ready) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [sales, log, settings][tab](),
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (i) => setState(() => tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.local_car_wash), label: 'غسلة'),
          NavigationDestination(icon: Icon(Icons.receipt_long), label: 'السجل'),
          NavigationDestination(icon: Icon(Icons.tune), label: 'الإعدادات'),
        ],
      ),
    );
  }
}
