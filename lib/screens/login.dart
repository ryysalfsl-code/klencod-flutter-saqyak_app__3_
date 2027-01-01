
import 'package:flutter/material.dart';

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
  final _usernameController =
      TextEditingController(text: 'admin');

  final _passwordController = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  bool _isLoading = false;
  bool _obscurePassword = true;
  String? _errorMessage;

  // بيانات الدخول المحلية
  static const String _adminUsername = 'admin';
  static const String _adminPassword = 'raghi2020';

  Future<void> _signIn() async {
    if (_isLoading) return;

    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final username =
        toLatin(_usernameController.text).trim().toLowerCase();

    final password = _passwordController.text;

    try {
      // التحقق من بيانات المدير محلياً
      if (username != _adminUsername ||
          password != _adminPassword) {
        throw const FormatException(
          'اسم المستخدم أو كلمة المرور غير صحيحة.',
        );
      }

      // إيقاف أي اتصال إشعارات سابق
      await NotifService.instance.stopRealtime();

      // تعيين بيانات المدير داخل التطبيق
      Me.emp = <String, dynamic>{
        'id': 'local-admin',
        'name': 'مدير النظام',
        'email': 'admin@local',
        'permission': 'admin',
        'active': true,
        'job_title': 'مدير النظام',
      };

      if (!mounted) return;

      // فتح الصفحة الرئيسية ومنع الرجوع لشاشة الدخول
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(
          builder: (_) => const HomePage(),
        ),
        (route) => false,
      );
    } on FormatException catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = e.message;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = 'تعذر إتمام الدخول: $e';
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  InputDecoration _deco(
    String label, {
    required IconData icon,
    Widget? suffix,
  }) {
    return InputDecoration(
      labelText: label,
      prefixIcon: Icon(
        icon,
        color: SaqyakTheme.primaryDark,
      ),
      suffixIcon: suffix,
      filled: true,
      fillColor: SaqyakTheme.surfaceBg,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(
          color: SaqyakTheme.borderColor,
        ),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(
          color: SaqyakTheme.borderColor,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        body: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [
                SaqyakTheme.surfaceBg,
                Color(0xFFE1F5FE),
              ],
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ),
          ),
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: 420,
                ),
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
                                colors: [
                                  SaqyakTheme.primaryDark,
                                  SaqyakTheme.primary,
                                ],
                              ),
                              borderRadius:
                                  BorderRadius.circular(20),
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
                            'تسجيل دخول الإدارة',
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
                              'اسم المستخدم',
                              icon: Icons.person_outline,
                            ),
                            validator: (value) {
                              if (value == null ||
                                  value.trim().isEmpty) {
                                return 'أدخل اسم المستخدم';
                              }
                              return null;
                            },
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
                                onPressed: () {
                                  setState(() {
                                    _obscurePassword =
                                        !_obscurePassword;
                                  });
                                },
                              ),
                            ),
                            validator: (value) {
                              if (value == null || value.isEmpty) {
                                return 'أدخل كلمة المرور';
                              }
                              return null;
                            },
                          ),

                          if (_errorMessage != null) ...[
                            const SizedBox(height: 12),

                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFFEBEE),
                                borderRadius:
                                    BorderRadius.circular(10),
                                border: Border.all(
                                  color: const Color(0xFFEF9A9A),
                                ),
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
                              onPressed:
                                  _isLoading ? null : _signIn,
                              icon: _isLoading
                                  ? const SizedBox(
                                      width: 20,
                                      height: 20,
                                      child:
                                          CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Icon(Icons.login),
                              label: Text(
                                _isLoading
                                    ? 'جاري الدخول...'
                                    : 'دخول',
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
