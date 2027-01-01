
import 'package:supabase_flutter/supabase_flutter.dart';
import 'config.dart';
import 'util.dart';

final db = Supabase.instance.client;

// =====================================================
// بيانات المستخدم الحالي - تسجيل دخول محلي
// =====================================================

class Me {
  static Rec? emp;

  static String get id => (emp?['id'] ?? '').toString();

  static String get perm =>
      (emp?['permission'] ?? 'read').toString();

  static bool get isAdmin => perm == 'admin';

  static bool get canWrite => isAdmin || perm == 'write';

  static void clear() {
    emp = null;
  }
}

// لا يعتمد على Supabase Auth.
// يجب أن تكون Me.emp قد عُيّنت بعد نجاح تسجيل الدخول المحلي.
Future<Rec?> loadMe() async {
  return Me.emp;
}

// =====================================================
// جلب البيانات
// =====================================================

Future<List<Rec>> fetch(
  String table, {
  String select = '*',
  String? orderBy,
  bool asc = true,
  Map<String, Object>? eq,
  int? limit,
}) async {
  dynamic query = db.from(table).select(select);

  if (eq != null) {
    for (final entry in eq.entries) {
      query = query.eq(entry.key, entry.value);
    }
  }

  if (orderBy != null && orderBy.isNotEmpty) {
    query = query.order(orderBy, ascending: asc);
  }

  if (limit != null && limit > 0) {
    query = query.limit(limit);
  }

  final result = await query;

  return List<Rec>.from(result);
}

// =====================================================
// قواعد العمولات
// =====================================================

Future<List<Rec>> zoneRules(String zoneId) {
  return fetch(
    'zone_commissions',
    select: '*, employees(name,phone)',
    eq: {'zone_id': zoneId},
  );
}

// =====================================================
// إنشاء قراءة وفاتورة وعمولات وإشعارات
// =====================================================

Future<String> createInvoice({
  required Rec cust,
  required Rec zone,
  required num current,
}) async {
  if (!Me.canWrite) {
    throw Exception('ليس لديك صلاحية إنشاء الفواتير');
  }

  final employeeId = Me.id;

  // لا تسمح بإرسال معرف محلي غير صالح إلى أعمدة UUID.
  final uuidPattern = RegExp(
    r'^[0-9a-fA-F]{8}-'
    r'[0-9a-fA-F]{4}-'
    r'[0-9a-fA-F]{4}-'
    r'[0-9a-fA-F]{4}-'
    r'[0-9a-fA-F]{12}$',
  );

  if (!uuidPattern.hasMatch(employeeId)) {
    throw Exception(
      'معرف المدير المحلي ليس UUID صالحاً. '
      'يجب ربط الدخول بهوية موظف موثوقة قبل إنشاء الفواتير.',
    );
  }

  final prev = n(cust['last_reading']);

  if (current < prev) {
    throw Exception('القراءة الحالية أقل من القراءة السابقة');
  }

  if (current == prev) {
    throw Exception('لم تتغير قراءة العداد');
  }

  final liters = r2(
    (current - prev) * AppConfig.litersPerUnit,
  );

  final price = n(zone['price_per_liter']);
  final fee = n(zone['service_fee']);

  final amount = r2(
    liters * price + fee,
  );

  final rules = await zoneRules(
    zone['id'].toString(),
  );

  // إنشاء القراءة
  final rd = await db
      .from('readings')
      .insert({
        'customer_id': cust['id'],
        'previous_reading': prev,
        'reading': current,
        'liters': liters,
        'created_by': employeeId,
      })
      .select()
      .single();

  // إنشاء الفاتورة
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
        'created_by': employeeId,
      })
      .select()
      .single();

  // حساب العمولات
  final comms = rules.map((r) {
    return {
      'invoice_id': inv['id'],
      'employee_id': r['employee_id'],
      'job_title': r['job_title'],
      'type': r['type'],
      'value': r['value'],
      'amount': commissionAmount(r, amount, liters),
    };
  }).toList();

  if (comms.isNotEmpty) {
    await db.from('invoice_commissions').insert(comms);
  }

  // تحديث آخر قراءة للعميل
  await db
      .from('customers')
      .update({
        'last_reading': current,
      })
      .eq('id', cust['id']);

  // إنشاء الإشعارات
  if (comms.isNotEmpty) {
    final notifs = comms.map((c) {
      return {
        'employee_id': c['employee_id'],
        'title': 'فاتورة جديدة #${inv['number']}',
        'body':
            'العميل ${cust['name']} — '
            'عمولتك ${money(n(c['amount']))} '
            '${AppConfig.currency} '
            '(${c['job_title'] ?? ''})',
      };
    }).toList();

    await db.from('notifications').insert(notifs);
  }

  return inv['id'].toString();
}

// =====================================================
// كشوف الحساب
// =====================================================

class StRow {
  final DateTime date;
  final String desc;
  final num inc;
  final num dec;

  num bal = 0;

  StRow(
    this.date,
    this.desc,
    this.inc,
    this.dec,
  );
}

class Statement {
  final String title;
  final String name;
  final String incLabel;
  final String decLabel;
  final String balLabel;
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
    rows.sort(
      (a, b) => a.date.compareTo(b.date),
    );

    num balance = 0;

    for (final row in rows) {
      balance += row.inc - row.dec;
      row.bal = balance;
    }
  }

  num get totalInc {
    return rows.fold<num>(
      0,
      (sum, row) => sum + row.inc,
    );
  }

  num get totalDec {
    return rows.fold<num>(
      0,
      (sum, row) => sum + row.dec,
    );
  }

  num get balance => totalInc - totalDec;
}

// =====================================================
// كشف حساب العميل
// =====================================================

Future<Statement> customerStatement(
  String id,
  String name,
) async {
  final inv = await fetch(
    'invoices',
    eq: {'customer_id': id},
  );

  final pay = await fetch(
    'payments',
    eq: {'customer_id': id},
  );

  final rows = <StRow>[
    for (final i in inv)
      StRow(
        DateTime.parse(i['created_at'].toString()).toLocal(),
        'فاتورة #${i['number']} — '
        '${money(n(i['liters']))} لتر',
        n(i['amount']),
        0,
      ),

    for (final p in pay)
      StRow(
        DateTime.parse(p['created_at'].toString()).toLocal(),
        'دفعة'
        '${(p['note'] ?? '').toString().isEmpty
            ? ''
            : ' — ${p['note']}'}',
        0,
        n(p['amount']),
      ),
  ];

  return Statement(
    title: 'كشف حساب عميل',
    name: name,
    incLabel: 'إجمالي الفواتير',
    decLabel: 'المدفوع',
    balLabel: 'المتبقي على العميل',
    incIsGood: false,
    rows: rows,
  );
}

// =====================================================
// كشف حساب الموظف
// =====================================================

Future<Statement> employeeStatement(
  String id,
  String name,
) async {
  final com = await fetch(
    'invoice_commissions',
    select: '*, invoices(number, customers(name))',
    eq: {'employee_id': id},
  );

  final out = await fetch(
    'employee_payouts',
    eq: {'employee_id': id},
  );

  final rows = <StRow>[
    for (final c in com)
      StRow(
        DateTime.parse(c['created_at'].toString()).toLocal(),
        'عمولة فاتورة #'
        '${c['invoices']?['number']} — '
        '${c['invoices']?['customers']?['name'] ?? ''}'
        '${(c['job_title'] ?? '').toString().isEmpty
            ? ''
            : ' (${c['job_title']})'}',
        n(c['amount']),
        0,
      ),

    for (final p in out)
      StRow(
        DateTime.parse(p['created_at'].toString()).toLocal(),
        'صرف عمولة'
        '${(p['note'] ?? '').toString().isEmpty
            ? ''
            : ' — ${p['note']}'}',
        0,
        n(p['amount']),
      ),
  ];

  return Statement(
    title: 'كشف حساب موظف',
    name: name,
    incLabel: 'إجمالي العمولات',
    decLabel: 'المصروف',
    balLabel: 'المستحق للموظف',
    incIsGood: true,
    rows: rows,
  );
}

// =====================================================
// رسالة كشف الحساب
// =====================================================

String statementMsg(Statement s) {
  return 'السلام عليكم ${s.name}\n'
      '${s.title} - ${AppConfig.appName}\n'
      '${s.incLabel}: ${money(s.totalInc)} '
      '${AppConfig.currency}\n'
      '${s.decLabel}: ${money(s.totalDec)} '
      '${AppConfig.currency}\n'
      '${s.balLabel}: ${money(s.balance)} '
      '${AppConfig.currency}';
}
