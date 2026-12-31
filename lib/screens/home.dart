import 'dart:async';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../config.dart';
import '../data.dart';
import '../services/notif_service.dart';
import '../ui/report_theme.dart';
import '../util.dart';
import 'customers.dart';
import 'employees.dart';
import 'invoice_new.dart';
import 'invoices.dart';
import 'notifications.dart';
import 'statement.dart';
import 'zones.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  RealtimeChannel? ch;
  Timer? _bannerTimer;
  int unread = 0;

  @override
  void initState() {
    super.initState();
    loadUnread();
    unawaited(NotifService.instance.startRealtimeForEmployee(Me.id));
    ch = db
        .channel('notif-${Me.id}')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'notifications',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'employee_id',
            value: Me.id,
          ),
          callback: (p) {
            final r = p.newRecord;
            final title = (r['title'] ?? 'إشعار جديد').toString();
            final body = (r['body'] ?? '').toString();
            showBanner(title, body);
            loadUnread();
          },
        )
        .subscribe();
  }

  @override
  void dispose() {
    _bannerTimer?.cancel();
    if (ch != null) db.removeChannel(ch!);
    super.dispose();
  }

  void showBanner(String title, String body) {
    final m = messengerKey.currentState;
    if (m == null) return;
    _bannerTimer?.cancel();
    m.clearMaterialBanners();
    m.showMaterialBanner(
      MaterialBanner(
        backgroundColor: const Color(0xFFE1F5FE),
        leading: const Icon(Icons.notifications_active, color: SaqyakTheme.primaryDark),
        content: Directionality(
          textDirection: TextDirection.rtl,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  color: SaqyakTheme.textPrimary,
                ),
              ),
              Text(
                body,
                style: const TextStyle(color: SaqyakTheme.textPrimary, fontSize: 12.5),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => m.hideCurrentMaterialBanner(),
            child: const Text('إغلاق'),
          ),
        ],
      ),
    );
    _bannerTimer = Timer(const Duration(seconds: 9), () {
      if (mounted) messengerKey.currentState?.hideCurrentMaterialBanner();
    });
  }

  Future<void> loadUnread() async {
    try {
      final r = await fetch(
        'notifications',
        select: 'id',
        eq: {'employee_id': Me.id, 'read': false},
      );
      if (mounted) setState(() => unread = r.length);
    } catch (_) {}
  }

  Future<void> go(Widget w) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => w));
    await loadUnread();
  }

  @override
  Widget build(BuildContext context) {
    final emp = Me.emp;
    final empName = (emp?['name'] ?? 'مستخدم').toString();
    final empPhone = emp?['phone']?.toString();

    final tiles = <Widget>[
      if (Me.canWrite)
        _Tile(
          Icons.receipt_long_outlined,
          'قراءة وفاتورة جديدة',
          () => go(const InvoiceNewPage()),
        ),
      _Tile(
        Icons.people_outline,
        'العملاء',
        () => go(const CustomersPage()),
      ),
      _Tile(
        Icons.description_outlined,
        'الفواتير',
        () => go(const InvoicesPage()),
      ),
      if (Me.isAdmin)
        _Tile(
          Icons.map_outlined,
          'المناطق والتسعير',
          () => go(const ZonesPage()),
        ),
      if (Me.isAdmin)
        _Tile(
          Icons.badge_outlined,
          'الموظفون',
          () => go(const EmployeesPage()),
        ),
      _Tile(
        Icons.account_balance_wallet_outlined,
        'كشف حسابي',
        () => go(
          StatementPage(
            isCustomer: false,
            id: Me.id,
            name: empName,
            phone: empPhone,
          ),
        ),
      ),
    ];

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: const Text(AppConfig.appName),
          actions: [
            IconButton(
              tooltip: 'الإشعارات',
              onPressed: () => go(const NotificationsPage()),
              icon: Badge(
                isLabelVisible: unread > 0,
                label: Text('$unread'),
                child: const Icon(Icons.notifications_outlined),
              ),
            ),
            IconButton(
              tooltip: 'خروج',
              onPressed: () async {
                await NotifService.instance.stopRealtime();
                await db.auth.signOut();
                Me.emp = null;
              },
              icon: const Icon(Icons.logout),
            ),
          ],
        ),
        body: RefreshIndicator(
          onRefresh: loadUnread,
          child: ListView(
            padding: const EdgeInsets.all(14),
            children: [
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  gradient: const LinearGradient(
                    colors: [SaqyakTheme.primaryDark, SaqyakTheme.primary],
                    begin: Alignment.topRight,
                    end: Alignment.bottomLeft,
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(Icons.water_drop, color: Colors.white, size: 32),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'مرحباً $empName',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            'الصلاحية: ${permLabels[Me.perm] ?? Me.perm}',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.86),
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 1.25,
                children: tiles,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _Tile(this.icon, this.label, this.onTap);

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFE1F5FE),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, size: 30, color: SaqyakTheme.primaryDark),
              ),
              const SizedBox(height: 10),
              Text(
                label,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  color: SaqyakTheme.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
