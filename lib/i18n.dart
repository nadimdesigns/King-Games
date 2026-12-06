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
  'Edit': 'এডিট',
  'Delete': 'ডিলিট',
  'Cancel': 'বাতিল',
  'Phone': 'ফোন',
  'Guardian': 'অভিভাবক',
  'Address': 'ঠিকানা',
  'Name': 'নাম',
  'Class': 'ক্লাস',
  'Edit student': 'শিক্ষার্থী এডিট',
  'Change photo': 'ছবি বদলান',
  'Delete student?': 'শিক্ষার্থী ডিলিট করবেন?',
  'will move to the Recycle Bin. You can restore it later.': 'রিসাইকেল বিনে যাবে। পরে ফিরিয়ে আনতে পারবেন।',
  'Moved to Recycle Bin': 'রিসাইকেল বিনে সরানো হয়েছে',
  'Undo': 'ফিরিয়ে আনুন',
  'Recycle Bin': 'রিসাইকেল বিন',
  'Recycle Bin is empty': 'রিসাইকেল বিন খালি',
  'Restore': 'রিস্টোর',
  'Delete permanently': 'স্থায়ীভাবে ডিলিট',
  'Delete permanently?': 'স্থায়ীভাবে ডিলিট করবেন?',
  'and the photo will be removed for good. This cannot be undone.': 'ও ছবি চিরতরে মুছে যাবে। এটা ফেরানো যাবে না।',
  'Loading': 'লোড হচ্ছে',
  'Retry': 'আবার চেষ্টা',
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
  'ShikkhaLoy': 'শিক্ষালয়',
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
