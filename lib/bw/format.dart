// Number / date formatting without the `intl` package (the app has no other need for it).

String groupInt(int n) {
  final s = n.abs().toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
    b.write(s[i]);
  }
  return n < 0 ? '-$b' : b.toString();
}

/// 57817.45 -> "57,817.45"
String money(double v, {int decimals = 2}) {
  final fixed = v.abs().toStringAsFixed(decimals);
  final parts = fixed.split('.');
  final whole = groupInt(int.parse(parts[0]));
  final out = decimals > 0 ? '$whole.${parts[1]}' : whole;
  return v < 0 && double.parse(fixed) != 0 ? '-$out' : out;
}

/// 5000 -> "৳5,000.00"
String bdt(double v, {int decimals = 2}) => '৳${money(v, decimals: decimals)}';

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// "22 Nov, 2026 09:15 PM"
String stamp(DateTime d) {
  final h12 = d.hour % 12 == 0 ? 12 : d.hour % 12;
  final mm = d.minute.toString().padLeft(2, '0');
  return '${d.day} ${_months[d.month - 1]}, ${d.year} ${h12.toString().padLeft(2, '0')}:$mm ${d.hour < 12 ? 'AM' : 'PM'}';
}
