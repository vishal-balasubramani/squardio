class TeamModel {
  final String id;
  final String teamName;
  final String? description;
  final String leaderId;
  final String? neededSkills;
  final int maxMembers;
  final int? lookingForMembers;
  final String? teamLogo;
  final bool isOpen;
  final String hackathonName;
  final String status;
  final DateTime createdAt;
  final int currentMembers;

  TeamModel({
    required this.id,
    required this.teamName,
    this.description,
    required this.leaderId,
    required this.hackathonName,
    this.neededSkills,
    this.maxMembers = 4,
    this.lookingForMembers,
    this.teamLogo,
    this.isOpen = true,
    this.status = 'open',
    required this.createdAt,
    this.currentMembers = 1,
  });

  factory TeamModel.fromJson(Map<String, dynamic> json) {
    return TeamModel(
      id: json['id'],
      teamName: json['team_name'],
      description: json['description'],
      leaderId: json['leader_id'],
      hackathonName: json['hackathon_name'] ?? '',
      neededSkills: json['needed_skills'],
      maxMembers: json['max_members'] ?? 4,
      lookingForMembers: json['looking_for_members'],
      teamLogo: json['team_logo'],
      isOpen: json['is_open'] ?? true,
      status: json['status'] ?? 'open',
      createdAt: DateTime.parse(json['created_at']),
      currentMembers: json['current_members'] ?? 1,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'team_name': teamName,
      'description': description,
      'leader_id': leaderId,
      'hackathon_name': hackathonName,
      'needed_skills': neededSkills,
      'max_members': maxMembers,
      'looking_for_members': lookingForMembers,
      'team_logo': teamLogo,
      'is_open': isOpen,
      'status': status,
    };
  }

  List<String> get skillsList {
    if (neededSkills == null || neededSkills!.isEmpty) return [];
    return neededSkills!.split(',').map((s) => s.trim()).toList();
  }

  bool get hasVacancy => currentMembers < maxMembers && isOpen;

  int get vacantSpots => maxMembers - currentMembers;

  bool get isCompleted => status == 'completed';
}
