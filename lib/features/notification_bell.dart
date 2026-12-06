part of dughry;

/// Adds an in-app notification bell over the existing dashboard without
/// changing the dashboard tabs, navigation, or page content.
class DughryNotificationDashboard extends StatelessWidget {
  final Widget child;

  const DughryNotificationDashboard({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        child,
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
