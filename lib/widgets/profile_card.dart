import 'package:flutter/material.dart';
import '../models/user_model.dart';

class ProfileCard extends StatelessWidget {
  final UserModel user;

  const ProfileCard({
    super.key,
    required this.user,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: const Color(0xFF6366F1),
          child: user.profilePic != null
              ? ClipOval(
            child: Image.network(
              user.profilePic!,
              fit: BoxFit.cover,
            ),
          )
              : Text(
            user.name[0].toUpperCase(),
            style: const TextStyle(color: Colors.white),
          ),
        ),
        title: Text(
          user.name,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(
          user.year != null ? 'Year ${user.year}' : user.email,
          style: TextStyle(fontSize: 12, color: Colors.grey[600]),
        ),
        trailing: user.skillsList.isNotEmpty
            ? Chip(
          label: Text(
            user.skillsList.first,
            style: const TextStyle(fontSize: 11),
          ),
          backgroundColor: const Color(0xFF6366F1).withOpacity(0.2),
        )
            : null,
      ),
    );
  }
}
