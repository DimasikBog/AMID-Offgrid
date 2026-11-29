enum AppearanceCollection {
  nature('Природа'),
  minimal('Мінімалізм'),
  vivid('Яскраві'),
  heritage('Класичні');

  const AppearanceCollection(this.label);
  final String label;
}

class AppearancePreset {
  const AppearancePreset(
    this.id,
    this.name,
    this.description,
    this.seed,
    this.darkSurface,
    this.lightSurface,
    this.darkAccent,
    this.lightAccent, {
    this.radius = 14,
    this.collection = AppearanceCollection.nature,
  });
  final String id, name, description;
  final int seed, darkSurface, lightSurface, darkAccent, lightAccent;
  final double radius;
  final AppearanceCollection collection;
}

const appearancePresets = [
  AppearancePreset(
    'forest',
    'AMID · Природа',
    'Спокійні зелені кольори',
    0xff326550,
    0xff101b19,
    0xfff7f8f4,
    0xffb5e6c8,
    0xff265b45,
  ),
  AppearancePreset(
    'cyberpunk',
    'Кіберпанк',
    'Неон, графіт і чіткі кути',
    0xff007f86,
    0xff080e1a,
    0xffedf8fa,
    0xff5df2ed,
    0xff00676d,
    radius: 4,
    collection: AppearanceCollection.vivid,
  ),
  AppearancePreset(
    'classic',
    'Класика',
    'Теплий папір і темне чорнило',
    0xff4d5369,
    0xff1b1b24,
    0xfffaf5ea,
    0xffe3c99b,
    0xff293750,
    radius: 7,
    collection: AppearanceCollection.heritage,
  ),
  AppearancePreset(
    'ocean',
    'Океан',
    'Блакитний простір і свіже повітря',
    0xff1266a0,
    0xff0a1b2a,
    0xfff0f7fd,
    0xff91caff,
    0xff145d91,
  ),
  AppearancePreset(
    'midnight',
    'Опівніч',
    'Глибокий синій і срібло',
    0xff53669c,
    0xff0b1020,
    0xfff1f3fa,
    0xffb4c5ff,
    0xff3d5182,
    radius: 10,
    collection: AppearanceCollection.minimal,
  ),
  AppearancePreset(
    'sand',
    'Пустеля',
    'Пісок, глина й сонячні відтінки',
    0xff8e633a,
    0xff261d15,
    0xfffcf6e9,
    0xffedc38a,
    0xff79502b,
  ),
  AppearancePreset(
    'rose',
    'Сакура',
    'М’які рожеві й теплі сірі',
    0xff9c476c,
    0xff26171f,
    0xfffff3f7,
    0xffffb4cf,
    0xff913559,
    radius: 20,
    collection: AppearanceCollection.vivid,
  ),
  AppearancePreset(
    'mono',
    'Монохром',
    'Мінімум кольору, максимум ясності',
    0xff585858,
    0xff121212,
    0xfffafafa,
    0xffeeeeee,
    0xff252525,
    radius: 6,
    collection: AppearanceCollection.minimal,
  ),
  AppearancePreset(
    'ember',
    'Жар',
    'Теплий помаранчевий і темний метал',
    0xffa64422,
    0xff211612,
    0xfffff4ed,
    0xffffb18a,
    0xff9b3c1b,
    radius: 10,
    collection: AppearanceCollection.vivid,
  ),
  AppearancePreset(
    'lavender',
    'Лаванда',
    'Лілові відтінки й легкі поверхні',
    0xff7255a2,
    0xff1c1629,
    0xfff8f3ff,
    0xffd7baff,
    0xff67448f,
    radius: 18,
    collection: AppearanceCollection.vivid,
  ),
  AppearancePreset(
    'arctic',
    'Арктика',
    'Крижаний м’ятний і чисті лінії',
    0xff467b80,
    0xff101d21,
    0xfff1fafa,
    0xff9de0df,
    0xff245e64,
    radius: 10,
    collection: AppearanceCollection.minimal,
  ),
  AppearancePreset(
    'terminal',
    'Термінал',
    'Зелений фосфор на темному графіті',
    0xff41722c,
    0xff0d140e,
    0xfff4f8ee,
    0xffb1f078,
    0xff355d20,
    radius: 2,
    collection: AppearanceCollection.minimal,
  ),
  AppearancePreset(
    'atlas',
    'Атлас',
    'Пергамент, бордо й дух експедицій',
    0xff79464b,
    0xff22191a,
    0xfff8f0df,
    0xffeeb7ab,
    0xff76353d,
    radius: 5,
    collection: AppearanceCollection.heritage,
  ),
  AppearancePreset(
    'sunrise',
    'Світанок',
    'Абрикосове світло і теплий корал',
    0xffa55242,
    0xff271b21,
    0xfffff4e6,
    0xffffc69e,
    0xff87412d,
    radius: 24,
  ),
  AppearancePreset(
    'copper',
    'Мідь',
    'Матова бронза та глибокий камінь',
    0xff86634b,
    0xff1d1a18,
    0xfff6f1eb,
    0xffdeb397,
    0xff6e4b33,
    radius: 8,
    collection: AppearanceCollection.heritage,
  ),
  AppearancePreset(
    'cobalt',
    'Кобальт',
    'Електричний синій і строгі форми',
    0xff304dd2,
    0xff101528,
    0xfff3f5ff,
    0xffa5baff,
    0xff283db0,
    radius: 6,
    collection: AppearanceCollection.vivid,
  ),
  AppearancePreset(
    'olive',
    'Олива',
    'Шавлія, мох і природна рівновага',
    0xff626b38,
    0xff1a1e15,
    0xfff6f7ea,
    0xffd1dba3,
    0xff535d2b,
    radius: 18,
  ),
  AppearancePreset(
    'cherry',
    'Вишня',
    'Насичений рубін і м’який крем',
    0xff9a304c,
    0xff251319,
    0xfffff4ef,
    0xffffa6b4,
    0xff92213f,
    radius: 16,
    collection: AppearanceCollection.vivid,
  ),
];

AppearancePreset appearancePreset(String id) => appearancePresets.firstWhere(
  (preset) => preset.id == id,
  orElse: () => appearancePresets.first,
);

bool validThemeStyle(Object? value) =>
    appearancePresets.any((preset) => preset.id == value);

String checkedThemeStyle(Object? value) {
  if (!validThemeStyle(value)) {
    throw const FormatException('Невідомий стиль оформлення.');
  }
  return value as String;
}
