import 'package:flutter/material.dart';
import '../config.dart';
import '../data.dart';
import '../util.dart';
import 'invoice_new.dart';
import 'statement.dart';

class CustomersPage extends StatefulWidget {
  const CustomersPage({super.key});
  @override
  State<CustomersPage> createState() => _CustomersPageState();
}

class _CustomersPageState extends State<CustomersPage> {
  List<Rec>? all;
  String q = '';

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    final r = await fetch('customers', select: '*, zones(*)', orderBy: 'name');
    if (mounted) setState(() => all = r);
  }

  @override
  Widget build(BuildContext context) {
    final list = (all ?? []).where((c) {
      if (q.isEmpty) return true;
      return '${c['name']} ${c['phone'] ?? ''} ${c['meter_no'] ?? ''}'.contains(q);
    }).toList();
    return Scaffold(
      appBar: AppBar(title: const Text('العملاء')),
      floatingActionButton: Me.canWrite
          ? FloatingActionButton.extended(
              onPressed: () async {
                await Navigator.push(context, MaterialPageRoute(builder: (_) => const CustomerFormPage()));
                load();
              },
              icon: const Icon(Icons.person_add),
              label: const Text('عميل جديد'))
          : null,
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: TextField(
            decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'بحث بالاسم أو الهاتف أو رقم العداد'),
            onChanged: (v) => setState(() => q = v.trim()),
          ),
        ),
        Expanded(
          child: all == null
              ? const Center(child: CircularProgressIndicator())
              : ListView.builder(
                  padding: const EdgeInsets.only(bottom: 90),
                  itemCount: list.length,
                  itemBuilder: (_, i) {
                    final c = list[i];
                    return ListTile(
                      leading: CircleAvatar(child: Text('${c['name']}'.isEmpty ? '?' : '${c['name']}'[0])),
                      title: Text('${c['name']}'),
                      subtitle: Text('${c['zones']?['name'] ?? 'بدون منطقة'} • ${c['phone'] ?? ''}'),
                      trailing: const Icon(Icons.chevron_left),
                      onTap: () async {
                        await Navigator.push(context, MaterialPageRoute(builder: (_) => CustomerPage(customer: c)));
                        load();
                      },
                    );
                  },
                ),
        ),
      ]),
    );
  }
}

class CustomerPage extends StatelessWidget {
  final Rec customer;
  const CustomerPage({super.key, required this.customer});

  @override
  Widget build(BuildContext context) {
    final c = customer;
    return Scaffold(
      appBar: AppBar(title: Text('${c['name']}')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _info(Icons.map, 'المنطقة', '${c['zones']?['name'] ?? '-'}'),
              _info(Icons.phone, 'الهاتف', '${c['phone'] ?? '-'}'),
              _info(Icons.place, 'العنوان', '${c['address'] ?? '-'}'),
              _info(Icons.speed, 'رقم العداد', '${c['meter_no'] ?? '-'}'),
              _info(Icons.water, 'آخر قراءة', money(n(c['last_reading']))),
              _info(Icons.attach_money, 'سعر اللتر', '${money(n(c['zones']?['price_per_liter']))} ${AppConfig.currency}'),
            ]),
          ),
        ),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, children: [
          if (Me.canWrite)
            FilledButton.icon(
                onPressed: () => Navigator.push(
                    context, MaterialPageRoute(builder: (_) => InvoiceNewPage(customer: c))),
                icon: const Icon(Icons.receipt_long),
                label: const Text('قراءة وفاتورة جديدة')),
          FilledButton.tonalIcon(
              onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => StatementPage(isCustomer: true, id: c['id'] as String, name: '${c['name']}', phone: c['phone']))),
              icon: const Icon(Icons.account_balance_wallet),
              label: const Text('كشف الحساب')),
          FilledButton.tonalIcon(
              onPressed: () => openWhatsApp(context, c['phone'], 'السلام عليكم ${c['name']}'),
              icon: const Icon(Icons.chat),
              label: const Text('واتساب')),
          if (Me.canWrite)
            OutlinedButton.icon(
                onPressed: () async {
                  final ok = await Navigator.push<bool>(
                      context, MaterialPageRoute(builder: (_) => CustomerFormPage(customer: c)));
                  if (ok == true && context.mounted) Navigator.pop(context);
                },
                icon: const Icon(Icons.edit),
                label: const Text('تعديل')),
        ]),
      ]),
    );
  }

  Widget _info(IconData i, String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(children: [
          Icon(i, size: 20, color: const Color(0xFF0277BD)),
          const SizedBox(width: 8),
          Text('$k: ', style: const TextStyle(color: Colors.grey)),
          Expanded(child: Text(v, style: const TextStyle(fontWeight: FontWeight.w600))),
        ]),
      );
}

class CustomerFormPage extends StatefulWidget {
  final Rec? customer;
  const CustomerFormPage({super.key, this.customer});
  @override
  State<CustomerFormPage> createState() => _CustomerFormPageState();
}

class _CustomerFormPageState extends State<CustomerFormPage> {
  final name = TextEditingController();
  final phone = TextEditingController();
  final address = TextEditingController();
  final meter = TextEditingController();
  final reading = TextEditingController(text: '0');
  List<Rec> zones = [];
  String? zoneId;
  bool saving = false;

  @override
  void initState() {
    super.initState();
    final c = widget.customer;
    if (c != null) {
      name.text = '${c['name']}';
      phone.text = '${c['phone'] ?? ''}';
      address.text = '${c['address'] ?? ''}';
      meter.text = '${c['meter_no'] ?? ''}';
      reading.text = '${n(c['last_reading'])}';
      zoneId = c['zone_id'] as String?;
    }
    fetch('zones', orderBy: 'name').then((z) {
      if (mounted) setState(() => zones = z);
    });
  }

  Future<void> save() async {
    if (name.text.trim().isEmpty || zoneId == null) {
      snack(context, 'أدخل الاسم واختر المنطقة');
      return;
    }
    setState(() => saving = true);
    final body = {
      'name': name.text.trim(),
      'phone': phone.text.trim(),
      'address': address.text.trim(),
      'meter_no': meter.text.trim(),
      'zone_id': zoneId,
      'last_reading': parseNum(reading.text) ?? 0,
    };
    try {
      if (widget.customer == null) {
        await db.from('customers').insert(body);
      } else {
        await db.from('customers').update(body).eq('id', widget.customer!['id']);
      }
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() => saving = false);
        snack(context, 'تعذر الحفظ: $e');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.customer == null ? 'عميل جديد' : 'تعديل عميل')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        TextField(controller: name, decoration: const InputDecoration(labelText: 'اسم العميل')),
        const SizedBox(height: 12),
        if (zones.isEmpty)
          const LinearProgressIndicator()
        else
          DropdownButtonFormField<String>(
            initialValue: zoneId,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'المنطقة'),
            items: zones.map((z) => DropdownMenuItem(value: z['id'] as String, child: Text('${z['name']}'))).toList(),
            onChanged: (v) => setState(() => zoneId = v),
          ),
        const SizedBox(height: 12),
        TextField(controller: phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'رقم الهاتف (واتساب)')),
        const SizedBox(height: 12),
        TextField(controller: address, decoration: const InputDecoration(labelText: 'العنوان')),
        const SizedBox(height: 12),
        TextField(controller: meter, decoration: const InputDecoration(labelText: 'رقم العداد')),
        const SizedBox(height: 12),
        TextField(
            controller: reading,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'قراءة العداد الحالية (البداية)')),
        const SizedBox(height: 20),
        SizedBox(
            height: 48,
            child: FilledButton.icon(onPressed: saving ? null : save, icon: const Icon(Icons.save), label: const Text('حفظ'))),
      ]),
    );
  }
}
