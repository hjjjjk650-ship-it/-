```dart
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart' show PdfPageFormat;
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() => runApp(const WalletApp());

const defOut = {'طعام': '🍽️', 'مواصلات': '🚗', 'فواتير': '💡', 'تسوق': '🛍️', 'صحة': '💊', 'ترفيه': '🎬', 'أخرى': '📦'};
const defIn = {'راتب': '💼', 'عمل حر': '💻', 'هدية': '🎁', 'أخرى': '💰'};
var outCats = Map<String, String>.of(defOut);
var inCats = Map<String, String>.of(defIn);
const palette = [Color(0xFFE58A3C), Color(0xFF3B82C4), Color(0xFFE2B93B), Color(0xFFB65FCF), Color(0xFF2BA59A), Color(0xFFD0405A), Color(0xFF7F8C8D)];
const brand = Color(0xFF0E5A63);
const mn = ['يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو', 'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر'];

class Tx {
  final int id;
  final bool income;
  final String cat, note, cur, payee;
  final double amt;
  final DateTime date;
  Tx(this.id, this.income, this.cat, this.amt, this.note, this.date, this.cur, [this.payee = '']);
  Map<String, dynamic> toJson() => {'id': id, 'in': income, 'cat': cat, 'amt': amt, 'note': note, 'date': date.toIso8601String(), 'cur': cur, 'payee': payee};
  factory Tx.fromJson(Map<String, dynamic> j) =>
      Tx(j['id'], j['in'], j['cat'], (j['amt'] as num).toDouble(), j['note'], DateTime.parse(j['date']), j['cur'], j['payee'] ?? '');
}

class WalletApp extends StatelessWidget {
  const WalletApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'تطبيق خميس للإدارة المالية',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(colorScheme: ColorScheme.fromSeed(seedColor: brand), useMaterial3: true),
        darkTheme: ThemeData(colorScheme: ColorScheme.fromSeed(seedColor: brand, brightness: Brightness.dark), useMaterial3: true),
        builder: (c, child) => Directionality(textDirection: TextDirection.rtl, child: child!),
        home: const Gate(),
      );
}

class Gate extends StatefulWidget {
  const Gate({super.key});
  @override
  State<Gate> createState() => _GateState();
}

class _GateState extends State<Gate> {
  String? user;
  bool ready = false;

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) => setState(() {
          user = p.getString('me');
          ready = true;
        }));
  }

  @override
  Widget build(BuildContext context) {
    if (!ready) return const Scaffold();
    if (user == null) return Login(onOk: (n) => setState(() => user = n));
    return Home(
        key: ValueKey(user),
        user: user!,
        onLogout: () async {
          final p = await SharedPreferences.getInstance();
          await p.remove('me');
          setState(() => user = null);
        });
  }
}

class Login extends StatefulWidget {
  final void Function(String) onOk;
  const Login({super.key, required this.onOk});
  @override
  State<Login> createState() => _LoginState();
}

class _LoginState extends State<Login> {
  bool signup = false;
  final n = TextEditingController(), p = TextEditingController();
  String? err;

  Future<void> _go() async {
    final name = n.text.trim().toLowerCase(), pw = p.text;
    if (name.isEmpty) {
      setState(() => err = 'اكتب الاسم.');
      return;
    }
    final sp = await SharedPreferences.getInstance();
    final users = Map<String, dynamic>.from(jsonDecode(sp.getString('users') ?? '{}'));
    String hp(String salt) => sha256.convert(utf8.encode('$salt:$pw')).toString();
    if (signup) {
      if (pw.length < 6) {
        setState(() => err = 'كلمة المرور لا تقل عن 6 أحرف.');
        return;
      }
      if (users.containsKey(name)) {
        setState(() => err = 'هذا الاسم مستخدم. اختر اسماً آخر أو سجّل الدخول.');
        return;
      }
      final salt = Random.secure().nextInt(1 << 30).toString();
      users[name] = {'s': salt, 'h': hp(salt)};
      await sp.setString('users', jsonEncode(users));
    } else {
      final u = users[name];
      if (u == null || u['h'] != hp(u['s'])) {
        setState(() => err = 'الاسم أو كلمة المرور غير صحيحة.');
        return;
      }
    }
    await sp.setString('me', name);
    widget.onOk(name);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
            child: Center(
                child: SingleChildScrollView(
                    padding: const EdgeInsets.all(24),
                    child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 380),
                        child: Column(children: [
                          const Text('💰', style: TextStyle(fontSize: 48)),
                          const Text('تطبيق خميس', style: TextStyle(fontSize: 30, fontWeight: FontWeight.w800)),
                          const Text('للإدارة المالية', style: TextStyle(fontSize: 16)),
                          const SizedBox(height: 20),
                          SegmentedButton<bool>(
                              segments: const [ButtonSegment(value: false, label: Text('تسجيل الدخول')), ButtonSegment(value: true, label: Text('حساب جديد'))],
                              selected: {signup},
                              onSelectionChanged: (s) => setState(() {
                                    signup = s.first;
                                    err = null;
                                  })),
                          const SizedBox(height: 12),
                          TextField(controller: n, decoration: const InputDecoration(labelText: 'الاسم', border: OutlineInputBorder())),
                          const SizedBox(height: 10),
                          TextField(controller: p, obscureText: true, decoration: const InputDecoration(labelText: 'كلمة المرور', border: OutlineInputBorder())),
                          if (err != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(err!, style: const TextStyle(color: Colors.red))),
                          const SizedBox(height: 14),
                          SizedBox(width: double.infinity, child: FilledButton(onPressed: _go, child: Text(signup ? 'إنشاء الحساب' : 'دخول'))),
                        ]))))),
      );
}

class Home extends StatefulWidget {
  final String user;
  final VoidCallback onLogout;
  const Home({super.key, required this.user, required this.onLogout});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  List<Tx> all = [];
  String cur = '₪';
  DateTime month = DateTime(DateTime.now().year, DateTime.now().month);
  int tab = 0;
  String q = '';
  String? fCat;
  int fType = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final p = await SharedPreferences.getInstance();
    final u = widget.user;
    var s = p.getString('tx:$u');
    if (s == null && p.containsKey('tx')) {
      s = p.getString('tx');
      if (s != null) await p.setString('tx:$u', s);
      await p.remove('tx');
    }
    final raw = s;
    final c = p.getString('cats:$u');
    outCats = Map.of(defOut);
    inCats = Map.of(defIn);
    if (c != null) {
      final m = jsonDecode(c);
      outCats = Map<String, String>.from(m['out']);
      inCats = Map<String, String>.from(m['in']);
    }
    setState(() {
      if (raw != null) all = (jsonDecode(raw) as List).map((e) => Tx.fromJson(e)).toList();
      cur = p.getString('cur:$u') ?? '₪';
    });
  }

  Future<void> _save() async {
    final p = await SharedPreferences.getInstance();
    await p.setString('tx:${widget.user}', jsonEncode(all.map((e) => e.toJson()).toList()));
    await p.setString('cur:${widget.user}', cur);
  }

  Future<void> _saveCats() async {
    final p = await SharedPreferences.getInstance();
    await p.setString('cats:${widget.user}', jsonEncode({'out': outCats, 'in': inCats}));
  }

  void _export(bool csv, List<Tx> l) {
    final i = sum(l, true), o = sum(l, false);
    final b = StringBuffer();
    if (csv) {
      b.writeln('التاريخ,النوع,التصنيف,جهة الصرف,المبلغ,العملة,ملاحظات');
      for (final t in l.reversed) {
        b.writeln([t.date.toIso8601String().substring(0, 10), t.income ? 'وارد' : 'صادر', t.cat, t.payee, t.amt, t.cur, t.note]
            .map((e) => '"${e.toString().replaceAll('"', '""')}"')
            .join(','));
      }
    } else {
      b.writeln('تقرير ${mn[month.month - 1]} ${month.year}');
      b.writeln('الوارد: ${fm(i)}');
      b.writeln('الصادر: ${fm(o)}');
      b.writeln('الصافي: ${fm(i - o)}');
      final by = <String, double>{};
      for (final t in l.where((t) => !t.income)) {
        by[t.cat] = (by[t.cat] ?? 0) + t.amt;
      }
      if (by.isNotEmpty) b.writeln('\nالمصروفات حسب التصنيف:');
      by.forEach((k, v) => b.writeln('- $k: ${fm(v)}'));
    }
    Clipboard.setData(ClipboardData(text: b.toString()));
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم نسخ التقرير. الصقه في واتساب أو الملاحظات أو Excel.')));
  }

  List<Tx> get cm => all.where((t) => t.cur == cur && t.date.year == month.year && t.date.month == month.month).toList()
    ..sort((a, b) => b.date.compareTo(a.date));
  List<Tx> get shown => cm
      .where((t) =>
          (fType == 0 || (fType == 1) == t.income) &&
          (fCat == null || t.cat == fCat) &&
          (q.isEmpty || '${t.cat} ${t.payee} ${t.note}'.toLowerCase().contains(q.toLowerCase())))
      .toList();
  double sum(List<Tx> l, bool inc) => l.where((t) => t.income == inc).fold(0.0, (s, t) => s + t.amt);
  String fm(double v) => '${v.round().toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (m) => ',')} $cur';

  void _shift(int d) => setState(() => month = DateTime(month.year, month.month + d));

  Future<void> _add() async {
    final r = await showModalBottomSheet<Tx>(
        context: context, isScrollControlled: true, builder: (_) => AddSheet(cur: cur, id: DateTime.now().millisecondsSinceEpoch, onCats: _saveCats));
    if (r != null) {
      setState(() {
        all.add(r);
        month = DateTime(r.date.year, r.date.month);
      });
      _save();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = cm;
    final i = sum(l, true), o = sum(l, false);
    return Scaffold(
      appBar: AppBar(
        title: Text('خميس · ${widget.user}', style: const TextStyle(fontWeight: FontWeight.w800)),
        actions: [
          SegmentedButton<String>(
              segments: const [ButtonSegment(value: '₪', label: Text('₪')), ButtonSegment(value: '\$', label: Text('\$'))],
              selected: {cur},
              showSelectedIcon: false,
              onSelectionChanged: (s) {
                setState(() => cur = s.first);
                _save();
              }),
          IconButton(tooltip: 'خروج', onPressed: widget.onLogout, icon: const Icon(Icons.logout)),
        ],
      ),
      body: Column(children: [
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          IconButton(onPressed: () => _shift(-1), icon: const Icon(Icons.chevron_right)),
          Text('${mn[month.month - 1]} ${month.year}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
          IconButton(onPressed: () => _shift(1), icon: const Icon(Icons.chevron_left)),
        ]),
        Expanded(child: tab == 0 ? _list(l, i, o) : _report(l, o)),
      ]),
      floatingActionButton: tab == 0 ? FloatingActionButton(onPressed: _add, child: const Icon(Icons.add)) : null,
      bottomNavigationBar: NavigationBar(
          selectedIndex: tab,
          onDestinationSelected: (v) => setState(() => tab = v),
          destinations: const [
            NavigationDestination(icon: Icon(Icons.home_outlined), label: 'الرئيسية'),
            NavigationDestination(icon: Icon(Icons.pie_chart_outline), label: 'التقرير'),
          ]),
    );
  }

  Future<void> _run(Future<void> Function() job) async {
    try {
      await job();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تعذر إنشاء الملف: $e')));
    }
  }

  Future<void> _shareFile(String name, List<int> bytes, String mime) async {
    final dir = await getTemporaryDirectory();
    final f = File('${dir.path}/$name');
    await f.writeAsBytes(bytes);
    await Share.shareXFiles([XFile(f.path, mimeType: mime)], subject: name);
  }

  String _csvText(List<Tx> l) {
    final b = StringBuffer('\uFEFF');
    b.writeln('التاريخ,النوع,التصنيف,جهة الصرف,المبلغ,العملة,ملاحظات');
    for (final t in l.reversed) {
      b.writeln([t.date.toIso8601String().substring(0, 10), t.income ? 'وارد' : 'صادر', t.cat, t.payee, t.amt, t.cur, t.note]
          .map((e) => '"${e.toString().replaceAll('"', '""')}"')
          .join(','));
    }
    return b.toString();
  }

  Future<void> _exportCsvFile(List<Tx> l) =>
      _shareFile('report-${month.year}-${month.month}-${cur == '₪' ? 'ILS' : 'USD'}.csv', utf8.encode(_csvText(l)), 'text/csv');

  String _pm(double v) => fm(v).replaceAll('₪', 'شيكل').replaceAll('\$', 'دولار');

  Future<void> _exportPdf(List<Tx> l) async {
    final font = pw.Font.ttf(await rootBundle.load('assets/fonts/Amiri-Regular.ttf'));
    final doc = pw.Document(theme: pw.ThemeData.withFont(base: font, bold: font));
    final i = sum(l, true), o = sum(l, false);
    final by = <String, double>{};
    for (final t in l.where((t) => !t.income)) {
      by[t.cat] = (by[t.cat] ?? 0) + t.amt;
    }
    final ks = by.keys.toList()..sort((a, b) => by[b]!.compareTo(by[a]!));
    doc.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      textDirection: pw.TextDirection.rtl,
      build: (c) => [
        pw.Text('تطبيق خميس للإدارة المالية', style: const pw.TextStyle(fontSize: 20)),
        pw.Text('تقرير ${mn[month.month - 1]} ${month.year}', style: const pw.TextStyle(fontSize: 14)),
        pw.SizedBox(height: 12),
        pw.Text('الوارد: ${_pm(i)}'),
        pw.Text('الصادر: ${_pm(o)}'),
        pw.Text('الصافي: ${_pm(i - o)}'),
        if (ks.isNotEmpty) ...[
          pw.SizedBox(height: 14),
          pw.Text('المصروفات حسب التصنيف', style: const pw.TextStyle(fontSize: 14)),
          pw.TableHelper.fromTextArray(
              headers: ['التصنيف', 'المبلغ', 'النسبة'],
              data: [for (final k in ks) [k, _pm(by[k]!), '${(by[k]! / o * 100).round()}%']]),
        ],
        pw.SizedBox(height: 14),
        pw.Text('العمليات', style: const pw.TextStyle(fontSize: 14)),
        pw.TableHelper.fromTextArray(
            headers: ['التاريخ', 'النوع', 'التصنيف', 'جهة الصرف', 'المبلغ', 'ملاحظات'],
            data: [
              for (final t in l.reversed)
                [t.date.toIso8601String().substring(0, 10), t.income ? 'وارد' : 'صادر', t.cat, t.payee, _pm(t.amt), t.note]
            ]),
      ],
    ));
    await _shareFile('report-${month.year}-${month.month}-${cur == '₪' ? 'ILS' : 'USD'}.pdf', await doc.save(), 'application/pdf');
  }

  Widget _kv(String k, String v) => Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: Colors.white12, borderRadius: BorderRadius.circular(12)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(k, style: const TextStyle(color: Colors.white70, fontSize: 12)),
        Text(v, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
      ]));

  Widget _list(List<Tx> l, double i, double o) => ListView(padding: const EdgeInsets.all(16), children: [
        Card(
            color: brand,
            child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('صافي الشهر', style: TextStyle(color: Colors.white70)),
                  Text(fm(i - o), style: const TextStyle(color: Colors.white, fontSize: 34, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 12),
                  Row(children: [Expanded(child: _kv('الوارد', fm(i))), const SizedBox(width: 10), Expanded(child: _kv('الصادر', fm(o)))]),
                ]))),
        const SizedBox(height: 10),
        TextField(
            onChanged: (v) => setState(() => q = v),
            decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search), hintText: 'بحث: جهة الصرف، ملاحظة، تصنيف', border: OutlineInputBorder(), isDense: true)),
        const SizedBox(height: 8),
        Wrap(spacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
          for (final e in const {0: 'الكل', 1: 'وارد', 2: 'صادر'}.entries)
            ChoiceChip(label: Text(e.value), selected: fType == e.key, onSelected: (_) => setState(() => fType = e.key)),
          DropdownButton<String?>(
              value: {...outCats.keys, ...inCats.keys}.contains(fCat) ? fCat : null,
              items: [
                const DropdownMenuItem<String?>(value: null, child: Text('كل التصنيفات')),
                for (final k in {...outCats.keys, ...inCats.keys}) DropdownMenuItem<String?>(value: k, child: Text(k)),
              ],
              onChanged: (v) => setState(() => fCat = v)),
        ]),
        if (shown.isEmpty)
          Padding(padding: const EdgeInsets.all(40), child: Center(child: Text(l.isEmpty ? 'لا توجد عمليات. اضغط + للإضافة.' : 'لا توجد نتائج مطابقة.'))),
        for (final t in shown)
          Dismissible(
              key: ValueKey(t.id),
              background: Container(color: Colors.red.shade300),
              onDismissed: (_) {
                setState(() => all.removeWhere((x) => x.id == t.id));
                _save();
              },
              child: ListTile(
                leading: CircleAvatar(child: Text((t.income ? inCats : outCats)[t.cat] ?? '🏷️')),
                title: Text(t.cat),
                subtitle: Text([if (t.payee.isNotEmpty) t.payee, if (t.note.isNotEmpty) t.note, '${t.date.day} ${mn[t.date.month - 1]}'].join(' · ')),
                trailing: Text('${t.income ? '+' : '−'}${fm(t.amt)}',
                    style: TextStyle(fontWeight: FontWeight.w800, color: t.income ? Colors.green : Colors.red)),
              )),
      ]);

  Widget _report(List<Tx> l, double o) {
    final by = <String, double>{};
    for (final t in l.where((t) => !t.income)) {
      by[t.cat] = (by[t.cat] ?? 0) + t.amt;
    }
    final ks = by.keys.toList()..sort((a, b) => by[b]!.compareTo(by[a]!));
    final pm = DateTime(month.year, month.month - 1);
    final po = sum(all.where((t) => t.cur == cur && t.date.year == pm.year && t.date.month == pm.month).toList(), false);
    return ListView(padding: const EdgeInsets.all(16), children: [
      if (o == 0)
        const Center(child: Padding(padding: EdgeInsets.all(40), child: Text('لا مصروفات لعرضها.')))
      else ...[
        SizedBox(
            height: 180,
            child: CustomPaint(
                painter: Donut([for (final k in ks) by[k]!]),
                child: Center(child: Text(fm(o), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18))))),
        const SizedBox(height: 12),
        for (var n = 0; n < ks.length; n++)
          ListTile(
              dense: true,
              leading: CircleAvatar(radius: 6, backgroundColor: palette[n % palette.length]),
              title: Text('${outCats[ks[n]] ?? '🏷️'} ${ks[n]}'),
              trailing: Text('${fm(by[ks[n]]!)}  ${(by[ks[n]]! / o * 100).round()}٪')),
      ],
      const Divider(),
      ListTile(title: const Text('مصروفات الشهر السابق'), trailing: Text(fm(po))),
      if (po > 0 && o > 0)
        ListTile(
            title: Text(o > po
                ? 'صرفت ${((o - po) / po * 100).round()}٪ أكثر من الشهر السابق'
                : 'صرفت ${((po - o) / po * 100).round()}٪ أقل من الشهر السابق')),
      const SizedBox(height: 12),
      Wrap(spacing: 8, runSpacing: 8, children: [
        OutlinedButton.icon(onPressed: () => _run(() => _exportPdf(l)), icon: const Icon(Icons.picture_as_pdf), label: const Text('تصدير PDF')),
        OutlinedButton.icon(onPressed: () => _run(() => _exportCsvFile(l)), icon: const Icon(Icons.table_chart), label: const Text('تصدير Excel')),
        OutlinedButton.icon(onPressed: () => _export(false, l), icon: const Icon(Icons.copy), label: const Text('نسخ التقرير')),
      ]),
    ]);
  }
}

class Donut extends CustomPainter {
  final List<double> v;
  Donut(this.v);
  @override
  void paint(Canvas c, Size s) {
    final total = v.fold(0.0, (a, b) => a + b);
    final r = min(s.width, s.height) / 2 - 14;
    final rect = Rect.fromCircle(center: s.center(Offset.zero), radius: r);
    var a = -pi / 2;
    for (var i = 0; i < v.length; i++) {
      final sw = v[i] / total * 2 * pi;
      c.drawArc(rect, a, sw, false, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 24
        ..color = palette[i % palette.length]);
      a += sw;
    }
  }

  @override
  bool shouldRepaint(Donut o) => true;
}

class AddSheet extends StatefulWidget {
  final String cur;
  final int id;
  final VoidCallback onCats;
  const AddSheet({super.key, required this.cur, required this.id, required this.onCats});
  @override
  State<AddSheet> createState() => _AddState();
}

class _AddState extends State<AddSheet> {
  bool inc = false;
  String? cat;
  final amt = TextEditingController(), note = TextEditingController(), payee = TextEditingController();
  bool edit = false;
  DateTime date = DateTime.now();
  String? err;

  Future<void> _newCat(Map<String, String> cats) async {
    final n = TextEditingController(), e = TextEditingController();
    final ok = await showDialog<bool>(
        context: context,
        builder: (d) => AlertDialog(
              title: const Text('تصنيف جديد'),
              content: Column(mainAxisSize: MainAxisSize.min, children: [
                TextField(controller: n, autofocus: true, decoration: const InputDecoration(hintText: 'اسم التصنيف')),
                TextField(controller: e, decoration: const InputDecoration(hintText: 'رمز تعبيري (اختياري)')),
              ]),
              actions: [
                TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('إلغاء')),
                FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('إضافة')),
              ],
            ));
    final name = n.text.trim();
    if (ok == true && name.isNotEmpty && !cats.containsKey(name)) {
      setState(() {
        cats[name] = e.text.trim().isEmpty ? '🏷️' : e.text.trim();
        cat = name;
      });
      widget.onCats();
    }
  }

  @override
  Widget build(BuildContext context) {
    final cats = inc ? inCats : outCats;
    cat = cats.containsKey(cat) ? cat : cats.keys.first;
    return Padding(
        padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.of(context).viewInsets.bottom),
        child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
          SegmentedButton<bool>(
              segments: const [ButtonSegment(value: false, label: Text('صادر')), ButtonSegment(value: true, label: Text('وارد'))],
              selected: {inc},
              onSelectionChanged: (s) => setState(() => inc = s.first)),
          TextField(
              controller: amt,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w800),
              decoration: InputDecoration(hintText: '0', suffixText: widget.cur)),
          const SizedBox(height: 12),
          Wrap(spacing: 8, children: [
            for (final e in cats.entries.toList())
              edit
                  ? InputChip(
                      label: Text('${e.value} ${e.key}'),
                      onDeleted: cats.length > 1
                          ? () {
                              setState(() => cats.remove(e.key));
                              widget.onCats();
                            }
                          : null)
                  : ChoiceChip(label: Text('${e.value} ${e.key}'), selected: cat == e.key, onSelected: (_) => setState(() => cat = e.key)),
            ActionChip(label: const Text('＋ تصنيف'), onPressed: () => _newCat(cats)),
          ]),
          Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton(onPressed: () => setState(() => edit = !edit), child: Text(edit ? 'تم' : 'حذف تصنيفات'))),
          if (!inc) TextField(controller: payee, decoration: const InputDecoration(labelText: 'جهة الصرف', hintText: 'مثال: سوبرماركت، مطعم، صيدلية')),
          TextField(controller: note, maxLines: 2, decoration: const InputDecoration(labelText: 'ملاحظات', hintText: 'اختياري')),
          TextButton.icon(
              onPressed: () async {
                final d = await showDatePicker(context: context, initialDate: date, firstDate: DateTime(2020), lastDate: DateTime(2100));
                if (d != null) setState(() => date = d);
              },
              icon: const Icon(Icons.calendar_today),
              label: Text('${date.year}-${date.month}-${date.day}')),
          if (err != null) Text(err!, style: const TextStyle(color: Colors.red)),
          FilledButton(
              onPressed: () {
                final v = double.tryParse(amt.text.replaceAll(',', '.'));
                if (v == null || v <= 0) {
                  setState(() => err = 'أدخل مبلغاً أكبر من صفر.');
                  return;
                }
                Navigator.pop(context, Tx(widget.id, inc, cat!, v, note.text.trim(), date, widget.cur, inc ? '' : payee.text.trim()));
              },
              child: const Text('حفظ العملية')),
        ])));
  }
}

```