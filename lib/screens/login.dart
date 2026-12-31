import 'package:flutter/material.dart';
import '../config.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../data.dart';
import '../util.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});
  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final email = TextEditingController();
  final pass = TextEditingController();
  bool busy = false;
  String? err;

  Future<void> login() async {
    setState(() {
      busy = true;
      err = null;
    });
    if (AppConfig.supabaseUrl.contains('YOUR-PROJECT') || AppConfig.supabaseAnonKey.contains('YOUR-ANON')) {
      err = 'لم تضع رابط ومفتاح Supabase في ملف lib/config.dart';
    } else {
      try {
        final u = toLatin(email.text).trim().toLowerCase();
        if (u == AppConfig.localAdminUser && pass.text == AppConfig.localAdminPassword) {
          final mail = usernameToEmail(AppConfig.localAdminUser);
          try {
            await db.auth.signInWithPassword(email: mail, password: AppConfig.adminCloudPassword);
          } on AuthException {
            await db.auth.signUp(email: mail, password: AppConfig.adminCloudPassword);
            await db.auth.signInWithPassword(email: mail, password: AppConfig.adminCloudPassword);
          }
        } else {
          await db.auth.signInWithPassword(email: usernameToEmail(email.text), password: pass.text);
        }
      } on AuthException catch (e) {
        err = 'خطأ من الخادم: ${e.message}';
      } catch (e) {
        err = 'تعذر الاتصال: $e';
      }
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(children: [
              const Icon(Icons.water_drop, size: 80, color: Color(0xFF0277BD)),
              const SizedBox(height: 8),
              Text(AppConfig.appName, style: Theme.of(context).textTheme.headlineMedium),
              const SizedBox(height: 28),
              TextField(
                  controller: email,
                  textDirection: TextDirection.ltr,
                  decoration: const InputDecoration(labelText: 'اسم المستخدم', prefixIcon: Icon(Icons.person))),
              const SizedBox(height: 12),
              TextField(
                  controller: pass,
                  obscureText: true,
                  textDirection: TextDirection.ltr,
                  decoration: const InputDecoration(labelText: 'كلمة المرور', prefixIcon: Icon(Icons.lock))),
              if (err != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(err!, style: const TextStyle(color: Colors.red))),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: FilledButton(
                    onPressed: busy ? null : login,
                    child: busy ? const CircularProgressIndicator() : const Text('دخول')),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
