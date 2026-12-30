/// The five obligatory prayers, in the order of the day. Their names are the ones the memory keeps.
enum Prayer {
  subuh('Subuh'),
  zohor('Zohor'),
  asar('Asar'),
  maghrib('Maghrib'),
  isyak('Isyak');

  const Prayer(this.label);

  final String label;
}
