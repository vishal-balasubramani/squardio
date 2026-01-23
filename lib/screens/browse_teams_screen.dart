import 'package:flutter/material.dart';
import '../widgets/team_card.dart';
import '../models/team_model.dart';
import '../services/supabase_service.dart';
import '../services/auth_service.dart';

class BrowseTeamsScreen extends StatefulWidget {
  const BrowseTeamsScreen({super.key});

  @override
  State<BrowseTeamsScreen> createState() => _BrowseTeamsScreenState();
}

class _BrowseTeamsScreenState extends State<BrowseTeamsScreen>
    with TickerProviderStateMixin {
  final SupabaseService _supabaseService = SupabaseService();
  final AuthService _authService = AuthService();
  final TextEditingController searchController = TextEditingController();

  List<TeamModel> allTeams = [];
  List<TeamModel> filteredTeams = [];
  bool isLoading = true;

  late AnimationController _headerController;
  late Animation<double> _headerAnimation;

  @override
  void initState() {
    super.initState();
    loadTeams();

    _headerController = AnimationController(
      duration: const Duration(milliseconds: 600),
      vsync: this,
    );
    _headerAnimation = CurvedAnimation(
      parent: _headerController,
      curve: Curves.easeOut,
    );
    _headerController.forward();
  }

  @override
  void dispose() {
    searchController.dispose();
    _headerController.dispose();
    super.dispose();
  }

  Future<void> loadTeams() async {
    setState(() => isLoading = true);
    final teams = await _supabaseService.getAllTeams();
    setState(() {
      allTeams = teams;
      filteredTeams = teams;
      isLoading = false;
    });
  }

  void filterTeams(String query) {
    setState(() {
      if (query.isEmpty) {
        filteredTeams = allTeams;
      } else {
        filteredTeams = allTeams.where((team) {
          final nameLower = team.teamName.toLowerCase();
          final queryLower = query.toLowerCase();
          final skillsMatch = team.skillsList
              .any((skill) => skill.toLowerCase().contains(queryLower));
          return nameLower.contains(queryLower) || skillsMatch;
        }).toList();
      }
    });
  }

  Future<void> sendJoinRequest(TeamModel team) async {
    final userId = _authService.currentUser?.id;
    if (userId == null) return;

    final success = await _supabaseService.sendJoinRequest(team.id, userId);
    if (success && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Row(
            children: [
              Icon(Icons.check_circle, color: Colors.white),
              SizedBox(width: 12),
              Text('Join request sent!'),
            ],
          ),
          backgroundColor: Colors.green,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          duration: const Duration(seconds: 2),
        ),
      );
      loadTeams();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      body: Column(
        children: [
          // Modern Header with Search
          FadeTransition(
            opacity: _headerAnimation,
            child: Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0xFF6366F1), Color(0xFF8B5CF6)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.only(
                  bottomLeft: Radius.circular(30),
                  bottomRight: Radius.circular(30),
                ),
              ),
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Title
                      const Text(
                        'Find Your Team',
                        style: TextStyle(
                          fontSize: 32,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                          letterSpacing: 0.5,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '${filteredTeams.length} teams available',
                        style: TextStyle(
                          fontSize: 16,
                          color: Colors.white.withOpacity(0.9),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 20),

                      // Search Bar
                      Container(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.1),
                              blurRadius: 20,
                              offset: const Offset(0, 10),
                            ),
                          ],
                        ),
                        child: TextField(
                          controller: searchController,
                          onChanged: filterTeams,
                          style: const TextStyle(fontSize: 16),
                          decoration: InputDecoration(
                            hintText: 'Search teams or skills...',
                            hintStyle: TextStyle(color: Colors.grey[400]),
                            prefixIcon: const Icon(
                              Icons.search_rounded,
                              color: Color(0xFF6366F1),
                              size: 24,
                            ),
                            suffixIcon: searchController.text.isNotEmpty
                                ? IconButton(
                              icon: const Icon(Icons.clear_rounded),
                              color: Colors.grey[400],
                              onPressed: () {
                                searchController.clear();
                                filterTeams('');
                              },
                            )
                                : null,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(16),
                              borderSide: BorderSide.none,
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 20,
                              vertical: 16,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),

          // Teams List
          Expanded(
            child: isLoading
                ? const Center(
              child: CircularProgressIndicator(
                valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF6366F1)),
              ),
            )
                : RefreshIndicator(
              onRefresh: loadTeams,
              color: const Color(0xFF6366F1),
              child: filteredTeams.isEmpty
                  ? _buildEmptyState()
                  : ListView.builder(
                padding: const EdgeInsets.all(16),
                physics: const AlwaysScrollableScrollPhysics(),
                itemCount: filteredTeams.length,
                itemBuilder: (context, index) {
                  final team = filteredTeams[index];
                  return TeamCard(
                    team: team,
                    index: index,
                    onJoinTap: () async => await sendJoinRequest(team),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: Padding(
          padding: const EdgeInsets.all(40),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 140,
                height: 140,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    colors: [
                      const Color(0xFF6366F1).withOpacity(0.2),
                      const Color(0xFF8B5CF6).withOpacity(0.2),
                    ],
                  ),
                ),
                child: const Icon(
                  Icons.search_off_rounded,
                  size: 70,
                  color: Color(0xFF6366F1),
                ),
              ),
              const SizedBox(height: 32),
              const Text(
                'No Teams Found',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1F2937),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                searchController.text.isNotEmpty
                    ? 'Try a different search term'
                    : 'No teams available at the moment',
                style: TextStyle(
                  fontSize: 16,
                  color: Colors.grey[600],
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
