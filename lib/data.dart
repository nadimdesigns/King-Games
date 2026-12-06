/// Sample classes + the seed students used when no backend is configured. Nothing here is sent anywhere.
class SchoolClass {
  const SchoolClass(this.name, this.nameBn, this.students, this.teacher);
  final String name;
  final String nameBn;
  final int students;
  final String teacher;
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

const classNames = [
  'Play Group', 'Nursery', 'Class 1', 'Class 2', 'Class 3', 'Class 4',
  'Class 5', 'Class 6', 'Class 7', 'Class 8', 'Class 9', 'Class 10',
];

const notices = <AppNotice>[
  AppNotice('Monthly fee reminder', 'Please collect November fees before the 10th.', '9:30 AM', true),
  AppNotice('Class 9 exam routine published', 'Half yearly exam starts on 14 December.', '8:05 AM', true),
  AppNotice('Holiday notice', 'The institute stays closed on Victory Day.', 'Yesterday', false),
  AppNotice('New student admitted', 'Rafi Ahmed joined Class 6.', 'Yesterday', false),
  AppNotice('Result published', 'Class 8 first term results are ready.', '3 days ago', false),
];
