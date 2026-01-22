import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:io';
import '../models/team_model.dart';
import '../services/supabase_service.dart';
import '../services/auth_service.dart';
import '../utils/constants.dart';

class CreateTeamScreen extends StatefulWidget {
  const CreateTeamScreen({super.key});

  @override
  State<CreateTeamScreen> createState() => _CreateTeamScreenState();
}

class _CreateTeamScreenState extends State<CreateTeamScreen> {
  final _formKey = GlobalKey<FormState>();
  final SupabaseService _supabaseService = SupabaseService();
  final AuthService _authService = AuthService();

  final TextEditingController _teamNameController = TextEditingController();
  final TextEditingController _descriptionController = TextEditingController();
  final TextEditingController _teamSizeController = TextEditingController();
  final TextEditingController _lookingForController = TextEditingController();

  List<String> _neededSkills = [];
  File? _teamLogo;
  bool _isLoading = false;

  // Existing members
  List<Map<String, dynamic>> _existingMembers = [];

  @override
  void dispose() {
    _teamNameController.dispose();
    _descriptionController.dispose();
    _teamSizeController.dispose();
    _lookingForController.dispose();
    super.dispose();
  }

  int get _maxExistingMembers {
    final teamSize = int.tryParse(_teamSizeController.text) ?? 0;
    final lookingFor = int.tryParse(_lookingForController.text) ?? 0;
    // Max existing = teamSize - lookingFor - 1 (leader)
    return teamSize - lookingFor - 1;
  }

  Future<void> _showImagePickerOptions() async {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey[300],
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'Add Team Logo',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 24),

            InkWell(
              onTap: () {
                Navigator.pop(context);
                _pickImage(ImageSource.camera);
              },
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFF6366F1).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.camera_alt, color: Color(0xFF6366F1), size: 28),
                    SizedBox(width: 16),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Take Photo', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                        SizedBox(height: 4),
                        Text('Use camera to take a photo', style: TextStyle(fontSize: 12, color: Colors.grey)),
                      ],
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 12),

            InkWell(
              onTap: () {
                Navigator.pop(context);
                _pickImage(ImageSource.gallery);
              },
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFF6366F1).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.photo_library, color: Color(0xFF6366F1), size: 28),
                    SizedBox(width: 16),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Choose from Gallery', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                        SizedBox(height: 4),
                        Text('Select from your photos', style: TextStyle(fontSize: 12, color: Colors.grey)),
                      ],
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Future<void> _pickImage(ImageSource source) async {
    final ImagePicker picker = ImagePicker();
    final XFile? image = await picker.pickImage(
      source: source,
      maxWidth: 512,
      maxHeight: 512,
      imageQuality: 75,
    );

    if (image != null) {
      setState(() {
        _teamLogo = File(image.path);
      });
    }
  }

  void _showSkillsDialog() {
    showDialog(
      context: context,
      builder: (context) {
        List<String> tempSelected = List.from(_neededSkills);
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('Select Skills Needed'),
              content: SingleChildScrollView(
                child: Wrap(
                  spacing: 8,
                  children: AppConstants.skillsList.map((skill) {
                    final isSelected = tempSelected.contains(skill);
                    return FilterChip(
                      label: Text(skill),
                      selected: isSelected,
                      onSelected: (selected) {
                        setDialogState(() {
                          if (selected) {
                            tempSelected.add(skill);
                          } else {
                            tempSelected.remove(skill);
                          }
                        });
                      },
                      selectedColor: const Color(0xFF6366F1).withOpacity(0.3),
                    );
                  }).toList(),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: () {
                    setState(() {
                      _neededSkills = tempSelected;
                    });
                    Navigator.pop(context);
                  },
                  child: const Text('Done'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _showAddMemberDialog() {
    // Check if can add more members
    if (_existingMembers.length >= _maxExistingMembers) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('You can only add ${_maxExistingMembers} existing member(s)'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    final nameController = TextEditingController();
    final emailController = TextEditingController();
    int? selectedYear;
    String? selectedDept;
    List<String> selectedSkills = [];
    File? memberPhoto;

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('Add Existing Member'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Member Photo
                    GestureDetector(
                      onTap: () async {
                        final ImagePicker picker = ImagePicker();
                        final XFile? image = await picker.pickImage(
                          source: ImageSource.gallery,
                          maxWidth: 512,
                          maxHeight: 512,
                          imageQuality: 75,
                        );
                        if (image != null) {
                          setDialogState(() {
                            memberPhoto = File(image.path);
                          });
                        }
                      },
                      child: Container(
                        width: 80,
                        height: 80,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.grey[200],
                          border: Border.all(color: const Color(0xFF6366F1), width: 2),
                        ),
                        child: ClipOval(
                          child: memberPhoto != null
                              ? Image.file(memberPhoto!, fit: BoxFit.cover)
                              : const Icon(Icons.add_a_photo, size: 30, color: Colors.grey),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Name
                    TextField(
                      controller: nameController,
                      decoration: const InputDecoration(
                        labelText: 'Name *',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Email
                    TextField(
                      controller: emailController,
                      decoration: const InputDecoration(
                        labelText: 'Email *',
                        hintText: 'username@citchennai.net',
                        border: OutlineInputBorder(),
                      ),
                      keyboardType: TextInputType.emailAddress,
                    ),
                    const SizedBox(height: 12),

                    // Year and Dept Row
                    Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<int>(
                            value: selectedYear,
                            decoration: const InputDecoration(
                              labelText: 'Year',
                              border: OutlineInputBorder(),
                            ),
                            items: AppConstants.yearsList.map((year) {
                              return DropdownMenuItem(
                                value: year,
                                child: Text('$year'),
                              );
                            }).toList(),
                            onChanged: (value) {
                              setDialogState(() => selectedYear = value);
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            value: selectedDept,
                            decoration: const InputDecoration(
                              labelText: 'Dept',
                              border: OutlineInputBorder(),
                            ),
                            items: AppConstants.deptList.map((dept) {
                              return DropdownMenuItem(
                                value: dept,
                                child: Text(dept),
                              );
                            }).toList(),
                            onChanged: (value) {
                              setDialogState(() => selectedDept = value);
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // Skills
                    InkWell(
                      onTap: () {
                        showDialog(
                          context: context,
                          builder: (ctx) {
                            List<String> tempSkills = List.from(selectedSkills);
                            return StatefulBuilder(
                              builder: (ctx, setSkillState) {
                                return AlertDialog(
                                  title: const Text('Select Skills'),
                                  content: SingleChildScrollView(
                                    child: Wrap(
                                      spacing: 8,
                                      children: AppConstants.skillsList.map((skill) {
                                        return FilterChip(
                                          label: Text(skill),
                                          selected: tempSkills.contains(skill),
                                          onSelected: (selected) {
                                            setSkillState(() {
                                              if (selected) {
                                                tempSkills.add(skill);
                                              } else {
                                                tempSkills.remove(skill);
                                              }
                                            });
                                          },
                                        );
                                      }).toList(),
                                    ),
                                  ),
                                  actions: [
                                    TextButton(
                                      onPressed: () => Navigator.pop(ctx),
                                      child: const Text('Cancel'),
                                    ),
                                    ElevatedButton(
                                      onPressed: () {
                                        setDialogState(() {
                                          selectedSkills = tempSkills;
                                        });
                                        Navigator.pop(ctx);
                                      },
                                      child: const Text('Done'),
                                    ),
                                  ],
                                );
                              },
                            );
                          },
                        );
                      },
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          border: Border.all(color: Colors.grey),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.code, color: Colors.grey),
                            const SizedBox(width: 8),
                            Expanded(
                              child: selectedSkills.isEmpty
                                  ? const Text('Select Skills', style: TextStyle(color: Colors.grey))
                                  : Text(selectedSkills.join(', '), style: const TextStyle(fontSize: 12)),
                            ),
                            const Icon(Icons.arrow_forward_ios, size: 16),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: () {
                    if (nameController.text.trim().isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Name is required')),
                      );
                      return;
                    }

                    if (emailController.text.trim().isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Email is required')),
                      );
                      return;
                    }

                    if (!emailController.text.endsWith('@citchennai.net')) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Email must end with @citchennai.net')),
                      );
                      return;
                    }

                    setState(() {
                      _existingMembers.add({
                        'name': nameController.text.trim(),
                        'email': emailController.text.trim(),
                        'year': selectedYear,
                        'dept': selectedDept,
                        'skills': selectedSkills,
                        'photo': memberPhoto,
                      });
                    });

                    Navigator.pop(context);
                  },
                  child: const Text('Add'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _createTeam() async {
    if (!_formKey.currentState!.validate()) return;

    if (_neededSkills.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select at least one skill')),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final userId = _authService.currentUser?.id;
      if (userId == null) throw Exception('User not logged in');

      final maxMembers = int.parse(_teamSizeController.text);
      final lookingFor = int.parse(_lookingForController.text);
      final currentMembers = 1 + _existingMembers.length;

      // Validate
      if (currentMembers > maxMembers) {
        throw Exception('Current members (${currentMembers}) exceeds team size');
      }

      if (lookingFor >= maxMembers) {
        throw Exception('Looking for members must be less than team size');
      }

      // Upload team logo if selected
      String? teamLogoUrl;
      if (_teamLogo != null) {
        final tempTeamId = DateTime.now().millisecondsSinceEpoch.toString();
        teamLogoUrl = await _supabaseService.uploadTeamLogo(tempTeamId, _teamLogo!);
      }

      // Create team
      final team = TeamModel(
        id: '',
        teamName: _teamNameController.text.trim(),
        description: _descriptionController.text.trim(),
        leaderId: userId,
        neededSkills: _neededSkills.join(', '),
        maxMembers: maxMembers,
        lookingForMembers: lookingFor,
        teamLogo: teamLogoUrl,
        isOpen: true,
        createdAt: DateTime.now(),
      );

      final teamId = await _supabaseService.createTeamWithMembers(team, _existingMembers);

      if (teamId != null && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Team created successfully!'),
            backgroundColor: Colors.green,
          ),
        );

        // Clear form
        _teamNameController.clear();
        _descriptionController.clear();
        _teamSizeController.clear();
        _lookingForController.clear();
        setState(() {
          _neededSkills = [];
          _teamLogo = null;
          _existingMembers = [];
        });
      } else {
        throw Exception('Failed to create team');
      }
    } catch (e) {
      print('❌ Error creating team: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
        );
      }
    }

    setState(() => _isLoading = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Create Team'),
        backgroundColor: const Color(0xFF6366F1),
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Team Logo
              Center(
                child: GestureDetector(
                  onTap: _showImagePickerOptions,
                  child: Container(
                    width: 100,
                    height: 100,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.grey[200],
                      border: Border.all(color: const Color(0xFF6366F1), width: 3),
                    ),
                    child: ClipOval(
                      child: _teamLogo != null
                          ? Image.file(_teamLogo!, fit: BoxFit.cover)
                          : const Icon(Icons.groups, size: 40, color: Colors.grey),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              const Center(
                child: Text('Tap to add team logo', style: TextStyle(color: Colors.grey, fontSize: 12)),
              ),

              const SizedBox(height: 32),

              // Team Name
              TextFormField(
                controller: _teamNameController,
                decoration: InputDecoration(
                  labelText: 'Team Name *',
                  hintText: 'e.g., CodeCrafters',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  prefixIcon: const Icon(Icons.group),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Team name is required';
                  }
                  return null;
                },
              ),

              const SizedBox(height: 16),

              // Description
              TextFormField(
                controller: _descriptionController,
                maxLines: 4,
                decoration: InputDecoration(
                  labelText: 'Description',
                  hintText: 'Tell others about your team and goals...',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  prefixIcon: const Padding(
                    padding: EdgeInsets.only(bottom: 60),
                    child: Icon(Icons.description),
                  ),
                ),
              ),

              const SizedBox(height: 16),

              // Team Size and Looking For Row
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _teamSizeController,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: 'Team Size *',
                        hintText: '4',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        prefixIcon: const Icon(Icons.people),
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) return 'Required';
                        final num = int.tryParse(value);
                        if (num == null || num < 2 || num > 10) return '2-10';
                        return null;
                      },
                      onChanged: (value) => setState(() {}), // Trigger rebuild
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: _lookingForController,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: 'Looking For *',
                        hintText: '2',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        prefixIcon: const Icon(Icons.person_search),
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) return 'Required';
                        final num = int.tryParse(value);
                        if (num == null || num < 1) return 'Min 1';
                        return null;
                      },
                      onChanged: (value) => setState(() {}), // Trigger rebuild
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 8),
              if (_maxExistingMembers >= 0)
                Text(
                  'You can add up to $_maxExistingMembers existing member(s)',
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey[600],
                    fontStyle: FontStyle.italic,
                  ),
                ),

              const SizedBox(height: 16),

              // Skills Needed
              InkWell(
                onTap: _showSkillsDialog,
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.grey),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.code, color: Colors.grey),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _neededSkills.isEmpty
                            ? const Text('Select Skills Needed *', style: TextStyle(color: Colors.grey))
                            : Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: _neededSkills.map((skill) {
                            return Chip(
                              label: Text(skill, style: const TextStyle(fontSize: 12)),
                              backgroundColor: const Color(0xFF6366F1).withOpacity(0.2),
                              deleteIcon: const Icon(Icons.close, size: 16),
                              onDeleted: () {
                                setState(() => _neededSkills.remove(skill));
                              },
                            );
                          }).toList(),
                        ),
                      ),
                      const Icon(Icons.arrow_forward_ios, size: 16, color: Colors.grey),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 24),

              // Existing Members Section
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Existing Members (${_existingMembers.length}/$_maxExistingMembers)',
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  ElevatedButton.icon(
                    onPressed: _maxExistingMembers > 0 && _existingMembers.length < _maxExistingMembers
                        ? _showAddMemberDialog
                        : null,
                    icon: const Icon(Icons.person_add, size: 18),
                    label: const Text('Add'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF6366F1),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    ),
                  ),
                ],
              ),

              if (_existingMembers.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Center(
                    child: Text(
                      'No existing members added',
                      style: TextStyle(color: Colors.grey[600], fontSize: 14),
                    ),
                  ),
                )
              else
                ..._existingMembers.asMap().entries.map((entry) {
                  final index = entry.key;
                  final member = entry.value;
                  return Card(
                    margin: const EdgeInsets.only(top: 12),
                    child: ListTile(
                      leading: Container(
                        width: 50,
                        height: 50,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.grey[200],
                        ),
                        child: ClipOval(
                          child: member['photo'] != null
                              ? Image.file(member['photo'], fit: BoxFit.cover)
                              : Center(
                            child: Text(
                              member['name'][0].toUpperCase(),
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF6366F1),
                              ),
                            ),
                          ),
                        ),
                      ),
                      title: Text(member['name']),
                      subtitle: Text(
                        '${member['email']}\n${member['year'] ?? ""} ${member['dept'] ?? ""}\n${member['skills'].join(", ")}',
                        style: const TextStyle(fontSize: 11),
                      ),
                      isThreeLine: true,
                      trailing: IconButton(
                        icon: const Icon(Icons.delete, color: Colors.red),
                        onPressed: () {
                          setState(() => _existingMembers.removeAt(index));
                        },
                      ),
                    ),
                  );
                }),

              const SizedBox(height: 32),

              // Create Button
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton.icon(
                  onPressed: _isLoading ? null : _createTeam,
                  icon: _isLoading ? const SizedBox.shrink() : const Icon(Icons.add_circle),
                  label: _isLoading
                      ? const CircularProgressIndicator(color: Colors.white)
                      : const Text('Create Team', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF6366F1),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
