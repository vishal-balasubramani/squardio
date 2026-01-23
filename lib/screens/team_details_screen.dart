import 'package:flutter/material.dart';
import '../models/team_model.dart';
import '../models/user_model.dart';
import '../services/supabase_service.dart';
import '../services/auth_service.dart';
import 'team_chat_screen.dart';

class TeamDetailsScreen extends StatefulWidget {
  final TeamModel team;

  const TeamDetailsScreen({super.key, required this.team});

  @override
  State<TeamDetailsScreen> createState() => _TeamDetailsScreenState();
}

class _TeamDetailsScreenState extends State<TeamDetailsScreen> {
  final SupabaseService _supabaseService = SupabaseService();
  final AuthService _authService = AuthService();

  UserModel? _leader;
  List<Map<String, dynamic>> _acceptedMembers = [];
  List<Map<String, dynamic>> _pendingRequests = [];
  bool _isLoading = true;
  bool _isLeader = false;

  @override
  void initState() {
    super.initState();
    _checkIfLeader();
    _loadData();
  }

  void _checkIfLeader() {
    _isLeader = _authService.currentUser?.id == widget.team.leaderId;
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);

    // Load leader
    final leader = await _supabaseService.getUserById(widget.team.leaderId);

    // Load all accepted members (both registered and non-registered)
    final acceptedMembers = await _supabaseService.getTeamAcceptedMembers(widget.team.id);

    // Load pending requests (only for leader)
    List<Map<String, dynamic>> pendingRequests = [];
    if (_isLeader) {
      pendingRequests = await _supabaseService.getTeamPendingRequests(widget.team.id);
    }

    setState(() {
      _leader = leader;
      _acceptedMembers = acceptedMembers;
      _pendingRequests = pendingRequests;
      _isLoading = false;
    });
  }

  Future<void> _handleRequest(String requestId, String status) async {
    final success = await _supabaseService.handleTeamRequest(
      requestId,
      widget.team.id,
      status,
    );

    if (success && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(status == 'accepted' ? 'Request accepted!' : 'Request rejected'),
          backgroundColor: status == 'accepted' ? Colors.green : Colors.orange,
        ),
      );
      _loadData();
    }
  }

  bool _canAccessChat() {
    final userId = _authService.currentUser?.id;
    if (userId == null) return false;

    // Leader can access
    if (userId == widget.team.leaderId) return true;

    // Check if user is accepted member
    return _acceptedMembers.any((member) => member['user_id'] == userId);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : CustomScrollView(
        slivers: [
          // App Bar with Team Logo
          SliverAppBar(
            expandedHeight: 200,
            pinned: true,
            backgroundColor: const Color(0xFF6366F1),
            flexibleSpace: FlexibleSpaceBar(
              title: Text(
                widget.team.teamName,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  shadows: [
                    Shadow(
                      color: Colors.black26,
                      blurRadius: 4,
                    ),
                  ],
                ),
              ),
              background: Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Color(0xFF6366F1), Color(0xFF8B5CF6)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: Center(
                  child: Container(
                    width: 100,
                    height: 100,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white,
                      border: Border.all(color: Colors.white, width: 4),
                    ),
                    child: ClipOval(
                      child: widget.team.teamLogo != null
                          ? Image.network(
                        widget.team.teamLogo!,
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) {
                          return const Icon(Icons.groups, size: 50, color: Color(0xFF6366F1));
                        },
                      )
                          : const Icon(Icons.groups, size: 50, color: Color(0xFF6366F1)),
                    ),
                  ),
                ),
              ),
            ),
          ),

          // Content
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Team Info Card
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (widget.team.description != null) ...[
                            Text(
                              widget.team.description!,
                              style: const TextStyle(fontSize: 15),
                            ),
                            const SizedBox(height: 16),
                          ],

                          Row(
                            children: [
                              Icon(Icons.people, color: Colors.grey[600]),
                              const SizedBox(width: 8),
                              Text(
                                '${1 + _acceptedMembers.length}/${widget.team.maxMembers} members',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.grey[700],
                                ),
                              ),
                            ],
                          ),

                          if (widget.team.lookingForMembers != null) ...[
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Icon(Icons.person_search, color: Colors.orange[700], size: 20),
                                const SizedBox(width: 8),
                                Text(
                                  'Looking for ${widget.team.lookingForMembers} more member(s)',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.orange[700],
                                  ),
                                ),
                              ],
                            ),
                          ],

                          // Status Badge
                          if (widget.team.isCompleted) ...[
                            const SizedBox(height: 12),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                              decoration: BoxDecoration(
                                color: Colors.blue.withOpacity(0.2),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.check_circle, color: Colors.blue[700], size: 16),
                                  const SizedBox(width: 6),
                                  Text(
                                    'Team Completed',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.blue[700],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],

                          if (widget.team.skillsList.isNotEmpty) ...[
                            const SizedBox(height: 16),
                            const Text(
                              'Skills Needed:',
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 14,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: widget.team.skillsList.map((skill) {
                                return Chip(
                                  label: Text(skill),
                                  backgroundColor: const Color(0xFF6366F1).withOpacity(0.1),
                                );
                              }).toList(),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 24),

                  // Team Members Section
                  const Text(
                    'Team Members',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Leader Card
                  if (_leader != null) _buildLeaderCard(_leader!),

                  // Accepted Members (both registered and non-registered)
                  if (_acceptedMembers.isEmpty && _leader != null)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(
                        'No other members yet',
                        style: TextStyle(color: Colors.grey[600], fontSize: 14),
                      ),
                    )
                  else
                    ..._acceptedMembers.map((member) => _buildMemberCard(member)),

                  // Pending Requests (Only for leader)
                  if (_isLeader && _pendingRequests.isNotEmpty) ...[
                    const SizedBox(height: 24),
                    Row(
                      children: [
                        const Text(
                          'Pending Requests',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.orange.withOpacity(0.2),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            '${_pendingRequests.length}',
                            style: const TextStyle(
                              color: Colors.orange,
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    ..._pendingRequests.map((request) {
                      final user = UserModel.fromJson(request['users']);
                      return _buildRequestCard(user, request['id']);
                    }),
                  ],

                  const SizedBox(height: 80),
                ],
              ),
            ),
          ),
        ],
      ),
      floatingActionButton: _canAccessChat()
          ? FloatingActionButton.extended(
        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => TeamChatScreen(team: widget.team),
            ),
          );
        },
        icon: const Icon(Icons.chat),
        label: const Text('Team Chat'),
        backgroundColor: const Color(0xFF6366F1),
        foregroundColor: Colors.white,
      )
          : null,
    );
  }

  Widget _buildLeaderCard(UserModel user) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      color: const Color(0xFF6366F1).withOpacity(0.05),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            // Profile Picture
            Container(
              width: 60,
              height: 60,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.grey[200],
                border: Border.all(
                  color: const Color(0xFF6366F1),
                  width: 2,
                ),
              ),
              child: ClipOval(
                child: user.profilePic != null
                    ? Image.network(
                  user.profilePic!,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) {
                    return Center(
                      child: Text(
                        user.name[0].toUpperCase(),
                        style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF6366F1),
                        ),
                      ),
                    );
                  },
                )
                    : Center(
                  child: Text(
                    user.name[0].toUpperCase(),
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF6366F1),
                    ),
                  ),
                ),
              ),
            ),

            const SizedBox(width: 12),

            // Member Details
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          user.name,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFF6366F1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Text(
                          'Leader',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${user.year != null ? "Year ${user.year}" : ""} ${user.dept != null ? "• ${user.dept}" : ""}',
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey[600],
                    ),
                  ),
                  if (user.skillsList.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 4,
                      runSpacing: 4,
                      children: user.skillsList.take(3).map((skill) {
                        return Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF6366F1).withOpacity(0.1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            skill,
                            style: const TextStyle(
                              fontSize: 10,
                              color: Color(0xFF6366F1),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMemberCard(Map<String, dynamic> member) {
    // Check if it's a registered user or non-registered member
    final isRegisteredUser = member['user_id'] != null;

    String name;
    String? profilePic;
    int? year;
    String? dept;
    List<String> skills = [];
    String? email;

    if (isRegisteredUser && member['users'] != null) {
      // Registered user
      final user = UserModel.fromJson(member['users']);
      name = user.name;
      profilePic = user.profilePic;
      year = user.year;
      dept = user.dept;
      skills = user.skillsList;
      email = user.email;
    } else {
      // Non-registered member (existing member)
      name = member['member_name'] ?? 'Unknown';
      profilePic = member['member_photo'];
      year = member['member_year'];
      dept = member['member_dept'];
      email = member['member_email'];

      if (member['member_skills'] != null && member['member_skills'].isNotEmpty) {
        skills = (member['member_skills'] as String).split(',').map((s) => s.trim()).toList();
      }
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            // Profile Picture
            Container(
              width: 60,
              height: 60,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.grey[200],
                border: Border.all(
                  color: Colors.grey[300]!,
                  width: 2,
                ),
              ),
              child: ClipOval(
                child: profilePic != null
                    ? Image.network(
                  profilePic,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) {
                    return Center(
                      child: Text(
                        name[0].toUpperCase(),
                        style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF6366F1),
                        ),
                      ),
                    );
                  },
                )
                    : Center(
                  child: Text(
                    name[0].toUpperCase(),
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF6366F1),
                    ),
                  ),
                ),
              ),
            ),

            const SizedBox(width: 12),

            // Member Details
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 4),
                  if (email != null)
                    Text(
                      email,
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.grey[600],
                      ),
                    ),
                  Text(
                    '${year != null ? "Year $year" : ""} ${dept != null ? "• $dept" : ""}',
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey[600],
                    ),
                  ),
                  if (skills.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 4,
                      runSpacing: 4,
                      children: skills.take(3).map((skill) {
                        return Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF6366F1).withOpacity(0.1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            skill,
                            style: const TextStyle(
                              fontSize: 10,
                              color: Color(0xFF6366F1),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRequestCard(UserModel user, String requestId) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            // Profile Picture
            Container(
              width: 50,
              height: 50,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.grey[200],
              ),
              child: ClipOval(
                child: user.profilePic != null
                    ? Image.network(
                  user.profilePic!,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) {
                    return Center(
                      child: Text(
                        user.name[0].toUpperCase(),
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF6366F1),
                        ),
                      ),
                    );
                  },
                )
                    : Center(
                  child: Text(
                    user.name[0].toUpperCase(),
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF6366F1),
                    ),
                  ),
                ),
              ),
            ),

            const SizedBox(width: 12),

            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    user.name,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 15,
                    ),
                  ),
                  if (user.skillsList.isNotEmpty)
                    Text(
                      user.skillsList.take(3).join(', '),
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.grey[600],
                      ),
                    ),
                ],
              ),
            ),

            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  icon: const Icon(Icons.check_circle, color: Colors.green),
                  onPressed: () => _handleRequest(requestId, 'accepted'),
                  tooltip: 'Accept',
                ),
                IconButton(
                  icon: const Icon(Icons.cancel, color: Colors.red),
                  onPressed: () => _handleRequest(requestId, 'rejected'),
                  tooltip: 'Reject',
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
