// pubspec.yaml:  shared_preferences: ^2.2.0
//                flutter_localizations:
//                  sdk: flutter
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
        cardTheme: CardThemeData(
            color: Colors.white,
            elevation: 3,
            shadowColor: teal.withAlpha(60),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(22))),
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
  String pay = 'نقداً', query = '', cat = 'مواد تنظيف';
  String month = '', day = '';
  final plate = TextEditingController();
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
    addRec('e', r[0], a, cat);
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

  Widget stat(IconData icon, String label, String value) => Expanded(
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 4),
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
          decoration: BoxDecoration(
              color: Colors.white.withAlpha(30),
              borderRadius: BorderRadius.circular(18)),
          child: Column(children: [
            Icon(icon, color: lime),
            FittedBox(
                child: Text(value,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.bold))),
            Text(label,
                style: const TextStyle(color: Colors.white70, fontSize: 12)),
          ]),
        ),
      );

  Widget header() => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
              colors: [ink, teal]),
          borderRadius: BorderRadius.circular(30),
          boxShadow: [
            BoxShadow(
                color: teal.withAlpha(90),
                blurRadius: 18,
                offset: const Offset(0, 8))
          ],
        ),
        child: Column(children: [
          const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            CircleAvatar(
                radius: 26,
                backgroundImage: AssetImage('assets/logo.png')),
            SizedBox(width: 8),
            Text('مغسلة كلين إكس',
                style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold)),
          ]),
          const SizedBox(height: 10),
          const Text('صافي الربح', style: TextStyle(color: Colors.white70)),
          FittedBox(
              child: Text(money(total('s') - total('e')),
                  style: const TextStyle(
                      color: lime,
                      fontSize: 40,
                      fontWeight: FontWeight.w900))),
          Row(children: [
            stat(Icons.trending_up, 'الإيرادات', money(total('s'))),
            stat(Icons.trending_down, 'المصروفات', money(total('e'))),
            stat(Icons.directions_car, 'السيارات',
                '${shown.where((r) => r['k'] == 's').length}'),
          ]),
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

  IconData iconFor(String n) {
    if (n.contains('محرك')) return Icons.settings_suggest;
    if (n.contains('كراس')) return Icons.event_seat;
    if (n.contains('داخلي')) return Icons.cleaning_services;
    return Icons.local_car_wash;
  }

  Widget badge(IconData icon, Color color) => CircleAvatar(
      radius: 24,
      backgroundColor: color.withAlpha(30),
      child: Icon(icon, color: color, size: 28));

  Widget serviceCard(dynamic s) => Card(
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            final p = plate.text.trim();
            addRec('s', p.isEmpty ? s['n'] : '${s['n']} — $p', s['p'], pay);
            plate.clear();
          },
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  badge(iconFor(s['n']), teal),
                  Text(s['n'],
                      maxLines: 2,
                      textAlign: TextAlign.center,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                        color: lime, borderRadius: BorderRadius.circular(20)),
                    child: Text(money(s['p']),
                        style: const TextStyle(
                            color: ink, fontWeight: FontWeight.w900)),
                  ),
                ]),
          ),
        ),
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
        TextField(
            controller: plate,
            decoration: const InputDecoration(
                labelText: 'رقم اللوحة أو اسم العميل (اختياري)')),
        const SizedBox(height: 8),
        if (services.isEmpty)
          FilledButton(
              onPressed: () => editService(), child: const Text('أضف أول خدمة')),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          childAspectRatio: 0.95,
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          children: [for (final s in services) serviceCard(s)],
        ),
      ];

  List<Widget> log() => [
        header(),
        const SizedBox(height: 12),
        DropdownButton<String>(
            isExpanded: true,
            value: cat,
            items: [
              for (final c in ['مواد تنظيف', 'رواتب', 'كهرباء وماء', 'صيانة', 'إيجار', 'أخرى'])
                DropdownMenuItem(value: c, child: Text('نوع المصروف: $c'))
            ],
            onChanged: (v) => setState(() => cat = v!)),
        FilledButton.icon(
            onPressed: addExpense,
            icon: const Icon(Icons.add),
            label: const Text('إضافة مصروف')),
        const SizedBox(height: 8),
        TextFormField(
            initialValue: query,
            decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search), labelText: 'ابحث في السجل'),
            onChanged: (v) => setState(() => query = v.trim())),
        if (shown.isEmpty)
          const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: Text('لا توجد عمليات في هذه الفترة'))),
        for (final r in shown.reversed.where(
            (r) => '${r['t']} ${r['m']} ${r['a']} ${r['d']}'.contains(query)))
          Card(
            child: ListTile(
              leading: r['k'] == 's'
                  ? badge(iconFor(r['t']), green)
                  : badge(Icons.payments, red),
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

  num sum(Iterable l, String k) =>
      l.where((r) => r['k'] == k).fold<num>(0, (a, r) => a + r['a']);

  Widget line(String a, String b) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(children: [Expanded(child: Text(a)), Text(b)]));

  Widget box(String title, List<Widget> c) => Card(
      child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(title,
                    style: const TextStyle(
                        fontSize: 17, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                ...c
              ])));

  Widget chart(Map<String, Iterable> groups) {
    var top = 1.0;
    for (final g in groups.values) {
      for (final v in [sum(g, 's'), sum(g, 'e')]) {
        if (v > top) top = v.toDouble();
      }
    }
    Widget bar(num v, Color c) => Container(
        width: 11, height: 140 * (v > 0 ? v / top : 0), color: c);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        for (final g in groups.entries)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Column(children: [
              Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                bar(sum(g.value, 's'), teal),
                bar(sum(g.value, 'e'), red),
                bar(sum(g.value, 's') - sum(g.value, 'e'), green),
              ]),
              Text(g.key),
            ]),
          )
      ]),
    );
  }

  List<Widget> breakdown(Iterable l, String kind, String key) {
    final m = <String, num>{};
    for (final r in l.where((r) => r['k'] == kind)) {
      final k = '${r[key]}'.split(' — ').first;
      m[k] = (m[k] ?? 0) + r['a'];
    }
    return [for (final e in m.entries) line(e.key, money(e.value))];
  }

  Future<void> pickDate() async {
    final d = await showDatePicker(
        context: context,
        initialDate: DateTime.parse(day),
        firstDate: DateTime(2020),
        lastDate: DateTime.now());
    if (d == null) return;
    setState(() {
      day = '${d.year}-${two(d.month)}-${two(d.day)}';
      month = day.substring(0, 7);
    });
  }

  List<Widget> jard() {
    if (day.isEmpty) day = today;
    month = day.substring(0, 7);
    final year = day.substring(0, 4);
    final inMonth = recs.where((r) => r['d'].startsWith(month));
    final inDay = recs.where((r) => r['d'] == day);
    final Map c = (data['days'] ?? {})[day] ?? {};
    final num due = (c['open'] ?? 0) +
        sum(inDay.where((r) => r['pay'] == 'نقداً'), 's') -
        sum(inDay, 'e');
    final num? diff = c['count'] == null ? null : c['count'] - due;
    final result = diff == null
        ? 'لم يتم العد'
        : diff.abs() < .005
            ? 'الصندوق مطابق'
            : '${diff > 0 ? 'زيادة' : 'عجز'} ${money(diff.abs())}';
    void keep(String k, dynamic v) => change(() {
          data['days'] ??= {};
          data['days'][day] = {...c, k: v};
        });
    Widget field(String k, String label) => TextFormField(
        key: ValueKey('$day$k'),
        initialValue: '${c[k] ?? ''}',
        keyboardType: k == 'note'
            ? TextInputType.text
            : const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(labelText: label),
        onChanged: (v) => keep(k, k == 'note' ? v : num.tryParse(v)));
    List<Widget> totals(Iterable l) => [
          line('الإيرادات', money(sum(l, 's'))),
          line('المصروفات', money(sum(l, 'e'))),
          line('الصافي', money(sum(l, 's') - sum(l, 'e'))),
          line('عدد السيارات', '${l.where((r) => r['k'] == 's').length}'),
        ];
    return [
      OutlinedButton.icon(
          onPressed: pickDate,
          icon: const Icon(Icons.calendar_month),
          label: Text('التاريخ: $day')),
      box('المخطط الشهري $year', [
        chart({
          for (var m = 1; m <= 12; m++)
            '$m': recs.where((r) => r['d'].startsWith('$year-${two(m)}'))
        }),
        const Text('أزرق: الإيرادات • أحمر: المصروفات • أخضر: الصافي'),
      ]),
      box('المخطط اليومي $month', [
        chart({
          for (var d = 1; d <= 31; d++)
            '$d': recs.where((r) => r['d'] == '$month-${two(d)}')
        })
      ]),
      box('ملخص السنة $year',
          totals(recs.where((r) => r['d'].startsWith(year)))),
      box('ملخص الشهر $month', totals(inMonth)),
      box('جرد يوم $day', [
        ...totals(inDay),
        const Divider(),
        const Text('الدخل حسب طريقة الدفع'),
        ...breakdown(inDay, 's', 'pay'),
        const Divider(),
        const Text('الخدمات'),
        ...breakdown(inDay, 's', 't'),
        const Divider(),
        const Text('المصروفات'),
        ...breakdown(inDay, 'e', 'm'),
      ]),
      box('مطابقة الصندوق', [
        field('open', 'رصيد بداية اليوم'),
        const SizedBox(height: 8),
        field('count', 'النقد الفعلي'),
        const SizedBox(height: 8),
        field('note', 'ملاحظات'),
        line('النقد المتوقع', money(due)),
        line('النتيجة', result),
        FilledButton(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(
                  text: 'جرد $day\nالإيرادات: ${money(sum(inDay, 's'))}\n'
                      'المصروفات: ${money(sum(inDay, 'e'))}\n'
                      'النقد المتوقع: ${money(due)}\n$result\n${c['note'] ?? ''}'));
              say('تم نسخ التقرير');
            },
            child: const Text('نسخ تقرير اليوم')),
      ]),
    ];
  }

  List<Widget> settings() => [
        TextFormField(
            initialValue: data['cur'],
            decoration: const InputDecoration(labelText: 'العملة'),
            onChanged: (v) => change(() => data['cur'] = v)),
        const Text('قائمة الأسعار',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
        for (var i = 0; i < services.length; i++)
          Card(
              child: ListTile(
            leading: badge(iconFor(services[i]['n']), teal),
            title: Text(services[i]['n']),
            subtitle: Text(money(services[i]['p'])),
            onTap: () => editService(i),
            trailing: IconButton(
                tooltip: 'حذف',
                icon: const Icon(Icons.delete_outline),
                onPressed: () => change(() => services.removeAt(i))),
          )),
        OutlinedButton(
            onPressed: () => editService(), child: const Text('إضافة خدمة')),
        const SizedBox(height: 24),
        FilledButton.icon(
            icon: const Icon(Icons.copy),
            label: const Text('نسخ نسخة احتياطية'),
            onPressed: () async {
              await Clipboard.setData(ClipboardData(
                  text: jsonEncode({'app': 'cleanx', 'v': 1, 'data': data})));
              say('تم النسخ، الصقها في مكان آمن');
            }),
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
          children: [sales, log, jard, settings][tab](),
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (i) => setState(() => tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.local_car_wash), label: 'غسلة'),
          NavigationDestination(icon: Icon(Icons.receipt_long), label: 'السجل'),
          NavigationDestination(icon: Icon(Icons.bar_chart), label: 'الجرد'),
          NavigationDestination(icon: Icon(Icons.tune), label: 'الإعدادات'),
        ],
      ),
    );
  }
}
