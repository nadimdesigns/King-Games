/// Sample data only. Nothing here is ever sent anywhere.
class SchoolClass {
  const SchoolClass(this.name, this.nameBn, this.students, this.teacher);
  final String name;
  final String nameBn;
  final int students;
  final String teacher;
}

class Student {
  const Student(this.id, this.name, this.roll, this.className);
  final int id;
  final String name;
  final int roll;
  final String className;
}

class AppNotice {
  const AppNotice(this.title, this.body, this.when, this.today);
  final String title;
  final String body;
  final String when;
  final bool today;
}

const classes = <SchoolClass>[
  SchoolClass('Play Group', 'প্লে গ্রুপ', 18, 'Rahima Akter'),
  SchoolClass('Nursery', 'নার্সারি', 24, 'Sabina Yasmin'),
  SchoolClass('Class 1', 'প্রথম শ্রেণি', 32, 'Karim Uddin'),
  SchoolClass('Class 2', 'দ্বিতীয় শ্রেণি', 30, 'Nasrin Sultana'),
  SchoolClass('Class 3', 'তৃতীয় শ্রেণি', 35, 'Habibur Rahman'),
  SchoolClass('Class 4', 'চতুর্থ শ্রেণি', 33, 'Farhana Islam'),
  SchoolClass('Class 5', 'পঞ্চম শ্রেণি', 38, 'Mahmud Hasan'),
  SchoolClass('Class 6', 'ষষ্ঠ শ্রেণি', 41, 'Shirin Akter'),
  SchoolClass('Class 7', 'সপ্তম শ্রেণি', 39, 'Jahangir Alam'),
  SchoolClass('Class 8', 'অষ্টম শ্রেণি', 36, 'Rokeya Begum'),
  SchoolClass('Class 9', 'নবম শ্রেণি', 44, 'Anwar Hossain'),
  SchoolClass('Class 10', 'দশম শ্রেণি', 42, 'Moushumi Khan'),
];

const _first = ['Rafi', 'Tanvir', 'Nusrat', 'Sadia', 'Imran', 'Mim', 'Arif', 'Tania', 'Sakib', 'Lamia', 'Fahim', 'Jannat', 'Rakib', 'Mahi', 'Shuvo', 'Puspita'];
const _last = ['Ahmed', 'Hossain', 'Khan', 'Rahman', 'Islam', 'Chowdhury', 'Akter', 'Sarker', 'Mia', 'Das'];

/// 240 students, spread over the classes, so a long list can be scrolled to judge smoothness.
final List<Student> students = List.generate(240, (i) {
  final c = classes[i % classes.length];
  return Student(i, '${_first[i % _first.length]} ${_last[(i * 7) % _last.length]}', (i ~/ classes.length) + 1, c.name);
});

const notices = <AppNotice>[
  AppNotice('Monthly fee reminder', 'Please collect November fees before the 10th.', '9:30 AM', true),
  AppNotice('Class 9 exam routine published', 'Half yearly exam starts on 14 December.', '8:05 AM', true),
  AppNotice('Holiday notice', 'The institute stays closed on Victory Day.', 'Yesterday', false),
  AppNotice('New student admitted', 'Rafi Ahmed joined Class 6.', 'Yesterday', false),
  AppNotice('Result published', 'Class 8 first term results are ready.', '3 days ago', false),
];
