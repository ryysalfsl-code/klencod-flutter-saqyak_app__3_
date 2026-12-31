import 'dart:async';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../config.dart';

class NotifService {
  NotifService._();
  static final NotifService instance = NotifService._();

  final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();
  RealtimeChannel? _channel;
  String? _activeEmpId;
  bool _initialized = false;

  static const AndroidNotificationChannel _channelSpec = AndroidNotificationChannel(
    'saqyak_alerts',
    'تنبيهات سقياك لدارك',
    description: 'إشعارات الفواتير والدفعات والعمولات',
    importance: Importance.high,
  );

  Future<void> init() async {
    if (_initialized) return;
    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const initSettings = InitializationSettings(android: androidInit);
    await _plugin.initialize(settings: initSettings);

    final androidImpl = _plugin
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    await androidImpl?.createNotificationChannel(_channelSpec);
    await androidImpl?.requestNotificationsPermission();
    _initialized = true;
  }

  Future<void> showLocal({required String title, required String body}) async {
    await init();
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        'saqyak_alerts',
        'تنبيهات سقياك لدارك',
        channelDescription: 'إشعارات الفواتير والدفعات والعمولات',
        importance: Importance.high,
        priority: Priority.high,
      ),
    );
    final id = DateTime.now().millisecondsSinceEpoch.remainder(100000);
    await _plugin.show(
      id: id,
      title: title,
      body: body,
      notificationDetails: details,
    );
  }

  Future<void> startRealtimeForEmployee(String employeeId) async {
    if (employeeId.isEmpty) return;
    if (_activeEmpId == employeeId && _channel != null) return;

    await stopRealtime();
    await init();

    _activeEmpId = employeeId;
    final client = Supabase.instance.client;
    _channel = client
        .channel('sys-notif-$employeeId')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'notifications',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'employee_id',
            value: employeeId,
          ),
          callback: (payload) {
            final row = payload.newRecord;
            final title = (row['title'] ?? AppConfig.appName).toString();
            final body = (row['body'] ?? '').toString();
            unawaited(showLocal(title: title, body: body));
          },
        )
        .subscribe();
  }

  Future<void> stopRealtime() async {
    _activeEmpId = null;
    if (_channel != null) {
      await Supabase.instance.client.removeChannel(_channel!);
      _channel = null;
    }
  }
}
