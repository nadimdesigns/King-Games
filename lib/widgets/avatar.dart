import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../tokens.dart';

import '../student.dart';

/// The student's photo (Supabase URL or a local file), or a soft coloured initials circle when there is none.
class StudentAvatar extends StatelessWidget {
  const StudentAvatar(this.s, {super.key, this.radius = 22});
  final Student s;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final _ = Theme.of(context); // rebuild when light/dark changes (colours come from tokens.dart)
    final url = s.avatarUrl;
    ImageProvider? img;
    if (url != null && url.isNotEmpty) {
      img = url.startsWith('http') ? NetworkImage(url) : FileImage(File(url));
    }
    return CircleAvatar(
      radius: radius,
      backgroundColor: T.accent,
      foregroundImage: img,
      child: Text(s.name.isEmpty ? '?' : s.name[0].toUpperCase(), style: TextStyle(fontSize: radius * 0.8, fontWeight: FontWeight.w700, color: T.primary)),
    );
  }
}
