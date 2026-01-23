import 'package:flutter/material.dart';
import '../services/supabase_service.dart';
import '../services/auth_service.dart';
import 'browse_teams_screen.dart';
import 'my_teams_screen.dart';
import 'create_team_screen.dart';
import 'notifications_screen.dart';
import 'profile_screen.dart';

class MainNavigationScreen extends StatefulWidget {
  const MainNavigationScreen({super.key});

  @override
  State<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

class _MainNavigationScreenState extends State<MainNavigationScreen> {
  final SupabaseService _supabaseService = SupabaseService();
  final AuthService _authService = AuthService();

  int _currentIndex = 0;
  int _pendingCount = 0;

  final List<Widget> _screens = [
    const BrowseTeamsScreen(),
    const MyTeamsScreen(),
    const CreateTeamScreen(),
    const NotificationsScreen(),
    const ProfileScreen(),
  ];

  @override
  void initState() {
    super.initState();
    _loadPendingCount();
  }

  Future<void> _loadPendingCount() async {
    final userId = _authService.currentUser?.id;
    if (userId != null) {
      final count = await _supabaseService.getMyPendingRequestCount(userId);
      if (mounted) {
        setState(() => _pendingCount = count);
      }
    }
  }

  void _onItemTapped(int index) {
    setState(() => _currentIndex = index);

    // Refresh pending count when visiting notifications or coming back from it
    if (index == 3 || _currentIndex == 3) {
      _loadPendingCount();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: _screens,
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: _onItemTapped,
        type: BottomNavigationBarType.fixed,
        selectedItemColor: const Color(0xFF6366F1),
        unselectedItemColor: Colors.grey,
        selectedFontSize: 12,
        unselectedFontSize: 12,
        items: [
          const BottomNavigationBarItem(
            icon: Icon(Icons.search),
            label: 'Find Teams',
          ),
          const BottomNavigationBarItem(
            icon: Icon(Icons.people),
            label: 'My Teams',
          ),
          const BottomNavigationBarItem(
            icon: Icon(Icons.add_circle),
            label: 'Create',
          ),
          BottomNavigationBarItem(
            icon: Badge(
              label: _pendingCount > 0 ? Text('$_pendingCount') : null,
              isLabelVisible: _pendingCount > 0,
              backgroundColor: Colors.red,
              textColor: Colors.white,
              child: const Icon(Icons.notifications),
            ),
            label: 'Notifications',
          ),
          const BottomNavigationBarItem(
            icon: Icon(Icons.person),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}
