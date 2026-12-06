import 'data.dart';

class Student {
  const Student({
    required this.id,
    required this.name,
    required this.className,
    required this.roll,
    this.phone = '',
    this.guardian = '',
    this.address = '',
    this.avatarUrl,
    this.deletedAt,
  });

  final String id;
  final String name;
  final String className;
  final int roll;
  final String phone;
  final String guardian;
  final String address;

  /// An http(s) URL (Supabase Storage) or a local file path (no-backend mode); null = generated initials avatar.
  final String? avatarUrl;
  final DateTime? deletedAt;

  Student copyWith({
    String? name,
    String? className,
    int? roll,
    String? phone,
    String? guardian,
    String? address,
    Object? avatarUrl = _keep,
    Object? deletedAt = _keep,
  }) =>
      Student(
        id: id,
        name: name ?? this.name,
        className: className ?? this.className,
        roll: roll ?? this.roll,
        phone: phone ?? this.phone,
        guardian: guardian ?? this.guardian,
        address: address ?? this.address,
        avatarUrl: identical(avatarUrl, _keep) ? this.avatarUrl : avatarUrl as String?,
        deletedAt: identical(deletedAt, _keep) ? this.deletedAt : deletedAt as DateTime?,
      );

  /// Column names of the `ShikkhaLoy` table (see supabase/shikkhaloy.sql).
  factory Student.fromRow(Map<String, dynamic> r) => Student(
        id: r['id'] as String,
        name: (r['name'] ?? '') as String,
        className: (r['class_name'] ?? '') as String,
        roll: (r['roll'] ?? 0) as int,
        phone: (r['phone'] ?? '') as String,
        guardian: (r['guardian'] ?? '') as String,
        address: (r['address'] ?? '') as String,
        avatarUrl: r['avatar_url'] as String?,
        deletedAt: r['deleted_at'] == null ? null : DateTime.parse(r['deleted_at'] as String),
      );

  Map<String, dynamic> toRow() => {
        'name': name,
        'class_name': className,
        'roll': roll,
        'phone': phone,
        'guardian': guardian,
        'address': address,
        'avatar_url': avatarUrl,
        'deleted_at': deletedAt?.toUtc().toIso8601String(),
      };
}

const Object _keep = Object();

const _first = ['Rafi', 'Tanvir', 'Nusrat', 'Sadia', 'Imran', 'Mim', 'Arif', 'Tania', 'Sakib', 'Lamia', 'Fahim', 'Jannat', 'Rakib', 'Mahi', 'Shuvo', 'Puspita'];
const _last = ['Ahmed', 'Hossain', 'Khan', 'Rahman', 'Islam', 'Chowdhury', 'Akter', 'Sarker', 'Mia', 'Das'];

/// 120 sample students (no-backend mode) so a long list can be scrolled to judge smoothness.
List<Student> seedStudents() => List.generate(120, (i) {
      final name = '${_first[i % _first.length]} ${_last[(i * 7) % _last.length]}';
      return Student(
        id: 'seed-$i',
        name: name,
        className: classNames[i % classNames.length],
        roll: (i ~/ classNames.length) + 1,
        phone: '017${(10000000 + i * 7919).toString().padLeft(8, '0').substring(0, 8)}',
        guardian: '${_first[(i + 3) % _first.length]} ${_last[i % _last.length]}',
        address: 'House ${i + 1}, Road ${(i % 9) + 1}, Dhaka',
      );
    });
