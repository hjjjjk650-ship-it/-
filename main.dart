import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() => runApp(const WalletApp());

const outCats = {'طعام': '🍽️', 'مواصلات': '🚗', 'فواتير': '💡', 'تسوق': '🛍️', 'صحة': '💊', 'ترفيه': '🎬', 'أخرى': '📦'};
const inCats = {'راتب': '💼', 'عمل حر': '💻', 'هدية': '🎁', 'أخرى': '💰'};
const palette = [Color(0xFFE58A3C), Color(0xFF3B82C4), Color(0xFFE2B93B), Color(0xFFB65FCF), Color(0xFF2BA59A), Color(0xFFD0405A), Color(0xFF7F8C8D)];
const brand = Color(0xFF0E5A63);
const mn = ['يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو', 'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر'];

class Tx {
  final int id;
  final bool income;
  final String cat, note, cur;
  final double amt;
  final DateTime date;
  Tx(this.id, this.income, this.cat, this.amt, this.note, this.date, this.cur);
  Map<String, dynamic> toJson() => {'id': id, 'in': income, 'cat': cat, 'amt': amt, 'note': note, 'date': date.toIso8601String(), 'cur': cur};
  factory Tx.fromJson(Map<String, dynamic> j) =>
      Tx(j['id'], j['in'], j['cat'], (j['amt'] as num).toDouble(), j['note'], DateTime.parse(j['date']), j['cur']);
}

class WalletApp extends StatelessWidget {
  const WalletApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'محفظتي',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(colorScheme: ColorScheme.fromSeed(seedColor: brand), useMaterial3: true),
        darkTheme: ThemeData(colorScheme: ColorScheme.fromSeed(seedColor: brand, brightness: Brightness.dark), useMaterial3: true),
        builder: (c, child) => Directionality(textDirection: TextDirection.rtl, child: child!),
        home: const Home(),
      );
}

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  List<Tx> all = [];
  String cur = '₪';
  DateTime month = DateTime(DateTime.now().year, DateTime.now().month);
  int tab = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final p = await SharedPreferences.getInstance();
    final s = p.getString('tx');
    setState(() {
      if (s != null) all = (jsonDecode(s) as List).map((e) => Tx.fromJson(e)).toList();
      cur = p.getString('cur') ?? '₪';
    });
  }

  Future<void> _save() async {
    final p = await SharedPreferences.getInstance();
    await p.setString('tx', jsonEncode(all.map((e) => e.toJson()).toList()));
    await p.setString('cur', cur);
  }

  List<Tx> get cm => all.where((t) => t.cur == cur && t.date.year == month.year && t.date.month == month.month).toList()
    ..sort((a, b) => b.date.compareTo(a.date));
  double sum(List<Tx> l, bool inc) => l.where((t) => t.income == inc).fold(0.0, (s, t) => s + t.amt);
  String fm(double v) => '${v.round().toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (m) => ',')} $cur';

  void _shift(int d) => setState(() => month = DateTime(month.year, month.month + d));

  Future<void> _add() async {
    final r = await showModalBottomSheet<Tx>(
        context: context, isScrollControlled: true, builder: (_) => AddSheet(cur: cur, id: DateTime.now().millisecondsSinceEpoch));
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
        title: const Text('محفظتي', style: TextStyle(fontWeight: FontWeight.w800)),
        actions: [
          SegmentedButton<String>(
              segments: const [ButtonSegment(value: '₪', label: Text('₪')), ButtonSegment(value: '\$', label: Text('\$'))],
              selected: {cur},
              showSelectedIcon: false,
              onSelectionChanged: (s) {
                setState(() => cur = s.first);
                _save();
              }),
          const SizedBox(width: 12),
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
        if (l.isEmpty) const Padding(padding: EdgeInsets.all(40), child: Center(child: Text('لا توجد عمليات. اضغط + للإضافة.'))),
        for (final t in l)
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
                subtitle: Text('${t.note.isEmpty ? '' : '${t.note} · '}${t.date.day} ${mn[t.date.month - 1]}'),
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
  const AddSheet({super.key, required this.cur, required this.id});
  @override
  State<AddSheet> createState() => _AddState();
}

class _AddState extends State<AddSheet> {
  bool inc = false;
  String? cat;
  final amt = TextEditingController(), note = TextEditingController();
  DateTime date = DateTime.now();
  String? err;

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
            for (final e in cats.entries)
              ChoiceChip(label: Text('${e.value} ${e.key}'), selected: cat == e.key, onSelected: (_) => setState(() => cat = e.key))
          ]),
          TextField(controller: note, decoration: const InputDecoration(hintText: 'ملاحظة (اختياري)')),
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
                Navigator.pop(context, Tx(widget.id, inc, cat!, v, note.text.trim(), date, widget.cur));
              },
              child: const Text('حفظ العملية')),
        ])));
  }
}
