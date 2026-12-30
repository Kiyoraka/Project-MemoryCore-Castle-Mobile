/// 12840 as "12,840".
String grouped(int number) => '$number'.replaceAllMapped(RegExp(r'(?<=\d)(?=(\d{3})+$)'), (_) => ',');
