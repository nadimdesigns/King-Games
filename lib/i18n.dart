import 'package:flutter/foundation.dart';

/// Two languages only (English / Bangla), same as the real SchoolZee app. Everything is local: no network, no database.
class Lang extends ChangeNotifier {
  bool _bn = false;
  bool get bn => _bn;
  void toggle() {
    _bn = !_bn;
    notifyListeners();
  }

  String t(String key) => (_bn ? _bnMap[key] : null) ?? key;
}

const Map<String, String> _bnMap = {
  'Home': 'হোম',
  'Classes': 'ক্লাস',
  'Students': 'শিক্ষার্থী',
  'Settings': 'সেটিংস',
  'All Classes': 'সব ক্লাস',
  'All Students': 'সব শিক্ষার্থী',
  'Attendance': 'উপস্থিতি',
  'Fee Collection': 'ফি আদায়',
  'Exam Routine': 'পরীক্ষার রুটিন',
  'Exam Result': 'পরীক্ষার ফল',
  'Notice Board': 'নোটিশ বোর্ড',
  'Notifications': 'নোটিফিকেশন',
  'Class Routine': 'ক্লাস রুটিন',
  'Subjects': 'বিষয়',
  'Welcome back': 'স্বাগতম',
  'Meridian Coaching Center': 'মেরিডিয়ান কোচিং সেন্টার',
  'Present': 'উপস্থিত',
  'Absent': 'অনুপস্থিত',
  'Save': 'সংরক্ষণ করুন',
  'Saved': 'সংরক্ষিত হয়েছে',
  'Roll': 'রোল',
  'Dark mode': 'ডার্ক মোড',
  'Language': 'ভাষা',
  'English': 'English',
  'Bangla': 'বাংলা',
  'Search students': 'শিক্ষার্থী খুঁজুন',
  'students': 'জন শিক্ষার্থী',
  'Collected this month': 'এই মাসে আদায়',
  'Due': 'বকেয়া',
  'Mark all present': 'সবাইকে উপস্থিত করুন',
  'Today': 'আজ',
  'Earlier': 'আগে',
  'Smooth UI preview': 'স্মুথ ইউআই প্রিভিউ',
  'No database, no internet: every screen runs on sample data.': 'কোনো ডাটাবেস বা ইন্টারনেট নেই: সব স্ক্রিন নমুনা ডেটায় চলে।',
};
