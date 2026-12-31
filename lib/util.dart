import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import 'config.dart';

final messengerKey = GlobalKey<ScaffoldMessengerState>();
typedef Rec = Map<String, dynamic>;

const jobTitles = ['موظف التعبئة', 'موظف التحصيل', 'موظف الماطور', 'موظف التوصيل', 'أخرى'];
const permLabels = {'admin': 'مدير', 'write': 'تسجيل وقراءة', 'read': 'قراءة فقط'};

num n(dynamic v) {
  if (v == null) return 0;
  if (v is num) return v;
  return num.tryParse(v.toString()) ?? 0;
}

num r2(num v) => (v * 100).round() / 100;
String money(num v) => NumberFormat('#,##0.##', 'en').format(v);

String dt(dynamic s) {
  if (s == null) return '';
  return DateFormat('yyyy/MM/dd  HH:mm', 'en').format(DateTime.parse(s.toString()).toLocal());
}

String toLatin(String s) {
  const ar = '٠١٢٣٤٥٦٧٨٩';
  const fa = '۰۱۲۳۴۵۶۷۸۹';
  var o = s;
  for (var i = 0; i < 10; i++) {
    o = o.replaceAll(ar[i], '$i').replaceAll(fa[i], '$i');
  }
  return o.replaceAll('٫', '.').replaceAll('،', ',');
}

num? parseNum(String s) => num.tryParse(toLatin(s).replaceAll(',', '').trim());

String typeLabel(String t) => t == 'percent' ? 'نسبة %' : (t == 'per_liter' ? 'لكل لتر' : 'مبلغ ثابت');

num commissionAmount(Rec rule, num amount, num liters) {
  final v = n(rule['value']);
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
    '${toLatin(u).trim().toLowerCase().replaceAll(RegExp(r'\s'), '')}@saqyak.app';
String emailToUsername(String? e) => (e ?? '').split('@').first;

String normalizePhone(String p) {
  var d = toLatin(p).replaceAll(RegExp(r'[^0-9]'), '');
  if (d.startsWith('00')) {
    d = d.substring(2);
  } else if (d.startsWith('0')) {
    d = AppConfig.countryCode + d.substring(1);
  } else if (!d.startsWith(AppConfig.countryCode) && d.length <= 9) {
    d = AppConfig.countryCode + d;
  }
  return d;
}

void snack(BuildContext c, String m) {
  ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text(m)));
}

Future<void> openWhatsApp(BuildContext c, String? phone, String msg) async {
  if (phone == null || phone.trim().isEmpty) {
    snack(c, 'لا يوجد رقم هاتف مسجل');
    return;
  }
  final uri = Uri.parse('https://wa.me/${normalizePhone(phone)}?text=${Uri.encodeComponent(msg)}');
  final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
  if (!ok && c.mounted) snack(c, 'تعذر فتح واتساب');
}

Future<void> offerWhatsApp(BuildContext c, String? phone, String msg, {String title = 'إشعار واتساب'}) async {
  final go = await showDialog<bool>(
    context: c,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: const Text('هل تريد إرسال إشعار بهذه العملية عبر واتساب؟'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('لاحقاً')),
        FilledButton.icon(
          onPressed: () => Navigator.pop(ctx, true),
          icon: const Icon(Icons.chat),
          label: const Text('إرسال'),
        ),
      ],
    ),
  );
  if (go == true && c.mounted) await openWhatsApp(c, phone, msg);
}

String invoiceMsg(Rec inv) {
  final c = inv['customers'] as Rec;
  final r = inv['readings'] as Rec?;
  final reads = r == null
      ? ''
      : 'القراءة السابقة: ${money(n(r['previous_reading']))}\nالقراءة الحالية: ${money(n(r['reading']))}\n';
  return 'السلام عليكم ${c['name']}\n'
      'فاتورة مياه رقم ${inv['number']} - ${AppConfig.appName}\n'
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
  final c = inv['customers'] as Rec;
  return 'مرحباً ${e?['name'] ?? ''}\n'
      'تم تسجيل فاتورة رقم ${inv['number']} للعميل ${c['name']}\n'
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
        decoration: BoxDecoration(color: Colors.white.withOpacity(0.18), borderRadius: BorderRadius.circular(12)),
        child: Column(children: [
          Text(label, style: const TextStyle(color: Colors.white70, fontSize: 12)),
          const SizedBox(height: 4),
          Text(value, style: TextStyle(color: color ?? Colors.white, fontWeight: FontWeight.bold, fontSize: 15)),
        ]),
      ),
    );
  }
}
