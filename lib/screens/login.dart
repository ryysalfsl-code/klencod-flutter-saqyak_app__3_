import 'dart:async';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../config.dart';
import '../data.dart';
import '../services/notif_service.dart';
import '../ui/report_theme.dart';
import '../util.dart';
import 'home.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _usernameController = TextEditingController(text: 'admin');
  final _passwordController = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  bool _isLoading = false;
  bool _obscurePassword = true;
  String? _errorMessage;

  String _resolveEmail(String input) {
    final trimmed = toLatin(input).trim().toLowerCase();
    if (trimmed.contains('@')) {
      return trimmed;
    }
    return usernameToEmail(trimmed);
  }

  Future<void> _signIn() async {
    if (_isLoading) return;
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final email = _resolveEmail(_usernameController.text);
    final password = _passwordController.text;

    try {
      final supabase = Supabase.instance.client;

      // تسجيل الدخول فقط — بدون signUp أو resend أو resetPassword
      final authResponse = await supabase.auth.signInWithPassword(
        email: email,
        password: password,
      );

      if (authResponse.session == null) {
        throw const AuthException('تعذر إنشاء جلسة الدخول.');
      }

      // التحقق من وجود الموظف وتفعيله في جدول employees
      final employee = await supabase
          .from('employees')
          .select('id, name, phone, email, job_title, permission, active')
          .ilike('email', email)
          .eq('active', true)
          .maybeSingle();

      if (employee == null) {
        await NotifService.instance.stopRealtime();
        await supabase.auth.signOut();
        Me.emp = null;
        throw const AuthException(
          'تم الدخول في Auth لكن الحساب غير مفعّل أو غير موجود في جدول employees.',
        );
      }

      // مزامنة بيانات الموظف الحالية لتفادي رجوع Gate إلى شاشة الدخول
      final empMap = Map<String, dynamic>.from(employee);
      Me.emp = empMap;
      final empId = empMap['id']?.toString();
      if (empId != null && empId.isNotEmpty) {
        unawaited(NotifService.instance.startRealtimeForEmployee(empId));
      }

      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const HomePage()),
      );
    } on AuthException catch (e) {
      final msg = e.message.toLowerCase().contains('rate limit')
          ? 'تم تجاوز حد طلبات البريد مؤقتًا. تأكد من تفعيل Auto Confirm للمستخدم في Supabase.'
          : 'خطأ في الدخول: ${e.message}';
      if (mounted) setState(() => _errorMessage = msg);
    } on PostgrestException catch (e) {
      if (mounted) {
        setState(() => _errorMessage = 'خطأ في التحقق من الصلاحيات: ${e.message}');
      }
    } catch (e) {
      if (mounted) {
        setState(() => _errorMessage = 'تعذر إتمام الدخول: $e');
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  InputDecoration _deco(String label, {required IconData icon, Widget? suffix}) =>
      InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, color: SaqyakTheme.primaryDark),
        suffixIcon: suffix,
        filled: true,
        fillColor: SaqyakTheme.surfaceBg,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: SaqyakTheme.borderColor),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: SaqyakTheme.borderColor),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        body: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [SaqyakTheme.surfaceBg, Color(0xFFE1F5FE)],
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ),
          ),
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(22),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 72,
                            height: 72,
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [SaqyakTheme.primaryDark, SaqyakTheme.primary],
                                begin: Alignment.topRight,
                                end: Alignment.bottomLeft,
                              ),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: const Icon(
                              Icons.water_drop,
                              size: 38,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 14),
                          const Text(
                            AppConfig.appName,
                            style: TextStyle(
                              fontSize: 23,
                              fontWeight: FontWeight.w800,
                              color: SaqyakTheme.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'تسجيل دخول الموظفين والإدارة',
                            style: TextStyle(
                              fontSize: 13,
                              color: SaqyakTheme.textMuted,
                            ),
                          ),
                          const SizedBox(height: 24),
                          TextFormField(
                            controller: _usernameController,
                            textDirection: TextDirection.ltr,
                            textInputAction: TextInputAction.next,
                            decoration: _deco(
                              'اسم المستخدم أو البريد',
                              icon: Icons.person_outline,
                            ),
                            validator: (v) => (v == null || v.trim().isEmpty)
                                ? 'أدخل اسم المستخدم'
                                : null,
                          ),
                          const SizedBox(height: 14),
                          TextFormField(
                            controller: _passwordController,
                            obscureText: _obscurePassword,
                            textDirection: TextDirection.ltr,
                            textInputAction: TextInputAction.done,
                            onFieldSubmitted: (_) => _signIn(),
                            decoration: _deco(
                              'كلمة المرور',
                              icon: Icons.lock_outline,
                              suffix: IconButton(
                                icon: Icon(
                                  _obscurePassword
                                      ? Icons.visibility_outlined
                                      : Icons.visibility_off_outlined,
                                  color: SaqyakTheme.textMuted,
                                ),
                                onPressed: () => setState(
                                  () => _obscurePassword = !_obscurePassword,
                                ),
                              ),
                            ),
                            validator: (v) =>
                                (v == null || v.isEmpty) ? 'أدخل كلمة المرور' : null,
                          ),
                          if (_errorMessage != null) ...[
                            const SizedBox(height: 12),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFFEBEE),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: const Color(0xFFEF9A9A)),
                              ),
                              child: Text(
                                _errorMessage!,
                                style: const TextStyle(
                                  color: Color(0xFFC62828),
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                ),
                                textAlign: TextAlign.center,
                              ),
                            ),
                          ],
                          const SizedBox(height: 20),
                          SizedBox(
                            width: double.infinity,
                            height: 50,
                            child: FilledButton.icon(
                              onPressed: _isLoading ? null : _signIn,
                              icon: _isLoading
                                  ? const SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Icon(Icons.login),
                              label: Text(
                                _isLoading ? 'جاري الدخول...' : 'دخول',
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
