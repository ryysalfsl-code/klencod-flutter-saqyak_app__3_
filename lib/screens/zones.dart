import 'package:flutter/material.dart';
import '../config.dart';
import '../data.dart';
import '../util.dart';

class ZonesPage extends StatefulWidget {
  const ZonesPage({super.key});
  @override
  State<ZonesPage> createState() => _ZonesPageState();
}

class _ZonesPageState extends State<ZonesPage> {
  List<Rec>? zones;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    final r = await fetch('zones', orderBy: 'name');
    if (mounted) setState(() => zones = r);
  }

  Future<void> open([Rec? z]) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => ZoneFormPage(zone: z)));
    load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('المناطق والتسعير')),
      floatingActionButton: FloatingActionButton.extended(
          onPressed: () => open(), icon: const Icon(Icons.add), label: const Text('منطقة جديدة')),
      body: zones == null
          ? const Center(child: CircularProgressIndicator())
          : zones!.isEmpty
              ? const Center(child: Text('أضف أول منطقة'))
              : ListView.builder(
                  padding: const EdgeInsets.only(bottom: 90),
                  itemCount: zones!.length,
                  itemBuilder: (_, i) {
                    final z = zones![i];
                    return Card(
                      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      child: ListTile(
                        leading: const CircleAvatar(child: Icon(Icons.map)),
                        title: Text('${z['name']}'),
                        subtitle: Text(
                            'سعر اللتر: ${money(n(z['price_per_liter']))} • رسوم الخدمة: ${money(n(z['service_fee']))} ${AppConfig.currency}'),
                        trailing: const Icon(Icons.edit),
                        onTap: () => open(z),
                      ),
                    );
                  },
                ),
    );
  }
}

class _Rule {
  String? empId;
  String job = 'موظف التعبئة';
  String type = 'percent';
  final val = TextEditingController();
}

class ZoneFormPage extends StatefulWidget {
  final Rec? zone;
  const ZoneFormPage({super.key, this.zone});
  @override
  State<ZoneFormPage> createState() => _ZoneFormPageState();
}

class _ZoneFormPageState extends State<ZoneFormPage> {
  final name = TextEditingController();
  final price = TextEditingController();
  final fee = TextEditingController(text: '0');
  List<Rec> emps = [];
  final rules = <_Rule>[];
  bool loading = true, saving = false;

  @override
  void initState() {
    super.initState();
    init();
  }

  Future<void> init() async {
    emps = await fetch('employees', orderBy: 'name', eq: {'active': true});
    final z = widget.zone;
    if (z != null) {
      name.text = '${z['name']}';
      price.text = '${n(z['price_per_liter'])}';
      fee.text = '${n(z['service_fee'])}';
      for (final r in await zoneRules(z['id'] as String)) {
        final x = _Rule()
          ..empId = r['employee_id'] as String?
          ..job = (r['job_title'] ?? 'أخرى').toString()
          ..type = (r['type'] ?? 'percent').toString();
        x.val.text = '${n(r['value'])}';
        rules.add(x);
      }
    }
    if (mounted) setState(() => loading = false);
  }

  Future<void> save() async {
    if (name.text.trim().isEmpty) {
      snack(context, 'أدخل اسم المنطقة');
      return;
    }
    setState(() => saving = true);
    try {
      final body = {
        'name': name.text.trim(),
        'price_per_liter': parseNum(price.text) ?? 0,
        'service_fee': parseNum(fee.text) ?? 0,
      };
      String id;
      if (widget.zone == null) {
        final r = await db.from('zones').insert(body).select().single();
        id = r['id'] as String;
      } else {
        id = widget.zone!['id'] as String;
        await db.from('zones').update(body).eq('id', id);
      }
      await db.from('zone_commissions').delete().eq('zone_id', id);
      final list = rules
          .where((r) => r.empId != null)
          .map((r) => {
                'zone_id': id,
                'employee_id': r.empId,
                'job_title': r.job,
                'type': r.type,
                'value': parseNum(r.val.text) ?? 0,
              })
          .toList();
      if (list.isNotEmpty) await db.from('zone_commissions').insert(list);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        setState(() => saving = false);
        snack(context, 'تعذر الحفظ: $e');
      }
    }
  }

  Widget ruleCard(int i) {
    final r = rules[i];
    final jobs = {...jobTitles, r.job}.toList();
    return Card(
      key: ObjectKey(r),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(children: [
          Row(children: [
            Expanded(
              child: DropdownButtonFormField<String>(
                initialValue: r.empId,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'الموظف'),
                items: emps.map((e) => DropdownMenuItem(value: e['id'] as String, child: Text('${e['name']}'))).toList(),
                onChanged: (v) => setState(() => r.empId = v),
              ),
            ),
            IconButton(icon: const Icon(Icons.delete_outline, color: Colors.red), onPressed: () => setState(() => rules.removeAt(i))),
          ]),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            initialValue: r.job,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'الوظيفة في هذه المنطقة'),
            items: jobs.map((j) => DropdownMenuItem(value: j, child: Text(j))).toList(),
            onChanged: (v) => setState(() => r.job = v ?? r.job),
          ),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(
              child: DropdownButtonFormField<String>(
                initialValue: r.type,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'طريقة الاحتساب'),
                items: const [
                  DropdownMenuItem(value: 'percent', child: Text('نسبة % من الفاتورة')),
                  DropdownMenuItem(value: 'fixed', child: Text('مبلغ ثابت')),
                  DropdownMenuItem(value: 'per_liter', child: Text('مبلغ لكل لتر')),
                ],
                onChanged: (v) => setState(() => r.type = v ?? r.type),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              width: 100,
              child: TextField(
                controller: r.val,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'القيمة'),
              ),
            ),
          ]),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.zone == null ? 'منطقة جديدة' : 'تعديل المنطقة')),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(padding: const EdgeInsets.all(16), children: [
              TextField(controller: name, decoration: const InputDecoration(labelText: 'اسم المنطقة')),
              const SizedBox(height: 12),
              TextField(
                  controller: price,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'سعر اللتر')),
              const SizedBox(height: 12),
              TextField(
                  controller: fee,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'رسوم خدمة ثابتة لكل فاتورة (اختياري)')),
              const SizedBox(height: 20),
              Row(children: [
                const Expanded(child: Text('عمولات الموظفين على كل فاتورة', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16))),
                TextButton.icon(onPressed: () => setState(() => rules.add(_Rule())), icon: const Icon(Icons.add), label: const Text('إضافة')),
              ]),
              for (var i = 0; i < rules.length; i++) ruleCard(i),
              const SizedBox(height: 20),
              SizedBox(
                height: 48,
                child: FilledButton.icon(
                    onPressed: saving ? null : save, icon: const Icon(Icons.save), label: const Text('حفظ')),
              ),
            ]),
    );
  }
}
