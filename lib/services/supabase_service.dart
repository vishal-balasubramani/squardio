import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/user_model.dart';
import '../models/team_model.dart';

class SupabaseService {
  final SupabaseClient _supabase = Supabase.instance.client;

  String? get currentUserId => _supabase.auth.currentUser?.id;

  // Check if user exists
  Future<UserModel?> getUserByEmail(String email) async {
    try {
      final response = await _supabase
          .from('users')
          .select()
          .eq('email', email)
          .maybeSingle();

      if (response == null) return null;
      return UserModel.fromJson(response);
    } catch (e) {
      print('Error fetching user: $e');
      return null;
    }
  }

  // Create user profile
  Future<bool> createUserProfile(UserModel user) async {
    try {
      await _supabase.from('users').insert(user.toJson());
      return true;
    } catch (e) {
      print('Error creating profile: $e');
      return false;
    }
  }
  // Check if user already sent request or is a member
  // Check if user already sent request or is a member
  Future<String?> getRequestStatus(String teamId, String userId) async {
    try {
      final response = await _supabase
          .from('team_requests')
          .select('status')
          .eq('team_id', teamId)
          .eq('user_id', userId)
          .maybeSingle();

      if (response == null) return null;
      return response['status'] as String;
    } catch (e) {
      print('Error checking request status: $e');
      return null;
    }
  }
  // Upload team logo to Supabase Storage
  Future<String?> uploadTeamLogo(String teamId, File imageFile) async {
    try {
      print('🔵 Uploading team logo...');

      // Generate unique filename
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final fileExt = imageFile.path.split('.').last;
      final fileName = 'teams/$teamId/$timestamp.$fileExt';

      print('File name: $fileName');

      // Upload to Supabase Storage
      await _supabase.storage
          .from('profile_pictures')
          .upload(fileName, imageFile);

      // Get public URL
      final publicUrl = _supabase.storage
          .from('profile_pictures')
          .getPublicUrl(fileName);

      print('✅ Upload successful: $publicUrl');
      return publicUrl;
    } catch (e) {
      print('❌ Error uploading team logo: $e');
      return null;
    }
  }

  // Get all accepted members (both registered and non-registered)
  Future<List<Map<String, dynamic>>> getTeamAcceptedMembers(String teamId) async {
    try {
      final response = await _supabase
          .from('team_requests')
          .select('*, users(*)')
          .eq('team_id', teamId)
          .eq('status', 'accepted');

      return List<Map<String, dynamic>>.from(response);
    } catch (e) {
      print('❌ Error getting accepted members: $e');
      return [];
    }
  }

// Get pending requests (only registered users)
  Future<List<Map<String, dynamic>>> getTeamPendingRequests(String teamId) async {
    try {
      final response = await _supabase
          .from('team_requests')
          .select('*, users(*)')
          .eq('team_id', teamId)
          .eq('status', 'pending')
          .not('user_id', 'is', null); // Only registered users

      return List<Map<String, dynamic>>.from(response);
    } catch (e) {
      print('❌ Error getting pending requests: $e');
      return [];
    }
  }

  // Create team with existing members
  Future<String?> createTeamWithMembers(
      TeamModel team,
      List<Map<String, dynamic>> existingMembers,
      ) async {
    try {
      print('🔵 Creating team with ${existingMembers.length} existing members...');

      // Create team first
      final response = await _supabase
          .from('teams')
          .insert(team.toJson())
          .select()
          .single();

      final teamId = response['id'] as String;
      print('✅ Team created with ID: $teamId');

      // Add existing members
      if (existingMembers.isNotEmpty) {
        for (var member in existingMembers) {
          // Upload member photo if exists
          String? photoUrl;
          if (member['photo'] != null) {
            final timestamp = DateTime.now().millisecondsSinceEpoch;
            final fileName = 'members/$teamId/$timestamp.jpg';

            await _supabase.storage
                .from('profile_pictures')
                .upload(fileName, member['photo']);

            photoUrl = _supabase.storage
                .from('profile_pictures')
                .getPublicUrl(fileName);
          }

          // Insert member as accepted request
          await _supabase.from('team_requests').insert({
            'team_id': teamId,
            'user_id': null, // Not a registered user yet
            'status': 'accepted',
            'member_name': member['name'],
            'member_email': member['email'],
            'member_year': member['year'],
            'member_dept': member['dept'],
            'member_skills': (member['skills'] as List).join(', '),
            'member_photo': photoUrl,
          });
        }

        print('✅ ${existingMembers.length} members added');
      }

      return teamId;
    } catch (e) {
      print('❌ Error creating team with members: $e');
      return null;
    }
  }


  // Upload profile picture to Supabase Storage
  Future<String?> uploadProfilePicture(String userId, File imageFile) async {
    try {
      print('🔵 Uploading profile picture...');

      // Generate unique filename
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final fileExt = imageFile.path.split('.').last;
      final fileName = '$userId/$timestamp.$fileExt';

      print('File name: $fileName');

      // Upload to Supabase Storage
      await _supabase.storage
          .from('profile_pictures')
          .upload(fileName, imageFile);

      // Get public URL
      final publicUrl = _supabase.storage
          .from('profile_pictures')
          .getPublicUrl(fileName);

      print('✅ Upload successful: $publicUrl');
      return publicUrl;
    } catch (e) {
      print('❌ Error uploading image: $e');
      return null;
    }
  }

// Delete old profile picture
  Future<void> deleteProfilePicture(String userId, String? oldUrl) async {
    if (oldUrl == null || oldUrl.isEmpty) return;

    try {
      // Extract filename from URL
      final uri = Uri.parse(oldUrl);
      final pathSegments = uri.pathSegments;
      if (pathSegments.length >= 2) {
        final fileName = pathSegments.sublist(pathSegments.length - 2).join('/');
        await _supabase.storage
            .from('profile_pictures')
            .remove([fileName]);
        print('✅ Old profile picture deleted');
      }
    } catch (e) {
      print('❌ Error deleting old image: $e');
    }
  }

  // Get all pending requests for teams I lead
  Future<List<Map<String, dynamic>>> getMyTeamRequests(String userId) async {
    try {
      final response = await _supabase
          .from('team_requests')
          .select('*, users(*), teams(team_name)')
          .eq('status', 'pending')
          .inFilter('team_id', await _getMyLeadTeamIds(userId))
          .order('created_at', ascending: false);

      return List<Map<String, dynamic>>.from(response);
    } catch (e) {
      print('❌ Error getting team requests: $e');
      return [];
    }
  }
  // Get user's own pending/accepted requests
  Future<List<Map<String, dynamic>>> getMyRequests(String userId) async {
    try {
      final response = await _supabase
          .from('team_requests')
          .select('*, teams(team_name, team_logo)')
          .eq('user_id', userId)
          .order('created_at', ascending: false);

      return List<Map<String, dynamic>>.from(response);
    } catch (e) {
      print('❌ Error getting my requests: $e');
      return [];
    }
  }


// Helper: Get IDs of teams I lead
  Future<List<String>> _getMyLeadTeamIds(String userId) async {
    try {
      final response = await _supabase
          .from('teams')
          .select('id')
          .eq('leader_id', userId);

      return List<String>.from(response.map((team) => team['id']));
    } catch (e) {
      print('❌ Error getting team IDs: $e');
      return [];
    }
  }

  // Handle team request (accept/reject) and check if team is full
  Future<bool> handleTeamRequest(String requestId, String teamId, String status) async {
    try {
      print('🔵 Handling request: $status');

      // Update request status
      await _supabase
          .from('team_requests')
          .update({'status': status})
          .eq('id', requestId);

      if (status == 'accepted') {
        // Get team data
        final teamData = await _supabase
            .from('teams')
            .select('max_members, looking_for_members')
            .eq('id', teamId)
            .single();

        final maxMembers = teamData['max_members'] as int;
        final lookingFor = teamData['looking_for_members'] as int? ?? 0;

        // Count current members: 1 (leader) + all accepted requests
        final acceptedResponse = await _supabase
            .from('team_requests')
            .select('id')
            .eq('team_id', teamId)
            .eq('status', 'accepted');

        final currentMembers = 1 + acceptedResponse.length;

        // Calculate new looking_for_members count
        final newLookingFor = maxMembers - currentMembers;

        print('📊 Current: $currentMembers / Max: $maxMembers');
        print('🔍 Looking for: $lookingFor → $newLookingFor');

        // Update team status and looking_for_members
        if (currentMembers >= maxMembers) {
          // Team is full - mark as completed and close it
          await _supabase
              .from('teams')
              .update({
            'status': 'completed',
            'is_open': false,
            'looking_for_members': 0,
          })
              .eq('id', teamId);

          print('✅ Team is now COMPLETED and CLOSED');
        } else {
          // Team still has vacancy - just update looking_for_members
          await _supabase
              .from('teams')
              .update({
            'looking_for_members': newLookingFor,
          })
              .eq('id', teamId);

          print('✅ Updated looking_for_members to $newLookingFor');
        }
      }

      print('✅ Request handled successfully');
      return true;
    } catch (e) {
      print('❌ Error handling request: $e');
      return false;
    }
  }




// Get team messages
// Check if user is team member (for chat access)
  Future<bool> isTeamMember(String teamId, String userId) async {
    try {
      // Check if user is leader
      final teamResponse = await _supabase
          .from('teams')
          .select('leader_id')
          .eq('id', teamId)
          .single();

      if (teamResponse['leader_id'] == userId) {
        return true;
      }

      // Check if user is accepted member
      final requestResponse = await _supabase
          .from('team_requests')
          .select('id')
          .eq('team_id', teamId)
          .eq('user_id', userId)
          .eq('status', 'accepted')
          .maybeSingle();

      return requestResponse != null;
    } catch (e) {
      print('❌ Error checking team membership: $e');
      return false;
    }
  }

  // Update user profile
  Future<bool> updateUserProfile(String userId, Map<String, dynamic> updates) async {
    try {
      await _supabase
          .from('users')
          .update(updates)
          .eq('id', userId);
      return true;
    } catch (e) {
      print('Error updating profile: $e');
      return false;
    }
  }

  // Get user by ID
  Future<UserModel?> getUserById(String userId) async {
    try {
      final response = await _supabase
          .from('users')
          .select()
          .eq('id', userId)
          .single();
      return UserModel.fromJson(response);
    } catch (e) {
      print('Error fetching user: $e');
      return null;
    }
  }

  // Get all open teams with member count
  Future<List<TeamModel>> getAllTeams({String? skillFilter}) async {
    try {
      // Try using RPC function first
      try {
        final response = await _supabase
            .rpc('get_teams_with_members')
            .eq('is_open', true);

        List<TeamModel> teams = (response as List)
            .map((team) => TeamModel.fromJson(team))
            .toList();

        // Filter by skill if provided
        if (skillFilter != null && skillFilter.isNotEmpty) {
          teams = teams.where((team) {
            return team.neededSkills
                ?.toLowerCase()
                .contains(skillFilter.toLowerCase()) ?? false;
          }).toList();
        }

        // Filter only teams with vacancy
        teams = teams.where((team) => team.hasVacancy).toList();

        return teams;
      } catch (rpcError) {
        print('RPC function not available, using fallback: $rpcError');

        // Fallback: Get teams without member count
        final response = await _supabase
            .from('teams')
            .select()
            .eq('is_open', true)
            .order('created_at', ascending: false);

        List<TeamModel> teams = (response as List).map((team) {
          // Add default current_members if not present
          if (!team.containsKey('current_members')) {
            team['current_members'] = 1;
          }
          return TeamModel.fromJson(team);
        }).toList();

        // Filter by skill if provided
        if (skillFilter != null && skillFilter.isNotEmpty) {
          teams = teams.where((team) {
            return team.neededSkills
                ?.toLowerCase()
                .contains(skillFilter.toLowerCase()) ?? false;
          }).toList();
        }

        return teams;
      }
    } catch (e) {
      print('Error fetching teams: $e');
      return [];
    }
  }

  // Create team
  // Create a new team with existing members
  Future<String?> createTeam({
    required String teamName,
    required String description,
    required String leaderId,
    required String neededSkills,
    required String hackathonName,
    required int maxMembers,
    required int lookingForMembers,
    String? teamLogo,
    List<String>? existingMemberIds, // IDs of existing members
  }) async {
    try {
      print('🔵 Creating team: $teamName');
      print('🏆 Hackathon: $hackathonName');
      print('📊 Max: $maxMembers, Looking for: $lookingForMembers');
      print('👥 Existing members: ${existingMemberIds?.length ?? 0}');

      // Insert team
      final response = await _supabase.from('teams').insert({

        'team_name': teamName,
        'description': description,
        'leader_id': leaderId,
        'hackathon_name': hackathonName,
        'needed_skills': neededSkills,
        'max_members': maxMembers,
        'looking_for_members': lookingForMembers,
        'team_logo': teamLogo,
        'is_open': true,
        'status': 'active',
      }).select('id').single();

      final teamId = response['id'] as String;
      print('✅ Team created with ID: $teamId');

      // Add existing members to team_requests table with 'accepted' status
      if (existingMemberIds != null && existingMemberIds.isNotEmpty) {
        print('➕ Adding ${existingMemberIds.length} existing members...');

        final memberRequests = existingMemberIds.map((userId) => {
          'team_id': teamId,
          'user_id': userId,
          'status': 'accepted',
        }).toList();

        await _supabase.from('team_requests').insert(memberRequests);
        print('✅ Existing members added to team_requests');
      }

      return teamId;
    } catch (e) {
      print('❌ Error creating team: $e');
      return null;
    }
  }



  // Send join request to team
  Future<bool> sendJoinRequest(String teamId, String userId) async {
    try {
      // Check if already sent request
      final existing = await _supabase
          .from('team_requests')
          .select('id')
          .eq('team_id', teamId)
          .eq('user_id', userId)
          .maybeSingle();

      if (existing != null) {
        print('⚠️ Request already exists');
        return false;
      }

      // Send new request
      await _supabase.from('team_requests').insert({
        'team_id': teamId,
        'user_id': userId,
        'status': 'pending',
      });

      print('✅ Join request sent');
      return true;
    } catch (e) {
      print('❌ Error sending join request: $e');
      return false;
    }
  }


  // Get team requests for a team (with user details)
  Future<List<Map<String, dynamic>>> getTeamRequests(String teamId) async {
    try {
      final response = await _supabase
          .from('team_requests')
          .select('id, status, created_at, user_id, users!inner(*)')
          .eq('team_id', teamId)
          .eq('status', 'pending')
          .order('created_at', ascending: true);

      return List<Map<String, dynamic>>.from(response);
    } catch (e) {
      print('Error fetching requests: $e');
      return [];
    }
  }

  // Update request status
  Future<bool> updateRequestStatus(String requestId, String status) async {
    try {
      await _supabase
          .from('team_requests')
          .update({'status': status})
          .eq('id', requestId);
      return true;
    } catch (e) {
      print('Error updating request: $e');
      return false;
    }
  }

  // Get my teams (where I'm the leader)
  Future<List<TeamModel>> getMyLeadTeams(String userId) async {
    try {
      // Try using RPC function first
      try {
        final response = await _supabase
            .rpc('get_teams_with_members')
            .eq('leader_id', userId);

        return (response as List)
            .map((team) => TeamModel.fromJson(team))
            .toList();
      } catch (rpcError) {
        print('RPC not available, using fallback: $rpcError');

        // Fallback
        final response = await _supabase
            .from('teams')
            .select()
            .eq('leader_id', userId)
            .order('created_at', ascending: false);

        return (response as List).map((team) {
          if (!team.containsKey('current_members')) {
            team['current_members'] = 1;
          }
          return TeamModel.fromJson(team);
        }).toList();
      }
    } catch (e) {
      print('Error fetching my teams: $e');
      return [];
    }
  }

  // Get teams I've joined (accepted requests)
  // Get teams I've joined (accepted requests)
  Future<List<TeamModel>> getJoinedTeams(String userId) async {
    try {
      print('🔵 Fetching teams joined by: $userId');

      // Get team IDs where user has accepted request
      final requestsResponse = await _supabase
          .from('team_requests')
          .select('team_id')
          .eq('user_id', userId)
          .eq('status', 'accepted');

      if (requestsResponse.isEmpty) {
        print('✅ Not joined any teams');
        return [];
      }

      final teamIds = (requestsResponse as List)
          .map((r) => r['team_id'] as String)
          .toList();

      print('📋 Team IDs: $teamIds');

      // Use the SQL function to get correct member count
      final teamsResponse = await _supabase.rpc('get_teams_with_members').select();

      final teams = (teamsResponse as List)
          .where((team) => teamIds.contains(team['id']))
          .map((team) => TeamModel.fromJson(team))
          .toList();

      print('✅ Joined ${teams.length} teams');
      return teams;
    } catch (e) {
      print('❌ Error fetching joined teams: $e');
      return [];
    }
  }


  // Get team members (accepted)
  Future<List<UserModel>> getTeamMembers(String teamId) async {
    try {
      final response = await _supabase
          .from('team_requests')
          .select('users!inner(*)')
          .eq('team_id', teamId)
          .eq('status', 'accepted');

      return (response as List)
          .map((item) => UserModel.fromJson(item['users']))
          .toList();
    } catch (e) {
      print('Error fetching team members: $e');
      return [];
    }
  }

  // Get total pending request count for teams I lead
  Future<int> getMyPendingRequestCount(String userId) async {
    try {
      // Get team IDs I lead
      final myTeams = await _supabase
          .from('teams')
          .select('id')
          .eq('leader_id', userId);

      if (myTeams.isEmpty) return 0;

      final teamIds = (myTeams as List).map((t) => t['id'] as String).toList();

      // Count pending requests for my teams
      final response = await _supabase
          .from('team_requests')
          .select('id')
          .inFilter('team_id', teamIds)
          .eq('status', 'pending');

      return response.length;
    } catch (e) {
      print('❌ Error getting pending count: $e');
      return 0;
    }
  }

  // Get team by ID
  Future<TeamModel?> getTeamById(String teamId) async {
    try {
      // Try using RPC function first
      try {
        final response = await _supabase
            .rpc('get_teams_with_members')
            .eq('id', teamId)
            .single();

        return TeamModel.fromJson(response);
      } catch (rpcError) {
        print('RPC not available, using fallback: $rpcError');

        // Fallback
        final response = await _supabase
            .from('teams')
            .select()
            .eq('id', teamId)
            .single();

        if (!response.containsKey('current_members')) {
          response['current_members'] = 1;
        }

        return TeamModel.fromJson(response);
      }
    } catch (e) {
      print('Error fetching team: $e');
      return null;
    }
  }
  // Send message (text or photo)
  Future<bool> sendMessage(String teamId, String userId, String message, {String? photoUrl, String messageType = 'text'}) async {
    try {
      await _supabase.from('messages').insert({
        'team_id': teamId,
        'user_id': userId,
        'message': message,
        'message_type': messageType,
        'photo_url': photoUrl,
      });

      print('✅ Message sent');
      return true;
    } catch (e) {
      print('❌ Error sending message: $e');
      return false;
    }
  }

// Delete message
  Future<String?> deleteMessage(String messageId) async {
    try {
      await _supabase
          .from('messages')
          .delete()
          .eq('id', messageId);

      print('✅ Message deleted: $messageId');
      return messageId;
    } catch (e) {
      print('❌ Error deleting message: $e');
      return null;
    }
  }

// Update message
  // Update message
  Future<Map<String, dynamic>?> updateMessage(String messageId, String newMessage) async {
    try {
      await _supabase
          .from('messages')
          .update({'message': newMessage})
          .eq('id', messageId);

      print('✅ Message updated');

      // Fetch the updated message with user data
      final response = await _supabase
          .from('messages')
          .select('*, users(*)')
          .eq('id', messageId)
          .single();

      return response;
    } catch (e) {
      print('❌ Error updating message: $e');
      return null;
    }
  }
  // Add this method to your SupabaseService class

  Future<bool> deleteTeam(String teamId, String leaderId) async {
    try {
      print('🔵 Attempting to delete team: $teamId by leader: $leaderId');

      // Verify the user is the leader
      final response = await _supabase
          .from('teams')
          .select('leader_id')
          .eq('id', teamId)
          .single();

      if (response['leader_id'] != leaderId) {
        throw Exception('Only team leader can delete the team');
      }

      // Delete the team
      await _supabase
          .from('teams')
          .delete()
          .eq('id', teamId);

      print('✅ Team deleted successfully');
      return true;
    } catch (e) {
      print('❌ Error deleting team: $e');
      return false;
    }
  }

  Future<void> deleteTeamLogo(String? logoUrl) async {
    if (logoUrl == null || logoUrl.isEmpty) return;

    try {
      // Extract file path from URL
      final uri = Uri.parse(logoUrl);
      final pathSegments = uri.pathSegments;

      // Get the file path after 'team-logos/'
      if (pathSegments.length >= 2) {
        final fileName = pathSegments.last;
        await _supabase.storage.from('team-logos').remove([fileName]);
        print('✅ Team logo deleted');
      }
    } catch (e) {
      print('❌ Error deleting team logo: $e');
    }
  }

// Upload chat photo
  Future<String?> uploadChatPhoto(String teamId, File imageFile) async {
    try {
      print('🔵 Uploading chat photo...');

      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final fileExt = imageFile.path.split('.').last;
      final fileName = 'chats/$teamId/$timestamp.$fileExt';

      await _supabase.storage
          .from('profile_pictures')
          .upload(fileName, imageFile);

      final publicUrl = _supabase.storage
          .from('profile_pictures')
          .getPublicUrl(fileName);

      print('✅ Chat photo uploaded');
      return publicUrl;
    } catch (e) {
      print('❌ Error uploading chat photo: $e');
      return null;
    }
  }

// Get team messages
  Future<List<Map<String, dynamic>>> getTeamMessages(String teamId) async {
    try {
      final response = await _supabase
          .from('messages')
          .select('*, users(*)')
          .eq('team_id', teamId)
          .order('created_at', ascending: true);

      return List<Map<String, dynamic>>.from(response);
    } catch (e) {
      print('❌ Error getting messages: $e');
      return [];
    }
  }

// Subscribe to real-time messages
  void subscribeToTeamMessages(String teamId, Function(Map<String, dynamic>) onMessage) {
    _supabase
        .channel('team_messages_$teamId')
        .onPostgresChanges(
      event: PostgresChangeEvent.all,
      schema: 'public',
      table: 'messages',
      filter: PostgresChangeFilter(
        type: PostgresChangeFilterType.eq,
        column: 'team_id',
        value: teamId,
      ),
      callback: (payload) async {
        print('🔔 Real-time event: ${payload.eventType}');

        try {
          if (payload.eventType == PostgresChangeEvent.insert) {
            final messageId = payload.newRecord['id'];
            final response = await _supabase
                .from('messages')
                .select('*, users(*)')
                .eq('id', messageId)
                .single();

            onMessage({
              ...response,
              'event': 'insert',
            });
          } else if (payload.eventType == PostgresChangeEvent.update) {
            final messageId = payload.newRecord['id'];
            final response = await _supabase
                .from('messages')
                .select('*, users(*)')
                .eq('id', messageId)
                .single();

            onMessage({
              ...response,
              'event': 'update',
            });
          } else if (payload.eventType == PostgresChangeEvent.delete) {
            onMessage({
              'id': payload.oldRecord['id'],
              'event': 'delete',
            });
          }
        } catch (e) {
          print('❌ Error in real-time callback: $e');
        }
      },
    )
        .subscribe((status, error) {
      if (status == 'SUBSCRIBED') {
        print('✅ Subscribed to team messages');
      } else if (error != null) {
        print('❌ Subscription error: $error');
      }
    });
  }

}
