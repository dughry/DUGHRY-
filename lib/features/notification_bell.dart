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
  Widget build(BuildContext context) => widget.child;
}
