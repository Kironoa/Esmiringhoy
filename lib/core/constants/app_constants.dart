import 'package:flutter/material.dart';

class AppConstants {
  static const String appName = 'Our Plans';
  static const String tagline = 'Dream. Plan. Experience. Remember.';

  static const List<String> expenseCategories = [
    'Transportation',
    'Food',
    'Hotel',
    'Activities',
    'Shopping',
    'Tickets',
    'Other',
  ];

  static const List<Color> noteColors = [
    Color(0xFFFFF8E1),
    Color(0xFFFCE4EC),
    Color(0xFFE8F5E9),
    Color(0xFFE3F2FD),
    Color(0xFFF3E5F5),
    Color(0xFFFFF3E0),
  ];

  static const Color romanticRed = Color(0xFFD64550);
  static const Color romancePurple = Color(0xFF9B5DE5);
  static const Color romancePink = Color(0xFFF15BB5);

  static const Duration audioTimerInterval = Duration(milliseconds: 100);

  static const String musicApiKeyDefine = 'MUSIC_API_KEY';
}
