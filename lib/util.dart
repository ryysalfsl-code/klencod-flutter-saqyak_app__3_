import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import 'config.dart';

final messengerKey = GlobalKey<ScaffoldMessengerState>();
typedef Rec = Map<String, dynamic>;

const jobTitles = [
  'موظف التعبئة',
  'موظف التحصيل',
  'موظف الماطور',
  'موظف التوصيل',
  'أخرى',
];

const permLabels = {
  'admin': 'مدير',
  'write': 'تسجيل وقراءة',
  'read': 'قراءة فقط',
};

final NumberFormat _moneyFmt = NumberFormat('#,##0.##', 'en');
final DateFormat _dateFmt = DateFormat('yyyy/MM/dd  HH:mm', 'en');

num n(dynamic v) {
  if (v == null) return 0;
  if (v is num) return v.isFinite ? v : 0;
  final parsed = num.tryParse(toLatin(v.toString()).replaceAll(',', '').trim());
  return (parsed != null && parsed.isFinite) ? parsed : 0;
}

num r2(num v) {
  if (!v.isFinite) return 0;
  return (v * 100).roundToDouble() / 100;
}

String money(num v) => _moneyFmt.format(r2(v));

String dt(dynamic s) {
  if (s == null) return '';
  if (s is DateTime) return _dateFmt.format(s.toLocal());
  final parsed = DateTime.tryParse(s.toString());
  if (parsed == null) return s.toString();
  return _dateFmt.format(parsed.toLocal());
}

String toLatin(String s) {
  const ar = '٠١٢٣٤٥٦٧٨٩';
  const fa = '۰۱۲۳۴۵۶۷۸۹';
  final buf = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    final ch = s[i];
    final arIdx = ar.indexOf(ch);
    if (arIdx != -1) {
      buf.write(arIdx);
      continue;
    }
    final faIdx = fa.indexOf(ch);
    if (faIdx != -1) {
      buf.write(faIdx);
      continue;
    }
    if (ch == '٫') {
      buf.write('.');
    } else if (ch == '،') {
      buf.write(',');
    } else {
      buf.write(ch);
    }
  }
  return buf.toString();
}

num? parseNum(String s) {
  final clean = toLatin(s).replaceAll(',', '').trim();
  if (clean.isEmpty) return null;
  final parsed = num.tryParse(clean);
  return (parsed != null && parsed.isFinite) ? parsed : null;
}

String typeLabel(String t) {
  switch (t) {
    case 'percent':
      return 'نسبة %';
    case 'per_liter':
      return 'لكل لتر';
    default:
      return 'مبلغ ثابت';
  }
}

num commissionAmount(Rec rule, num amount, num liters) {
  final v = n(rule['value']);
  if (v <= 0) return 0;
  switch (rule['type']) {
    case 'percent':
      return r2(amount * v / 100);
    case 'per_liter':
      return r2(liters * v);
    default:
      return r2(v);
  }
}

String usernameToEmail(String u) =>
    '${toLatin(u).trim().toLowerCase().replaceAll(RegExp(r'\s+'), '')}@saqyak.app';

String emailToUsername(String? e) {
  final raw = (e ?? '').trim();
  if (raw.isEmpty) return '';
  return raw.split('@').first;
}

String normalizePhone(String p) {
  var d = toLatin(p).replaceAll(RegExp(r'[^0-9]'), '');
  if (d.startsWith('00')) {
    d = d.substring(2);
  } else if (d.startsWith('0')) {
    d = '${AppConfig.countryCode}${d.substring(1)}';
  } else if (!d.startsWith(AppConfig.countryCode) && d.length <= 9) {
    d = '${AppConfig.countryCode}$d';
  }
  return d;
}

void snack(BuildContext c, String m) {
  final messenger = messengerKey.currentState ?? ScaffoldMessenger.maybeOf(c);
  messenger
    ?..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(m), behavior: SnackBarBehavior.floating));
}

Future<void> openWhatsApp(BuildContext c, String? phone, String msg) async {
  if (phone == null || phone.trim().isEmpty) {
    if (c.mounted) snack(c, 'لا يوجد رقم هاتف مسجل');
    return;
  }
  final normalized = normalizePhone(phone);
  if (normalized.isEmpty) {
    if (c.mounted) snack(c, 'رقم الهاتف غير صالح');
    return;
  }
  final uri = Uri.parse(
    'https://wa.me/$normalized?text=${Uri.encodeComponent(msg)}',
  );
  final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
  if (!ok && c.mounted) snack(c, 'تعذر فتح واتساب');
}

Future<void> offerWhatsApp(
  BuildContext c,
  String? phone,
  String msg, {
  String title = 'إشعار واتساب',
}) async {
  final go = await showDialog<bool>(
    context: c,
    builder: (ctx) => Directionality(
      textDirection: ui.TextDirection.rtl,
      child: AlertDialog(
        title: Text(title),
        content: const Text('هل تريد إرسال إشعار بهذه العملية عبر واتساب؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('لاحقاً'),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.pop(ctx, true),
            icon: const Icon(Icons.chat),
            label: const Text('إرسال'),
          ),
        ],
      ),
    ),
  );
  if (go == true && c.mounted) await openWhatsApp(c, phone, msg);
}

String invoiceMsg(Rec inv) {
  final c = (inv['customers'] as Rec?) ?? const <String, dynamic>{};
  final r = inv['readings'] as Rec?;
  final reads = r == null
      ? ''
      : 'القراءة السابقة: ${money(n(r['previous_reading']))}\n'
          'القراءة الحالية: ${money(n(r['reading']))}\n';
  return 'السلام عليكم ${c['name'] ?? 'عميلنا'}\n'
      'فاتورة مياه رقم ${inv['number'] ?? ''} - ${AppConfig.appName}\n'
      'التاريخ: ${dt(inv['created_at'])}\n'
      '$reads'
      'الاستهلاك: ${money(n(inv['liters']))} لتر\n'
      'سعر اللتر: ${money(n(inv['price_per_liter']))}\n'
      'رسوم الخدمة: ${money(n(inv['service_fee']))}\n'
      'إجمالي الفاتورة: ${money(n(inv['amount']))} ${AppConfig.currency}\n'
      'شكراً لتعاملكم معنا.';
}

String commissionMsg(Rec com, Rec inv) {
  final e = com['employees'] as Rec?;
  final c = (inv['customers'] as Rec?) ?? const <String, dynamic>{};
  return 'مرحباً ${e?['name'] ?? ''}\n'
      'تم تسجيل فاتورة رقم ${inv['number'] ?? ''} للعميل ${c['name'] ?? ''}\n'
      'عمولتك (${com['job_title'] ?? ''}): ${money(n(com['amount']))} ${AppConfig.currency}';
}

class StatBox extends StatelessWidget {
  final String label;
  final String value;
  final Color? color;
  const StatBox(this.label, this.value, {super.key, this.color});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 4),
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
        ),
        child: Column(
          children: [
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.85),
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: color ?? Colors.white,
                fontWeight: FontWeight.w800,
                fontSize: 15,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
