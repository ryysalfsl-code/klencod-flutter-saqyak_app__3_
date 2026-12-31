import 'package:flutter/material.dart';
import '../config.dart';
import '../data.dart';
import '../ui/report_table_card.dart';
import '../ui/report_theme.dart';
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
    final r = await fetch(
      'invoices',
      select: '*, customers(name), zones(name)',
      orderBy: 'created_at',
      asc: false,
      limit: 300,
    );
    if (mounted) setState(() => list = r);
  }

  @override
  Widget build(BuildContext context) {
    final items = list ?? const <Rec>[];
    final totalAmount = items.fold<num>(0, (s, x) => s + n(x['amount']));

    final rows = items.map((x) {
      final invNum = '${x['number'] ?? ''}';
      final custName = (x['customers']?['name'] ?? 'عميل').toString();
      final zoneName = (x['zones']?['name'] ?? '').toString();
      return ReportRowData(
        title: '#$invNum • $custName',
        subtitle: zoneName.isEmpty ? dt(x['created_at']) : '$zoneName • ${dt(x['created_at'])}',
        amountText: '${money(n(x['amount']))} ${AppConfig.currency}',
        badgeText: 'فاتورة',
      );
    }).toList();

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(title: const Text('الفواتير')),
        body: list == null
            ? const Center(child: CircularProgressIndicator())
            : RefreshIndicator(
                onRefresh: load,
                child: ListView(
                  padding: const EdgeInsets.all(14),
                  children: [
                    ReportSummaryHeader(
                      title: 'تقرير الفواتير',
                      subtitle: 'آخر ${items.length} فاتورة مسجلة',
                      kpis: [
                        ReportKpiItem(
                          label: 'عدد الفواتير',
                          value: '${items.length}',
                          icon: Icons.receipt_long_outlined,
                        ),
                        ReportKpiItem(
                          label: 'إجمالي المبالغ',
                          value: '${money(totalAmount)} ${AppConfig.currency}',
                          icon: Icons.payments_outlined,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (items.isEmpty)
                      const ReportSectionCard(
                        sectionTitle: 'سجل الفواتير',
                        rows: [],
                        emptyText: 'لا توجد فواتير',
                      )
                    else
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: ListView.separated(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: items.length,
                            separatorBuilder: (_, __) => const Divider(
                              height: 1,
                              color: SaqyakTheme.borderColor,
                            ),
                            itemBuilder: (_, i) {
                              final x = items[i];
                              final row = rows[i];
                              return ListTile(
                                leading: CircleAvatar(
                                  backgroundColor: const Color(0xFFE1F5FE),
                                  foregroundColor: SaqyakTheme.primaryDark,
                                  child: Text(
                                    '${x['number']}',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                title: Text(
                                  '${x['customers']?['name'] ?? ''}',
                                  style: const TextStyle(fontWeight: FontWeight.w600),
                                ),
                                subtitle: Text(
                                  row.subtitle ?? '',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: SaqyakTheme.textMuted,
                                  ),
                                ),
                                trailing: Text(
                                  row.amountText,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    color: SaqyakTheme.primaryDark,
                                  ),
                                ),
                                onTap: () async {
                                  await Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => InvoicePage(invoiceId: x['id'] as String),
                                    ),
                                  );
                                  load();
                                },
                              );
                            },
                          ),
                        ),
                      ),
                  ],
                ),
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
            decoration: const InputDecoration(labelText: 'المبلغ'),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: note,
            decoration: const InputDecoration(labelText: 'ملاحظة (اختياري)'),
          ),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('حفظ')),
        ],
      ),
    );
    final v = parseNum(amt.text);
    amt.dispose();
    note.dispose();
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
        title: 'إشعار العميل بالدفعة',
      );
    } catch (e) {
      if (mounted) snack(context, 'تعذر الحفظ: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (inv == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('الفاتورة')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    final i = inv!;
    final c = i['customers'] as Rec;
    final coms = List<Rec>.from(i['invoice_commissions'] ?? []);
    final amount = n(i['amount']);
    final remaining = amount - paid;

    final detailRows = <ReportRowData>[
      if (i['readings'] != null) ...[
        ReportRowData(
          title: 'القراءة السابقة',
          amountText: money(n(i['readings']['previous_reading'])),
          amountColor: SaqyakTheme.textPrimary,
        ),
        ReportRowData(
          title: 'القراءة الحالية',
          amountText: money(n(i['readings']['reading'])),
          amountColor: SaqyakTheme.textPrimary,
        ),
      ],
      ReportRowData(
        title: 'الاستهلاك',
        amountText: SaqyakTheme.formatLiters(n(i['liters'])),
        amountColor: SaqyakTheme.textPrimary,
      ),
      ReportRowData(
        title: 'سعر اللتر',
        amountText: '${money(n(i['price_per_liter']))} ${AppConfig.currency}',
        amountColor: SaqyakTheme.textMuted,
      ),
      ReportRowData(
        title: 'رسوم الخدمة',
        amountText: '${money(n(i['service_fee']))} ${AppConfig.currency}',
        amountColor: SaqyakTheme.textMuted,
      ),
    ];

    final paymentRows = pays.map((p) {
      final pNote = (p['note'] ?? '').toString().trim();
      return ReportRowData(
        title: '${money(n(p['amount']))} ${AppConfig.currency}',
        subtitle: pNote.isEmpty ? dt(p['created_at']) : '${dt(p['created_at'])} • $pNote',
        amountText: 'مسددة',
        amountColor: SaqyakTheme.success,
      );
    }).toList();

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(title: Text('فاتورة #${i['number']}')),
        body: ListView(
          padding: const EdgeInsets.all(14),
          children: [
            ReportSummaryHeader(
              title: '${c['name']}',
              subtitle: '${i['zones']?['name'] ?? ''} • ${dt(i['created_at'])}',
              kpis: [
                ReportKpiItem(
                  label: 'الإجمالي',
                  value: '${money(amount)} ${AppConfig.currency}',
                  icon: Icons.receipt_outlined,
                ),
                ReportKpiItem(
                  label: 'المدفوع',
                  value: '${money(paid)} ${AppConfig.currency}',
                  icon: Icons.check_circle_outline,
                  color: const Color(0xFFA7F3D0),
                ),
                ReportKpiItem(
                  label: 'المتبقي',
                  value: '${money(remaining)} ${AppConfig.currency}',
                  icon: Icons.pending_actions_outlined,
                  color: remaining > 0 ? const Color(0xFFFDE68A) : const Color(0xFFA7F3D0),
                ),
                ReportKpiItem(
                  label: 'العمولات',
                  value: '${coms.length}',
                  icon: Icons.groups_outlined,
                ),
              ],
              onShareWhatsApp: () => openWhatsApp(context, c['phone'], invoiceMsg(i)),
            ),
            const SizedBox(height: 12),
            ReportSectionCard(
              sectionTitle: 'تفاصيل القراءة والاستهلاك',
              rows: detailRows,
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () => openWhatsApp(context, c['phone'], invoiceMsg(i)),
                    icon: const Icon(Icons.chat),
                    label: const Text('إرسال الفاتورة للعميل'),
                  ),
                ),
                if (Me.canWrite) ...[
                  const SizedBox(width: 8),
                  FilledButton.tonalIcon(
                    onPressed: addPayment,
                    icon: const Icon(Icons.payments),
                    label: const Text('دفعة'),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 14),
            const Text(
              'عمولات الموظفين',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 16,
                color: SaqyakTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            if (coms.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(12),
                  child: Text('لا توجد عمولات لهذه الفاتورة'),
                ),
              ),
            for (final k in coms)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Card(
                  child: ListTile(
                    title: Text(
                      '${k['employees']?['name'] ?? ''}',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      '${k['job_title'] ?? ''} • ${typeLabel('${k['type']}')} ${money(n(k['value']))}',
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${money(n(k['amount']))} ${AppConfig.currency}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            color: SaqyakTheme.accentMint,
                          ),
                        ),
                        IconButton(
                          tooltip: 'إشعار واتساب للموظف',
                          icon: const Icon(Icons.chat, color: Color(0xFF25D366)),
                          onPressed: () => openWhatsApp(
                            context,
                            k['employees']?['phone'],
                            commissionMsg(k, i),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            if (pays.isNotEmpty) ...[
              const SizedBox(height: 6),
              ReportSectionCard(
                sectionTitle: 'الدفعات المسجلة',
                rows: paymentRows,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
