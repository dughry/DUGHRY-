part of dughry;

class DughryNotificationRecord {
  final int id;
  final String title;
  final String body;
  final String eventType;
  final String? entityTable;
  final String? entityId;
  final bool isRead;
  final DateTime createdAt;

  const DughryNotificationRecord({
    required this.id,
    required this.title,
    required this.body,
    required this.eventType,
    required this.isRead,
    required this.createdAt,
    this.entityTable,
    this.entityId,
  });

  factory DughryNotificationRecord.fromJson(Map<String, dynamic> row) {
    return DughryNotificationRecord(
      id: (row['id'] as num).toInt(),
      title: row['title'] as String? ?? 'إشعار جديد',
      body: row['body'] as String? ?? '',
      eventType: row['event_type'] as String? ?? '',
      entityTable: row['entity_table'] as String?,
      entityId: row['entity_id'] as String?,
      isRead: row['is_read'] as bool? ?? false,
      createdAt: DateTime.tryParse(row['created_at'] as String? ?? '') ?? DateTime.now(),
    );
  }
}

class DughryNotificationStore {
  static final ValueNotifier<List<DughryNotificationRecord>> items =
      ValueNotifier<List<DughryNotificationRecord>>([]);
  static RealtimeChannel? _channel;
  static SupabaseClient? _channelClient;
  static final FlutterLocalNotificationsPlugin _localAlerts =
      FlutterLocalNotificationsPlugin();
  static Future<void>? _localAlertsInitialization;

  static int get unreadCount => items.value.where((item) => !item.isRead).length;

  static bool soundEnabled = true;
  static bool vibrationEnabled = true;

  static Future<void> initializeLocalAlerts() {
    return _localAlertsInitialization ??= _initializeLocalAlerts();
  }

  static Future<void> _initializeLocalAlerts() async {
    await _localAlerts.initialize(
      const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      ),
    );
    await _localAlerts
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.requestNotificationsPermission();
  }

  static Future<void> _showLocalAlert(DughryNotificationRecord item) async {
    if (!soundEnabled && !vibrationEnabled) return;
    final channelId =
        'dughry_alert_s${soundEnabled ? 1 : 0}_v${vibrationEnabled ? 1 : 0}_v1';
    await _localAlerts.show(
      item.id,
      item.title,
      item.body,
      NotificationDetails(
        android: AndroidNotificationDetails(
          channelId,
          'إشعارات دوجري',
          channelDescription: 'تنبيهات طلبات وخدمات دوجري',
          importance: Importance.max,
          priority: Priority.high,
          playSound: soundEnabled,
          enableVibration: vibrationEnabled,
          vibrationPattern: vibrationEnabled
              ? Int64List.fromList([0, 450, 250, 450])
              : null,
          onlyAlertOnce: true,
          category: AndroidNotificationCategory.message,
        ),
      ),
    );
  }

  static Future<void> restorePreferences() async {
    final prefs = await SharedPreferences.getInstance();
    soundEnabled = prefs.getBool('dughry_notification_sound_enabled') ?? true;
    vibrationEnabled = prefs.getBool('dughry_notification_vibration_enabled') ?? true;
  }

  static Future<void> setSoundEnabled(bool enabled) async {
    soundEnabled = enabled;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('dughry_notification_sound_enabled', enabled);
  }

  static Future<void> setVibrationEnabled(bool enabled) async {
    vibrationEnabled = enabled;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('dughry_notification_vibration_enabled', enabled);
  }

  static Future<void> refresh() async {
    final user = dughryActiveAuthSupabase.auth.currentUser;
    final isAdmin = DughryPortalStore.isAdminAuthenticated;
    if (user == null) {
      items.value = [];
      return;
    }
    var query = dughryActiveAuthSupabase
        .from('in_app_notifications')
        .select('id,title,body,event_type,entity_table,entity_id,is_read,created_at');
    query = isAdmin
        ? query.eq('audience', 'admin')
        : query.eq('audience', 'user').eq('recipient_user_id', user.id);
    final rows = await query
        .order('created_at', ascending: false)
        .limit(100);
    items.value = (rows as List)
        .map((row) => DughryNotificationRecord.fromJson(
              Map<String, dynamic>.from(row as Map),
            ))
        .toList();
  }

  static Future<void> startRealtime() async {
    final client = dughryActiveAuthSupabase;
    final user = client.auth.currentUser;
    if (user == null) {
      await stopRealtime();
      return;
    }
    await restorePreferences();
    await initializeLocalAlerts();
    await stopRealtime();
    final userId = user.id;
    _channelClient = client;
    _channel = client
        .channel('dughry-admin-inbox-$userId')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'in_app_notifications',
          callback: (payload) {
            try {
              final row = Map<String, dynamic>.from(payload.newRecord);
              final item = DughryNotificationRecord.fromJson(row);
              unawaited(_showLocalAlert(item));
            } catch (_) {
              // A malformed realtime payload must not interrupt inbox refresh.
            }
            unawaited(refresh());
          },
        )
        .subscribe();
    await refresh();
  }

  static Future<void> stopRealtime() async {
    final channel = _channel;
    final client = _channelClient;
    _channel = null;
    _channelClient = null;
    if (channel != null && client != null) {
      await client.removeChannel(channel);
    }
    items.value = [];
  }

  static Future<void> markRead(int id) async {
    final user = dughryActiveAuthSupabase.auth.currentUser;
    if (user == null) {
      throw StateError('سجل الدخول لعرض الإشعارات.');
    }
    var update = dughryActiveAuthSupabase
        .from('in_app_notifications')
        .update({'is_read': true})
        .eq('id', id);
    update = DughryPortalStore.isAdminAuthenticated
        ? update.eq('audience', 'admin')
        : update.eq('audience', 'user').eq('recipient_user_id', user.id);
    await update;
    await refresh();
  }
}

class DughryNotificationsScreen extends StatefulWidget {
  const DughryNotificationsScreen({super.key});

  @override
  State<DughryNotificationsScreen> createState() =>
      _DughryNotificationsScreenState();
}

class _DughryNotificationsScreenState extends State<DughryNotificationsScreen> {
  bool _loading = true;
  String? _error;
  bool _soundEnabled = true;
  bool _vibrationEnabled = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      if (dughrySupabase.auth.currentUser != null || dughryAdminSupabase.auth.currentUser != null) {
        await DughryNotificationStore.startRealtime();
      } else {
        await DughryNotificationStore.stopRealtime();
      }
      if (mounted) setState(() {
        _loading = false;
        _error = null;
        _soundEnabled = DughryNotificationStore.soundEnabled;
        _vibrationEnabled = DughryNotificationStore.vibrationEnabled;
      });
    } catch (_) {
      if (mounted) setState(() {
        _loading = false;
        _error = 'تعذر تحميل الإشعارات من الخادم. تحقق من اتصالك وصلاحية حساب الإدارة.';
      });
    }
  }

  String _dateLabel(DateTime value) {
    final local = value.toLocal();
    final date = '${local.year}/${local.month.toString().padLeft(2, '0')}/${local.day.toString().padLeft(2, '0')}';
    final time = '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
    return '$date - $time';
  }

  @override
  Widget build(BuildContext context) {
    final isSignedIn = dughrySupabase.auth.currentUser != null || dughryAdminSupabase.auth.currentUser != null;
    return Scaffold(
      appBar: AppBar(
        title: const Text('إشعارات دوجري'),
        backgroundColor: DughryColors.royalNavyDeep,
        actions: [
          PopupMenuButton<String>(
            tooltip: 'إعدادات الإشعارات',
            icon: const Icon(Icons.tune_rounded),
            onSelected: (value) async {
              if (value == 'sound') {
                final next = !_soundEnabled;
                await DughryNotificationStore.setSoundEnabled(next);
                if (mounted) setState(() => _soundEnabled = next);
              } else if (value == 'vibration') {
                final next = !_vibrationEnabled;
                await DughryNotificationStore.setVibrationEnabled(next);
                if (mounted) setState(() => _vibrationEnabled = next);
              }
            },
            itemBuilder: (_) => [
              CheckedPopupMenuItem<String>(
                value: 'sound',
                checked: _soundEnabled,
                child: const Text('صوت الإشعارات'),
              ),
              CheckedPopupMenuItem<String>(
                value: 'vibration',
                checked: _vibrationEnabled,
                child: const Text('اهتزاز الهاتف'),
              ),
            ],
          ),
          IconButton(
            tooltip: 'تحديث',
            onPressed: _load,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: !_loading && !isSignedIn
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'سجّل الدخول بحسابك لعرض إشعاراتك المحفوظة على الخادم.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: DughryColors.textLight, height: 1.7),
                ),
              ),
            )
          : _loading
              ? const Center(child: CircularProgressIndicator())
              : _error != null
                  ? Center(child: Text(_error!, textAlign: TextAlign.center))
                  : ValueListenableBuilder<List<DughryNotificationRecord>>(
                      valueListenable: DughryNotificationStore.items,
                      builder: (context, notifications, _) {
                        if (notifications.isEmpty) {
                          return const Center(
                            child: Text(
                              'لا توجد إشعارات حتى الآن',
                              style: TextStyle(color: DughryColors.textSecondary),
                            ),
                          );
                        }
                        return RefreshIndicator(
                          onRefresh: _load,
                          child: ListView.separated(
                            padding: const EdgeInsets.all(14),
                            itemCount: notifications.length,
                            separatorBuilder: (_, __) => const SizedBox(height: 8),
                            itemBuilder: (context, index) {
                              final item = notifications[index];
                              return Card(
                                color: DughryColors.royalNavyCard,
                                child: ListTile(
                                  leading: Icon(
                                    item.isRead
                                        ? Icons.notifications_none_rounded
                                        : Icons.notifications_active_rounded,
                                    color: item.isRead
                                        ? DughryColors.textSecondary
                                        : DughryColors.goldBright,
                                  ),
                                  title: Text(
                                    item.title,
                                    style: TextStyle(
                                      color: DughryColors.silverBright,
                                      fontWeight: item.isRead ? FontWeight.w500 : FontWeight.w900,
                                    ),
                                  ),
                                  subtitle: Padding(
                                    padding: const EdgeInsets.only(top: 6),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(item.body),
                                        const SizedBox(height: 5),
                                        Text(
                                          _dateLabel(item.createdAt),
                                          style: const TextStyle(
                                            color: DughryColors.textSecondary,
                                            fontSize: 11,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  trailing: item.isRead
                                      ? null
                                      : const Icon(Icons.circle, size: 9, color: DughryColors.goldBright),
                                  onTap: item.isRead
                                      ? null
                                      : () async {
                                          try {
                                            await DughryNotificationStore.markRead(item.id);
                                          } catch (error) {
                                            if (mounted) {
                                              ScaffoldMessenger.of(context).showSnackBar(
                                                SnackBar(content: Text('تعذر تحديث الإشعار: $error')),
                                              );
                                            }
                                          }
                                        },
                                ),
                              );
                            },
                          ),
                        );
                      },
                    ),
    );
  }
}
