part of dughry;

/// Adds an in-app notification bell over the existing dashboard without
/// changing the dashboard tabs, navigation, or page content.
class DughryNotificationDashboard extends StatefulWidget {
  final Widget child;

  const DughryNotificationDashboard({super.key, required this.child});

  @override
  State<DughryNotificationDashboard> createState() =>
      _DughryNotificationDashboardState();
}

class _DughryNotificationDashboardState
    extends State<DughryNotificationDashboard> {
  StreamSubscription<AuthState>? _customerAuthSubscription;
  StreamSubscription<AuthState>? _adminAuthSubscription;

  @override
  void initState() {
    super.initState();
    _startInbox();
    _customerAuthSubscription =
        dughrySupabase.auth.onAuthStateChange.listen((_) => _startInbox());
    _adminAuthSubscription =
        dughryAdminSupabase.auth.onAuthStateChange.listen((_) => _startInbox());
  }

  void _startInbox() {
    unawaited(DughryNotificationStore.startRealtime());
  }

  @override
  void dispose() {
    _customerAuthSubscription?.cancel();
    _adminAuthSubscription?.cancel();
    unawaited(DughryNotificationStore.stopRealtime());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        Positioned(
          top: MediaQuery.of(context).padding.top + 4,
          left: 56,
          child: ValueListenableBuilder<List<DughryNotificationRecord>>(
            valueListenable: DughryNotificationStore.items,
            builder: (context, notifications, _) {
              final signedIn = dughryActiveAuthSupabase.auth.currentUser != null;
              if (!signedIn) return const SizedBox.shrink();
              final unread = notifications.where((item) => !item.isRead).length;
              return Material(
                color: Colors.transparent,
                child: IconButton(
                  tooltip: 'إشعارات دوجري',
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const DughryNotificationsScreen(),
                      ),
                    );
                  },
                  icon: Badge(
                    isLabelVisible: unread > 0,
                    label: Text(unread > 99 ? '99+' : '$unread'),
                    backgroundColor: DughryColors.goldBright,
                    textColor: DughryColors.royalNavyDeep,
                    child: const Icon(
                      Icons.notifications_active_rounded,
                      color: DughryColors.goldBright,
                      size: 25,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
