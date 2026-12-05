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
  static bool _pushInitialized = false;
  static StreamSubscription<String>? _tokenRefreshSubscription;

  static Future<void> initializePush() async {
    if (_pushInitialized) return;
    final messaging = FirebaseMessaging.instance;
    await messaging.requestPermission(alert: true, badge: true, sound: true);
    await messaging.setAutoInitEnabled(true);
    Future<void> saveToken([String? suppliedToken]) async {
      final user = dughryActiveAuthSupabase.auth.currentUser;
      if (user == null) return;
      final token = suppliedToken ?? await messaging.getToken();
      if (token == null || token.isEmpty) return;
      await dughryActiveAuthSupabase.from('fcm_device_tokens').upsert({
        'user_id': user.id,
        'fcm_token': token,
        'platform': 'android',
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }, onConflict: 'fcm_token');
    }
    try { await saveToken(); } catch (_) { /* Register after sign-in. */ }
    _tokenRefreshSubscription = messaging.onTokenRefresh.listen((token) async {
      try { await saveToken(token); } catch (_) { }
    });
    dughrySupabase.auth.onAuthStateChange.listen((_) async {
      try { await saveToken(); } catch (_) { }
    });
    dughryAdminSupabase.auth.onAuthStateChange.listen((_) async {
      try { await saveToken(); } catch (_) { }
    });
    FirebaseMessaging.onMessage.listen((message) {
      unawaited(refresh());
    });
    _pushInitialized = true;
  }

  static int get unreadCount => items.value.where((item) => !item.isRead).length;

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
    if (user == null) return;
    await stopRealtime();
    final userId = user.id;
    _channelClient = client;
    _channel = client
        .channel('dughry-admin-inbox-$userId')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'in_app_notifications',
          callback: (_) => unawaited(refresh()),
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
      if (mounted) setState(() { _loading = false; _error = null; });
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
