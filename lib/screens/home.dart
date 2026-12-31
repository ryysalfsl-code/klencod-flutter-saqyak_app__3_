import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../config.dart';
import '../data.dart';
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
  int unread = 0;

  @override
  void initState() {
    super.initState();
    loadUnread();
    ch = db
        .channel('notif-${Me.id}')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'notifications',
          filter: PostgresChangeFilter(type: PostgresChangeFilterType.eq, column: 'employee_id', value: Me.id),
          callback: (p) {
            final r = p.newRecord;
            showBanner('${r['title']}', '${r['body']}');
            loadUnread();
          },
        )
        .subscribe();
  }

  @override
  void dispose() {
    if (ch != null) db.removeChannel(ch!);
    super.dispose();
  }

  void showBanner(String title, String body) {
    final m = messengerKey.currentState;
    if (m == null) return;
    m.clearMaterialBanners();
    m.showMaterialBanner(MaterialBanner(
      backgroundColor: const Color(0xFFE1F5FE),
      leading: const Icon(Icons.notifications_active, color: Color(0xFF0277BD)),
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
          Text(body),
        ],
      ),
      actions: [TextButton(onPressed: () => m.hideCurrentMaterialBanner(), child: const Text('إغلاق'))],
    ));
    Future.delayed(const Duration(seconds: 9), () => m.hideCurrentMaterialBanner());
  }

  Future<void> loadUnread() async {
    try {
      final r = await fetch('notifications', select: 'id', eq: {'employee_id': Me.id, 'read': false});
      if (mounted) setState(() => unread = r.length);
    } catch (_) {}
  }

  void go(Widget w) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => w));
    loadUnread();
  }

  @override
  Widget build(BuildContext context) {
    final tiles = <Widget>[
      if (Me.canWrite) _Tile(Icons.receipt_long, 'قراءة وفاتورة جديدة', () => go(const InvoiceNewPage())),
      _Tile(Icons.people, 'العملاء', () => go(const CustomersPage())),
      _Tile(Icons.description, 'الفواتير', () => go(const InvoicesPage())),
      if (Me.isAdmin) _Tile(Icons.map, 'المناطق والتسعير', () => go(const ZonesPage())),
      if (Me.isAdmin) _Tile(Icons.badge, 'الموظفون', () => go(const EmployeesPage())),
      _Tile(Icons.account_balance_wallet, 'كشف حسابي',
          () => go(StatementPage(isCustomer: false, id: Me.id, name: '${Me.emp!['name']}', phone: Me.emp!['phone']))),
    ];
    return Scaffold(
      appBar: AppBar(
        title: const Text(AppConfig.appName),
        actions: [
          IconButton(
            onPressed: () => go(const NotificationsPage()),
            icon: Badge(isLabelVisible: unread > 0, label: Text('$unread'), child: const Icon(Icons.notifications)),
          ),
          IconButton(
            tooltip: 'خروج',
            onPressed: () async {
              await db.auth.signOut();
              Me.emp = null;
            },
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: const LinearGradient(colors: [Color(0xFF0277BD), Color(0xFF26C6DA)]),
          ),
          child: Row(children: [
            const Icon(Icons.water_drop, color: Colors.white, size: 40),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('مرحباً ${Me.emp!['name']}',
                    style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
                Text('الصلاحية: ${permLabels[Me.perm]}', style: const TextStyle(color: Colors.white70)),
              ]),
            ),
          ]),
        ),
        const SizedBox(height: 16),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 1.25,
          children: tiles,
        ),
      ]),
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
      elevation: 1,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(icon, size: 38, color: const Color(0xFF0277BD)),
          const SizedBox(height: 8),
          Text(label, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w600)),
        ]),
      ),
    );
  }
}
