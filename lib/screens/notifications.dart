import 'package:flutter/material.dart';
import '../data.dart';
import '../util.dart';

class NotificationsPage extends StatefulWidget {
  const NotificationsPage({super.key});
  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  List<Rec>? items;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    final r = await fetch('notifications',
        eq: {'employee_id': Me.id}, orderBy: 'created_at', asc: false, limit: 100);
    if (mounted) setState(() => items = r);
    await db.from('notifications').update({'read': true}).eq('employee_id', Me.id).eq('read', false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('الإشعارات')),
      body: items == null
          ? const Center(child: CircularProgressIndicator())
          : items!.isEmpty
              ? const Center(child: Text('لا توجد إشعارات'))
              : ListView.separated(
                  itemCount: items!.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (_, i) {
                    final x = items![i];
                    return ListTile(
                      leading: Icon(Icons.notifications, color: x['read'] == true ? Colors.grey : const Color(0xFF0277BD)),
                      title: Text('${x['title']}'),
                      subtitle: Text('${x['body']}\n${dt(x['created_at'])}'),
                      isThreeLine: true,
                    );
                  },
                ),
    );
  }
}
