import 'package:flutter/material.dart';
import '../models/team_model.dart';
import '../services/supabase_service.dart';
import '../services/auth_service.dart';
import '../widgets/team_card.dart';
import '../widgets/filter_bottom_sheet.dart';

class BrowseTeamsScreen extends StatefulWidget {
  const BrowseTeamsScreen({super.key});

  @override
  State<BrowseTeamsScreen> createState() => _BrowseTeamsScreenState();
}

class _BrowseTeamsScreenState extends State<BrowseTeamsScreen> {
  final SupabaseService _supabaseService = SupabaseService();
  final AuthService _authService = AuthService();

  List<TeamModel> _teams = [];
  List<TeamModel> _filteredTeams = [];
  bool _isLoading = true;
  String? _selectedSkillFilter;

  @override
  void initState() {
    super.initState();
    _loadTeams();
  }

  Future<void> _loadTeams() async {
    setState(() => _isLoading = true);

    final teams = await _supabaseService.getAllTeams();
    final currentUserId = _authService.currentUser?.id;

    setState(() {
      _teams = teams;
      // Don't filter out user's own teams - just show them with "Your Team" badge
      _filteredTeams = teams;
      _isLoading = false;
    });
  }


  void _applyFilter(String? skill) {
    setState(() {
      _selectedSkillFilter = skill;
      if (skill == null || skill.isEmpty) {
        _filteredTeams = _teams;
      } else {
        _filteredTeams = _teams.where((team) {
          return team.neededSkills
              ?.toLowerCase()
              .contains(skill.toLowerCase()) ?? false;
        }).toList();
      }
    });
  }

  void _showFilterSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => FilterBottomSheet(
        currentFilter: _selectedSkillFilter,
        onFilterApplied: _applyFilter,
      ),
    );
  }

  Future<void> _sendJoinRequest(TeamModel team) async {
    final userId = _authService.currentUser?.id;
    if (userId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please login first'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    // Show loading dialog
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(
        child: CircularProgressIndicator(
          color: Colors.white,
        ),
      ),
    );

    // Send request
    final result = await _supabaseService.sendJoinRequest(team.id, userId);

    if (mounted) {
      // Close loading dialog
      Navigator.pop(context);

      // Show result
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(result['message'] ?? 'Unknown error'),
          backgroundColor: result['success'] ? Colors.green : Colors.red,
          duration: const Duration(seconds: 3),
        ),
      );

      // Refresh teams list if successful
      if (result['success']) {
        _loadTeams();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Find Teams'),
        backgroundColor: const Color(0xFF6366F1),
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.filter_list),
            onPressed: _showFilterSheet,
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadTeams,
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : _filteredTeams.isEmpty
            ? _buildEmptyState()
            : Column(
          children: [
            if (_selectedSkillFilter != null) _buildFilterChip(),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: _filteredTeams.length,
                  itemBuilder: (context, index) {
                    final team = _filteredTeams[index];
                    return TeamCard(
                      team: team,
                      onJoinTap: () async {  // Changed to async
                        await _sendJoinRequest(team);
                      },
                    );
                  },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterChip() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          Chip(
            label: Text('Filter: $_selectedSkillFilter'),
            deleteIcon: const Icon(Icons.close, size: 18),
            onDeleted: () => _applyFilter(null),
            backgroundColor: const Color(0xFF6366F1).withOpacity(0.2),
          ),
          const Spacer(),
          Text(
            '${_filteredTeams.length} team(s)',
            style: TextStyle(color: Colors.grey[600]),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.groups_outlined,
            size: 80,
            color: Colors.grey[300],
          ),
          const SizedBox(height: 16),
          Text(
            'No teams found',
            style: TextStyle(
              fontSize: 18,
              color: Colors.grey[600],
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _selectedSkillFilter != null
                ? 'Try adjusting your filters'
                : 'Be the first to create a team!',
            style: TextStyle(color: Colors.grey[500]),
          ),
        ],
      ),
    );
  }
}
