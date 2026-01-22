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
  Future<bool> createTeam(TeamModel team) async {
    try {
      await _supabase.from('teams').insert(team.toJson());
      return true;
    } catch (e) {
      print('Error creating team: $e');
      return false;
    }
  }

  // Send join request with better error handling
  Future<Map<String, dynamic>> sendJoinRequest(String teamId, String userId) async {
    try {
      print('🔵 Sending join request...');
      print('Team ID: $teamId');
      print('User ID: $userId');

      // Check if user is authenticated
      if (_supabase.auth.currentUser == null) {
        print('❌ User not authenticated');
        return {'success': false, 'message': 'Please login first'};
      }

      // Check if request already exists
      print('🔵 Checking existing requests...');
      final existing = await _supabase
          .from('team_requests')
          .select()
          .eq('team_id', teamId)
          .eq('user_id', userId)
          .maybeSingle();

      if (existing != null) {
        print('⚠️ Request already exists: ${existing['status']}');
        if (existing['status'] == 'pending') {
          return {'success': false, 'message': 'You already sent a request to this team'};
        } else if (existing['status'] == 'accepted') {
          return {'success': false, 'message': 'You are already a member of this team'};
        }
      }

      // Insert the request
      print('🔵 Inserting request...');
      await _supabase.from('team_requests').insert({
        'team_id': teamId,
        'user_id': userId,
        'status': 'pending',
      });

      print('✅ Request sent successfully');
      return {'success': true, 'message': 'Request sent successfully!'};
    } catch (e) {
      print('❌ Error sending request: $e');
      return {'success': false, 'message': 'Failed to send request. Please try again.'};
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
  Future<List<TeamModel>> getJoinedTeams(String userId) async {
    try {
      final response = await _supabase
          .from('team_requests')
          .select('teams!inner(*)')
          .eq('user_id', userId)
          .eq('status', 'accepted');

      return (response as List).map((item) {
        final teamData = item['teams'];
        if (!teamData.containsKey('current_members')) {
          teamData['current_members'] = 1;
        }
        return TeamModel.fromJson(teamData);
      }).toList();
    } catch (e) {
      print('Error fetching joined teams: $e');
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
}
