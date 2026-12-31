import 'package:flutter/material.dart';
import '../config.dart';
import '../data.dart';
import '../pdf_statement.dart';
import '../util.dart';

class StatementPage extends StatefulWidget {
  final bool isCustomer;
  final String id;
  final String name;
  final String? phone;
  const StatementPage({super.key, required this.isCustomer, required this.id, required this.name, this.phone});
  @override
  State<StatementPage> createState() => _StatementPageState();
}

class _StatementPageState extends State<StatementPage> {
  Statement? st;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    final s = widget.isCustomer
        ? await customerStatement(widget.id, widget.name)
        : await employeeStatement(widget.id, widget.name);
    if (mounted) setState(() => st = s);
  }

  bool get canAdd => widget.isCustomer ? Me.canWrite : Me.isAdmin;

  Future<void> add() async {
    final amt = TextEditingController();
    final note = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(widget.isCustomer ? 'تسجيل دفعة' : 'صرف عمولة'),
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
      if (widget.isCustomer) {
        await db.from('payments').insert({'customer_id': widget.id, 'amount': v, 'note': note.text.trim(), 'created_by': Me.id});
      } else {
        await db.from('employee_payouts').insert({'employee_id': widget.id, 'amount': v, 'note': note.text.trim(), 'created_by': Me.id});
      }
      await load();
      if (!mounted) return;
      final msg = widget.isCustomer
          ? 'السلام عليكم ${widget.name}\nتم استلام دفعة بمبلغ ${money(v)} ${AppConfig.currency}\nالمتبقي عليكم: ${money(st!.balance)} ${AppConfig.currency}\nشكراً لكم.'
          : 'مرحباً ${widget.name}\nتم صرف مبلغ ${money(v)} ${AppConfig.currency} من عمولاتك\nالمتبقي لك: ${money(st!.balance)} ${AppConfig.currency}';
      await offerWhatsApp(context, widget.phone, msg);
    } catch (e) {
      if (mounted) snack(context, 'تعذر الحفظ: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = st;
    return Scaffold(
      appBar: AppBar(
        title: const Text('كشف الحساب'),
        actions: s == null
            ? null
            : [
                IconButton(tooltip: 'مشاركة PDF', icon: const Icon(Icons.picture_as_pdf), onPressed: () => shareStatementPdf(s)),
                IconButton(tooltip: 'طباعة', icon: const Icon(Icons.print), onPressed: () => printStatementPdf(s)),
              ],
      ),
      floatingActionButton: (s != null && canAdd)
          ? FloatingActionButton.extended(
              onPressed: add,
              icon: const Icon(Icons.add),
              label: Text(widget.isCustomer ? 'تسجيل دفعة' : 'صرف عمولة'))
          : null,
      body: s == null
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: load,
              child: ListView(padding: const EdgeInsets.fromLTRB(14, 14, 14, 90), children: [
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18),
                      gradient: const LinearGradient(colors: [Color(0xFF01579B), Color(0xFF26C6DA)])),
                  child: Column(children: [
                    Text(s.title, style: const TextStyle(color: Colors.white70)),
                    Text(s.name, style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 10),
                    Text(s.balLabel, style: const TextStyle(color: Colors.white70)),
                    Text('${money(s.balance)} ${AppConfig.currency}',
                        style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 10),
                    Row(children: [StatBox(s.incLabel, money(s.totalInc)), StatBox(s.decLabel, money(s.totalDec))]),
                  ]),
                ),
                const SizedBox(height: 8),
                if ((widget.phone ?? '').isNotEmpty)
                  OutlinedButton.icon(
                      onPressed: () => openWhatsApp(context, widget.phone, statementMsg(s)),
                      icon: const Icon(Icons.chat, color: Color(0xFF25D366)),
                      label: const Text('إرسال ملخص الحساب عبر واتساب')),
                const SizedBox(height: 8),
                if (s.rows.isEmpty) const Padding(padding: EdgeInsets.all(24), child: Center(child: Text('لا توجد حركات'))),
                for (final r in s.rows.reversed)
                  Card(
                    margin: const EdgeInsets.symmetric(vertical: 4),
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: ((r.inc > 0) == s.incIsGood ? Colors.green : Colors.red).withOpacity(0.12),
                        child: Icon(r.inc > 0 ? Icons.add : Icons.remove,
                            color: (r.inc > 0) == s.incIsGood ? Colors.green : Colors.red),
                      ),
                      title: Text(r.desc, style: const TextStyle(fontSize: 14)),
                      subtitle: Text(dt(r.date.toIso8601String())),
                      trailing: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                        Text(money(r.inc > 0 ? r.inc : r.dec), style: const TextStyle(fontWeight: FontWeight.bold)),
                        Text('الرصيد ${money(r.bal)}', style: const TextStyle(fontSize: 11, color: Colors.grey)),
                      ]),
                    ),
                  ),
              ]),
            ),
    );
  }
}
