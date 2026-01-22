import 'package:flutter/material.dart';

class AppConstants {
  // Skills list for selection
  static const List<String> skillsList = [
    'Flutter',
    'React',
    'Node.js',
    'Python',
    'Java',
    'Machine Learning',
    'AI',
    'Blockchain',
    'UI/UX Design',
    'Backend',
    'Frontend',
    'DevOps',
    'Cloud',
    'Mobile Dev',
    'Web Dev',
    'Data Science',
  ];

  // Year options
  static const List<int> yearsList = [1, 2, 3, 4];

  // Gender options
  static const List<String> genderList = ['Male', 'Female', 'Other'];

  // Department options
  static const List<String> deptList = [
    'CSE',
    'IT',
    'ECE',
    'EEE',
    'MECH',
    'CIVIL',
    'CSBS',
    'AIDS',
    'AIML',
  ];

  // College email domain
  static const String collegeEmailDomain = '@citchennai.net';

  // Supabase instance getter
  static const String supabaseUrl = 'https://sjcoppshdpkicehlsdri.supabase.co';
  static const String supabaseAnonKey = 'sb_publishable_wvUbLEz-R7m_zCrTlz5sig_UiWy26VL';
}

// Custom colors
class AppColors {
  static const primaryGradient = LinearGradient(
    colors: [Color(0xFF6366F1), Color(0xFF8B5CF6)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const cardGradient = LinearGradient(
    colors: [Color(0xFFF3F4F6), Color(0xFFFFFFFF)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
}
