/// Plain words for days and hours.
const weekdayNames = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
const _monthNames = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

String weekdayName(DateTime day) => weekdayNames[day.weekday - 1];

String greetingFor(DateTime now) => switch (now.hour) {
  >= 5 && < 12 => 'Good morning',
  >= 12 && < 18 => 'Good afternoon',
  _ => 'Good evening',
};

/// The seven days, Monday first, of the week [day] is in.
List<DateTime> weekOf(DateTime day) => [
  for (var i = 1; i <= 7; i++) DateTime(day.year, day.month, day.day - day.weekday + i),
];

/// A day as the memory keeps it: `YYYY-MM-DD`. Two of them compare as text the way days do.
String dayKey(DateTime day) =>
    '${day.year.toString().padLeft(4, '0')}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';

/// "Today", "Tomorrow", "Yesterday", or the day in full.
String dayWords(String key, DateTime now) {
  final day = DateTime.parse(key);
  for (final (words, away) in const [('Today', 0), ('Tomorrow', 1), ('Yesterday', -1)]) {
    if (key == dayKey(DateTime(now.year, now.month, now.day + away))) return words;
  }
  return fullDay(day, year: day.year != now.year);
}

String fullDay(DateTime day, {bool year = false}) =>
    '${weekdayName(day)}, ${day.day} ${_monthNames[day.month - 1]}${year ? ' ${day.year}' : ''}';

/// "November 2026".
String monthWords(DateTime month) => '${_monthNames[month.month - 1]} ${month.year}';

/// "1 November 2026".
String dateWords(DateTime day) => '${day.day} ${_monthNames[day.month - 1]} ${day.year}';
