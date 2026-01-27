import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'browse_teams_screen.dart';
import 'my_teams_screen.dart';
import 'create_team_screen.dart';
import 'notifications_screen.dart';
import 'profile_screen.dart';
import '../services/supabase_service.dart';
import '../services/auth_service.dart';
import '../widgets/notification_badge.dart';

class HomeScreen extends StatefulWidget {
  final int initialIndex;

  const HomeScreen({super.key, this.initialIndex = 0});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late int _currentIndex;
  late PageController _pageController;
  DateTime? _lastBackPressTime;

  final SupabaseService _supabaseService = SupabaseService();
  final AuthService _authService = AuthService();

  int _notificationCount = 0;
  Timer? _notificationTimer;

  late final List<Widget> _screens;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _pageController = PageController(initialPage: widget.initialIndex);

    // Initialize screens with callback for notifications
    _screens = [
      const BrowseTeamsScreen(),
      const MyTeamsScreen(),
      const CreateTeamScreen(),
      NotificationsScreen(
        onNotificationHandled: _checkNotifications,
      ),
      const ProfileScreen(),
    ];

    // Check notifications initially and periodically
    _checkNotifications();
    _notificationTimer = Timer.periodic(
      const Duration(seconds: 30),
          (timer) => _checkNotifications(),
    );

    // Set initial system UI overlay
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _updateSystemUIOverlay(_currentIndex);
    });
  }

  @override
  void dispose() {
    _pageController.dispose();
    _notificationTimer?.cancel();
    super.dispose();
  }

  Future<void> _checkNotifications() async {
    final userId = _authService.currentUser?.id;
    if (userId != null) {
      final teamReqs = await _supabaseService.getMyTeamRequests(userId);
      if (mounted) {
        setState(() {
          _notificationCount = teamReqs.length;
        });
      }
    }
  }

  void _updateSystemUIOverlay(int index) {
    // All screens have gradient headers, so use light status bar icons
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
      ),
    );
  }

  void _onTabTapped(int index) {
    setState(() {
      _currentIndex = index;
    });
    _pageController.animateToPage(
      index,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOut,
    );
    _updateSystemUIOverlay(index);

    // Refresh notifications when going to notification screen
    if (index == 3) {
      _checkNotifications();
    }
  }

  Future<bool> _onWillPop() async {
    if (_currentIndex != 0) {
      setState(() {
        _currentIndex = 0;
      });
      _pageController.animateToPage(
        0,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
      return false;
    }

    final now = DateTime.now();
    if (_lastBackPressTime == null ||
        now.difference(_lastBackPressTime!) > const Duration(seconds: 2)) {
      _lastBackPressTime = now;

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Press back again to exit'),
            duration: const Duration(seconds: 2),
            behavior: SnackBarBehavior.floating,
            backgroundColor: const Color(0xFF6366F1),
          ),
        );
      }
      return false;
    }

    return true;
  }

  @override
  Widget build(BuildContext context) {
    return WillPopScope(
      onWillPop: _onWillPop,
      child: Scaffold(
        body: PageView(
          controller: _pageController,
          onPageChanged: (index) {
            setState(() {
              _currentIndex = index;
            });
            _updateSystemUIOverlay(index);
          },
          children: _screens,
        ),
        bottomNavigationBar: Container(
          decoration: BoxDecoration(
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(30),
              topRight: Radius.circular(30),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.15),
                blurRadius: 20,
                spreadRadius: 0,
                offset: const Offset(0, -5),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(30),
              topRight: Radius.circular(30),
            ),
            child: BottomNavigationBar(
              currentIndex: _currentIndex,
              onTap: _onTabTapped,
              type: BottomNavigationBarType.fixed,
              backgroundColor: Colors.white,
              selectedItemColor: const Color(0xFF6366F1),
              unselectedItemColor: Colors.grey.shade600,
              selectedFontSize: 12,
              unselectedFontSize: 11,
              iconSize: 26,
              showUnselectedLabels: true,
              elevation: 0,
              selectedLabelStyle: const TextStyle(
                fontWeight: FontWeight.w600,
                letterSpacing: 0.5,
              ),
              unselectedLabelStyle: const TextStyle(
                fontWeight: FontWeight.w500,
              ),
              items: [
                const BottomNavigationBarItem(
                  icon: Padding(
                    padding: EdgeInsets.only(bottom: 4),
                    child: Icon(Icons.search_rounded),
                  ),
                  activeIcon: Padding(
                    padding: EdgeInsets.only(bottom: 4),
                    child: Icon(Icons.search_rounded),
                  ),
                  label: 'Find Teams',
                ),
                const BottomNavigationBarItem(
                  icon: Padding(
                    padding: EdgeInsets.only(bottom: 4),
                    child: Icon(Icons.groups_outlined),
                  ),
                  activeIcon: Padding(
                    padding: EdgeInsets.only(bottom: 4),
                    child: Icon(Icons.groups),
                  ),
                  label: 'My Teams',
                ),
                const BottomNavigationBarItem(
                  icon: Padding(
                    padding: EdgeInsets.only(bottom: 4),
                    child: Icon(Icons.add_circle_outline),
                  ),
                  activeIcon: Padding(
                    padding: EdgeInsets.only(bottom: 4),
                    child: Icon(Icons.add_circle),
                  ),
                  label: 'Create',
                ),
                BottomNavigationBarItem(
                  icon: Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: NotificationBadge(
                      count: _notificationCount,
                      showBadge: true,
                      child: const Icon(Icons.notifications_outlined),
                    ),
                  ),
                  activeIcon: Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: NotificationBadge(
                      count: _notificationCount,
                      showBadge: true,
                      child: const Icon(Icons.notifications),
                    ),
                  ),
                  label: 'Notifications',
                ),
                const BottomNavigationBarItem(
                  icon: Padding(
                    padding: EdgeInsets.only(bottom: 4),
                    child: Icon(Icons.person_outline),
                  ),
                  activeIcon: Padding(
                    padding: EdgeInsets.only(bottom: 4),
                    child: Icon(Icons.person),
                  ),
                  label: 'Profile',
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
