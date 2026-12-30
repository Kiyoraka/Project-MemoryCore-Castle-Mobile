/// Plain words for days and hours.
const weekdayNames = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];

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
