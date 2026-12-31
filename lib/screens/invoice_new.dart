import 'package:flutter/material.dart';
import '../config.dart';
import '../data.dart';
import '../util.dart';
import 'invoices.dart';

class InvoiceNewPage extends StatefulWidget {
  final Rec? customer;
  const InvoiceNewPage({super.key, this.customer});
  @override
  State<InvoiceNewPage> createState() => _InvoiceNewPageState();
}

class _InvoiceNewPageState extends State<InvoiceNewPage> {
  List<Rec> customers = [];
  Rec? cust;
  Rec? zone;
  List<Rec> rules = [];
  final reading = TextEditingController();
  bool saving = false;

  @override
  void initState() {
    super.initState();
    if (widget.customer != null) {
      pick(widget.customer!);
    } else {
      fetch('customers', select: '*, zones(*)', orderBy: 'name').then((c) {
        if (mounted) setState(() => customers = c);
      });
    }
  }

  Future<void> pick(Rec c) async {
    cust = c;
    zone = c['zones'] as Rec?;
    rules = zone == null ? [] : await zoneRules(zone!['id'] as String);
    reading.clear();
    if (mounted) setState(() {});
  }

  num? get current => parseNum(reading.text);
  num get prev => n(cust?['last_reading']);

  Future<void> save() async {
    final cur = current;
    if (cust == null || zone == null || cur == null || cur < prev) return;
    setState(() => saving = true);
    try {
      final id = await createInvoice(cust: cust!, zone: zone!, current: cur);
      if (!mounted) return;
      Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => InvoicePage(invoiceId: id)));
    } catch (e) {
      if (mounted) {
        setState(() => saving = false);
        snack(context, 'تعذر الحفظ: $e');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final cur = current;
    final valid = cust != null && zone != null && cur != null && cur >= prev;
    final num liters = valid ? r2((cur! - prev) * AppConfig.litersPerUnit) : 0;
    final price = n(zone?['price_per_liter']);
    final fee = n(zone?['service_fee']);
    final num amount = valid ? r2(liters * price + fee) : 0;

    return Scaffold(
      appBar: AppBar(title: const Text('قراءة وفاتورة جديدة')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        if (widget.customer == null)
          Autocomplete<Rec>(
            displayStringForOption: (o) => '${o['name']}',
            optionsBuilder: (v) {
              final t = v.text.trim();
              final src = t.isEmpty
                  ? customers
                  : customers.where((c) => '${c['name']} ${c['phone'] ?? ''} ${c['meter_no'] ?? ''}'.contains(t));
              return src.take(20);
            },
            onSelected: pick,
            fieldViewBuilder: (ctx, ctl, focus, _) => TextField(
              controller: ctl,
              focusNode: focus,
              decoration: const InputDecoration(labelText: 'ابحث عن العميل (اسم / هاتف / عداد)', prefixIcon: Icon(Icons.search)),
            ),
          )
        else
          Card(child: ListTile(leading: const Icon(Icons.person), title: Text('${widget.customer!['name']}'))),
        const SizedBox(height: 12),
        if (cust != null && zone == null)
          const Card(
              color: Color(0xFFFFEBEE),
              child: Padding(padding: EdgeInsets.all(12), child: Text('هذا العميل غير مرتبط بمنطقة. عدّل بياناته أولاً.'))),
        if (cust != null && zone != null) ...[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('المنطقة: ${zone!['name']}', style: const TextStyle(fontWeight: FontWeight.bold)),
                Text('سعر اللتر: ${money(price)} • رسوم الخدمة: ${money(fee)} ${AppConfig.currency}'),
                const Divider(),
                Text('القراءة السابقة: ${money(prev)}', style: const TextStyle(fontSize: 16)),
                const SizedBox(height: 10),
                TextField(
                  controller: reading,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    labelText: 'القراءة الحالية',
                    errorText: (cur != null && cur < prev) ? 'القراءة أقل من السابقة' : null,
                  ),
                ),
              ]),
            ),
          ),
          if (valid) ...[
            const SizedBox(height: 8),
            Card(
              color: const Color(0xFFE1F5FE),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(children: [
                  _line('الاستهلاك', '${money(liters)} لتر'),
                  _line('قيمة الاستهلاك', '${money(r2(liters * price))} ${AppConfig.currency}'),
                  _line('رسوم الخدمة', '${money(fee)} ${AppConfig.currency}'),
                  const Divider(),
                  _line('إجمالي الفاتورة', '${money(amount)} ${AppConfig.currency}', bold: true),
                ]),
              ),
            ),
            if (rules.isNotEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('توزيع العمولات', style: TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 6),
                    for (final r in rules)
                      _line('${r['employees']?['name'] ?? ''} (${r['job_title'] ?? ''})',
                          '${money(commissionAmount(r, amount, liters))} ${AppConfig.currency}'),
                  ]),
                ),
              ),
            const SizedBox(height: 12),
            SizedBox(
              height: 50,
              child: FilledButton.icon(
                  onPressed: saving ? null : save, icon: const Icon(Icons.check), label: const Text('حفظ وإصدار الفاتورة')),
            ),
          ],
        ],
      ]),
    );
  }

  Widget _line(String k, String v, {bool bold = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [
          Expanded(child: Text(k)),
          Text(v, style: TextStyle(fontWeight: bold ? FontWeight.bold : FontWeight.w500, fontSize: bold ? 17 : 14)),
        ]),
      );
}
