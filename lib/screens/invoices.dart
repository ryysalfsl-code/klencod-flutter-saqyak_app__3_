import 'package:flutter/material.dart';
import '../config.dart';
import '../data.dart';
import '../util.dart';

class InvoicesPage extends StatefulWidget {
  const InvoicesPage({super.key});
  @override
  State<InvoicesPage> createState() => _InvoicesPageState();
}

class _InvoicesPageState extends State<InvoicesPage> {
  List<Rec>? list;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    final r = await fetch('invoices',
        select: '*, customers(name), zones(name)', orderBy: 'created_at', asc: false, limit: 300);
    if (mounted) setState(() => list = r);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('الفواتير')),
      body: list == null
          ? const Center(child: CircularProgressIndicator())
          : list!.isEmpty
              ? const Center(child: Text('لا توجد فواتير'))
              : RefreshIndicator(
                  onRefresh: load,
                  child: ListView.separated(
                    itemCount: list!.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (_, i) {
                      final x = list![i];
                      return ListTile(
                        leading: CircleAvatar(child: Text('${x['number']}', style: const TextStyle(fontSize: 12))),
                        title: Text('${x['customers']?['name'] ?? ''}'),
                        subtitle: Text('${x['zones']?['name'] ?? ''} • ${dt(x['created_at'])}'),
                        trailing: Text('${money(n(x['amount']))} ${AppConfig.currency}',
                            style: const TextStyle(fontWeight: FontWeight.bold)),
                        onTap: () async {
                          await Navigator.push(context, MaterialPageRoute(builder: (_) => InvoicePage(invoiceId: x['id'] as String)));
                          load();
                        },
                      );
                    },
                  ),
                ),
    );
  }
}

class InvoicePage extends StatefulWidget {
  final String invoiceId;
  const InvoicePage({super.key, required this.invoiceId});
  @override
  State<InvoicePage> createState() => _InvoicePageState();
}

class _InvoicePageState extends State<InvoicePage> {
  Rec? inv;
  List<Rec> pays = [];

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    final r = await db
        .from('invoices')
        .select('*, customers(*), zones(name), readings(*), invoice_commissions(*, employees(name,phone))')
        .eq('id', widget.invoiceId)
        .single();
    final p = await fetch('payments', eq: {'invoice_id': widget.invoiceId}, orderBy: 'created_at');
    if (mounted) {
      setState(() {
        inv = r;
        pays = p;
      });
    }
  }

  num get paid => pays.fold<num>(0, (s, p) => s + n(p['amount']));

  Future<void> addPayment() async {
    final remaining = n(inv!['amount']) - paid;
    final amt = TextEditingController(text: remaining > 0 ? '$remaining' : '');
    final note = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('تسجيل دفعة'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(
              controller: amt,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'المبلغ')),
          const SizedBox(height: 10),
          TextField(controller: note, decoration: const InputDecoration(labelText: 'ملاحظة (اختياري)')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('حفظ')),
        ],
      ),
    );
    final v = parseNum(amt.text);
    if (ok != true || v == null || v <= 0) return;
    try {
      await db.from('payments').insert({
        'invoice_id': widget.invoiceId,
        'customer_id': inv!['customer_id'],
        'amount': v,
        'note': note.text.trim(),
        'created_by': Me.id,
      });
      await load();
      if (!mounted) return;
      final c = inv!['customers'] as Rec;
      await offerWhatsApp(
          context,
          c['phone'],
          'السلام عليكم ${c['name']}\nتم استلام دفعة بمبلغ ${money(v)} ${AppConfig.currency} '
          'على الفاتورة رقم ${inv!['number']}\nالمتبقي على الفاتورة: ${money(n(inv!['amount']) - paid)} ${AppConfig.currency}\nشكراً لكم.',
          title: 'إشعار العميل بالدفعة');
    } catch (e) {
      if (mounted) snack(context, 'تعذر الحفظ: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (inv == null) {
      return Scaffold(appBar: AppBar(title: const Text('الفاتورة')), body: const Center(child: CircularProgressIndicator()));
    }
    final i = inv!;
    final c = i['customers'] as Rec;
    final coms = List<Rec>.from(i['invoice_commissions'] ?? []);
    final amount = n(i['amount']);
    final remaining = amount - paid;
    return Scaffold(
      appBar: AppBar(title: Text('فاتورة #${i['number']}')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              gradient: const LinearGradient(colors: [Color(0xFF0277BD), Color(0xFF26C6DA)])),
          child: Column(children: [
            Text('${c['name']}', style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
            Text('${i['zones']?['name'] ?? ''} • ${dt(i['created_at'])}', style: const TextStyle(color: Colors.white70)),
            const SizedBox(height: 12),
            Row(children: [
              StatBox('الإجمالي', money(amount)),
              StatBox('المدفوع', money(paid)),
              StatBox('المتبقي', money(remaining)),
            ]),
          ]),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(children: [
              if (i['readings'] != null) ...[
                _line('القراءة السابقة', money(n(i['readings']['previous_reading']))),
                _line('القراءة الحالية', money(n(i['readings']['reading']))),
              ],
              _line('الاستهلاك', '${money(n(i['liters']))} لتر'),
              _line('سعر اللتر', money(n(i['price_per_liter']))),
              _line('رسوم الخدمة', money(n(i['service_fee']))),
            ]),
          ),
        ),
        const SizedBox(height: 4),
        Row(children: [
          Expanded(
            child: FilledButton.icon(
                onPressed: () => openWhatsApp(context, c['phone'], invoiceMsg(i)),
                icon: const Icon(Icons.chat),
                label: const Text('إرسال الفاتورة للعميل')),
          ),
          if (Me.canWrite) ...[
            const SizedBox(width: 8),
            FilledButton.tonalIcon(onPressed: addPayment, icon: const Icon(Icons.payments), label: const Text('دفعة')),
          ],
        ]),
        const SizedBox(height: 16),
        const Text('عمولات الموظفين', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        if (coms.isEmpty) const Padding(padding: EdgeInsets.all(8), child: Text('لا توجد عمولات لهذه الفاتورة')),
        for (final k in coms)
          Card(
            child: ListTile(
              title: Text('${k['employees']?['name'] ?? ''}'),
              subtitle: Text('${k['job_title'] ?? ''} • ${typeLabel('${k['type']}')} ${money(n(k['value']))}'),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                Text('${money(n(k['amount']))} ${AppConfig.currency}', style: const TextStyle(fontWeight: FontWeight.bold)),
                IconButton(
                  tooltip: 'إشعار واتساب للموظف',
                  icon: const Icon(Icons.chat, color: Color(0xFF25D366)),
                  onPressed: () => openWhatsApp(context, k['employees']?['phone'], commissionMsg(k, i)),
                ),
              ]),
            ),
          ),
        if (pays.isNotEmpty) ...[
          const SizedBox(height: 12),
          const Text('الدفعات', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          for (final p in pays)
            ListTile(
              dense: true,
              leading: const Icon(Icons.check_circle, color: Colors.green),
              title: Text('${money(n(p['amount']))} ${AppConfig.currency}'),
              subtitle: Text('${dt(p['created_at'])} ${p['note'] ?? ''}'),
            ),
        ],
      ]),
    );
  }

  Widget _line(String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [Expanded(child: Text(k)), Text(v, style: const TextStyle(fontWeight: FontWeight.w600))]),
      );
}
