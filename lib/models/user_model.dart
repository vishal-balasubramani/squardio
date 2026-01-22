class UserModel {
  final String id;
  final String email;
  final String name;
  final int? year;
  final String? gender;
  final String? dept;
  final String? bio;
  final String? profilePic;
  final String? linkedin;
  final String? github;
  final String? skills;

  UserModel({
    required this.id,
    required this.email,
    required this.name,
    this.year,
    this.gender,
    this.dept,
    this.bio,
    this.profilePic,
    this.linkedin,
    this.github,
    this.skills,
  });

  factory UserModel.fromJson(Map<String, dynamic> json) {
    return UserModel(
      id: json['id'],
      email: json['email'],
      name: json['name'],
      year: json['year'],
      gender: json['gender'],
      dept: json['dept'],
      bio: json['bio'],
      profilePic: json['profile_pic'],
      linkedin: json['linkedin'],
      github: json['github'],
      skills: json['skills'],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'email': email,
      'name': name,
      'year': year,
      'gender': gender,
      'dept': dept,
      'bio': bio,
      'profile_pic': profilePic,
      'linkedin': linkedin,
      'github': github,
      'skills': skills,
    };
  }

  List<String> get skillsList {
    if (skills == null || skills!.isEmpty) return [];
    return skills!.split(',').map((s) => s.trim()).toList();
  }
}
