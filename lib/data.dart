import 'package:supabase_flutter/supabase_flutter.dart';
import 'config.dart';
import 'util.dart';

final db = Supabase.instance.client;

class Me {
  static Rec? emp;
  static String get id => emp!['id'] as String;
  static String get perm => (emp?['permission'] ?? 'read') as String;
  static bool get isAdmin => perm == 'admin';
  static bool get canWrite => perm == 'admin' || perm == 'write';
}

Future<Rec?> loadMe() async {
  final email = db.auth.currentUser?.email?.toLowerCase();
  if (email == null) return null;
  final r = await db.from('employees').select().eq('email', email).eq('active', true).maybeSingle();
  Me.emp = r;
  return r;
}

Future<List<Rec>> fetch(String table,
    {String select = '*', String? orderBy, bool asc = true, Map<String, Object>? eq, int? limit}) async {
  var f = db.from(table).select(select);
  eq?.forEach((k, v) {
    f = f.eq(k, v);
  });
  if (orderBy == null) return List<Rec>.from(await f);
  final o = f.order(orderBy, ascending: asc);
  return List<Rec>.from(limit == null ? await o : await o.limit(limit));
}

Future<List<Rec>> zoneRules(String zoneId) =>
    fetch('zone_commissions', select: '*, employees(name,phone)', eq: {'zone_id': zoneId});

/// ينشئ قراءة + فاتورة + عمولات + إشعارات ويعيد رقم الفاتورة (id)
Future<String> createInvoice({required Rec cust, required Rec zone, required num current}) async {
  final prev = n(cust['last_reading']);
  final liters = r2((current - prev) * AppConfig.litersPerUnit);
  final price = n(zone['price_per_liter']);
  final fee = n(zone['service_fee']);
  final amount = r2(liters * price + fee);
  final rules = await zoneRules(zone['id'] as String);

  final rd = await db
      .from('readings')
      .insert({
        'customer_id': cust['id'],
        'previous_reading': prev,
        'reading': current,
        'liters': liters,
        'created_by': Me.id,
      })
      .select()
      .single();

  final inv = await db
      .from('invoices')
      .insert({
        'customer_id': cust['id'],
        'zone_id': zone['id'],
        'reading_id': rd['id'],
        'liters': liters,
        'price_per_liter': price,
        'service_fee': fee,
        'amount': amount,
        'created_by': Me.id,
      })
      .select()
      .single();

  final comms = rules
      .map((r) => {
            'invoice_id': inv['id'],
            'employee_id': r['employee_id'],
            'job_title': r['job_title'],
            'type': r['type'],
            'value': r['value'],
            'amount': commissionAmount(r, amount, liters),
          })
      .toList();
  if (comms.isNotEmpty) await db.from('invoice_commissions').insert(comms);

  await db.from('customers').update({'last_reading': current}).eq('id', cust['id']);

  if (comms.isNotEmpty) {
    final notifs = comms
        .map((c) => {
              'employee_id': c['employee_id'],
              'title': 'فاتورة جديدة #${inv['number']}',
              'body':
                  'العميل ${cust['name']} — عمولتك ${money(n(c['amount']))} ${AppConfig.currency} (${c['job_title'] ?? ''})',
            })
        .toList();
    await db.from('notifications').insert(notifs);
  }
  return inv['id'] as String;
}

// ---------- كشوف الحساب ----------
class StRow {
  final DateTime date;
  final String desc;
  final num inc;
  final num dec;
  num bal = 0;
  StRow(this.date, this.desc, this.inc, this.dec);
}

class Statement {
  final String title, name, incLabel, decLabel, balLabel;
  final bool incIsGood;
  final List<StRow> rows;
  Statement({
    required this.title,
    required this.name,
    required this.incLabel,
    required this.decLabel,
    required this.balLabel,
    required this.incIsGood,
    required this.rows,
  }) {
    rows.sort((a, b) => a.date.compareTo(b.date));
    num b = 0;
    for (final r in rows) {
      b += r.inc - r.dec;
      r.bal = b;
    }
  }
  num get totalInc => rows.fold<num>(0, (s, r) => s + r.inc);
  num get totalDec => rows.fold<num>(0, (s, r) => s + r.dec);
  num get balance => totalInc - totalDec;
}

Future<Statement> customerStatement(String id, String name) async {
  final inv = await fetch('invoices', eq: {'customer_id': id});
  final pay = await fetch('payments', eq: {'customer_id': id});
  final rows = <StRow>[
    for (final i in inv)
      StRow(DateTime.parse(i['created_at']).toLocal(),
          'فاتورة #${i['number']} — ${money(n(i['liters']))} لتر', n(i['amount']), 0),
    for (final p in pay)
      StRow(DateTime.parse(p['created_at']).toLocal(),
          'دفعة${(p['note'] ?? '').toString().isEmpty ? '' : ' — ${p['note']}'}', 0, n(p['amount'])),
  ];
  return Statement(
      title: 'كشف حساب عميل',
      name: name,
      incLabel: 'إجمالي الفواتير',
      decLabel: 'المدفوع',
      balLabel: 'المتبقي على العميل',
      incIsGood: false,
      rows: rows);
}

Future<Statement> employeeStatement(String id, String name) async {
  final com = await fetch('invoice_commissions',
      select: '*, invoices(number, customers(name))', eq: {'employee_id': id});
  final out = await fetch('employee_payouts', eq: {'employee_id': id});
  final rows = <StRow>[
    for (final c in com)
      StRow(
          DateTime.parse(c['created_at']).toLocal(),
          'عمولة فاتورة #${c['invoices']?['number']} — ${c['invoices']?['customers']?['name'] ?? ''}'
          '${(c['job_title'] ?? '').toString().isEmpty ? '' : ' (${c['job_title']})'}',
          n(c['amount']),
          0),
    for (final p in out)
      StRow(DateTime.parse(p['created_at']).toLocal(),
          'صرف عمولة${(p['note'] ?? '').toString().isEmpty ? '' : ' — ${p['note']}'}', 0, n(p['amount'])),
  ];
  return Statement(
      title: 'كشف حساب موظف',
      name: name,
      incLabel: 'إجمالي العمولات',
      decLabel: 'المصروف',
      balLabel: 'المستحق للموظف',
      incIsGood: true,
      rows: rows);
}

String statementMsg(Statement s) =>
    'السلام عليكم ${s.name}\n${s.title} - ${AppConfig.appName}\n'
    '${s.incLabel}: ${money(s.totalInc)} ${AppConfig.currency}\n'
    '${s.decLabel}: ${money(s.totalDec)} ${AppConfig.currency}\n'
    '${s.balLabel}: ${money(s.balance)} ${AppConfig.currency}';
