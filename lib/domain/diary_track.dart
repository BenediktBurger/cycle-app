/// Which diary entry items the user tracks, and whether each one's entry
/// options appear on the Tagebuch form at all ("Was aufzeichnen" settings
/// card). Hiding is view-only: the form still loads and saves a stored
/// day's values for a hidden item (lib/ui/diary.dart).
///
/// One value for the whole family, one JSON map under one settings key:
/// a later item joins by adding one enum value, one field and one decoder
/// default here; a sub-option (like [DiaryTrack.sexContraception]) adds the
/// field and its default only. A stored map missing a later-added key
/// decodes to the new item's default; unknown item keys are ignored.
enum DiaryItem { temperature, mucus, cervix, sex, pain }

final class DiaryTrack {
  const DiaryTrack({
    this.temperature = true,
    this.mucus = true,
    this.cervix = false,
    this.sex = true,
    this.sexContraception = false,
    this.pain = true,
  });

  static const DiaryTrack defaults = DiaryTrack();

  final bool temperature;
  final bool mucus;
  final bool cervix;
  final bool sex;

  /// Whether the sex section also offers the contraception (O) timing row.
  /// A sub-option of [sex]: turning sex off leaves the value stored, and the
  /// settings switch is only editable while sex is on.
  final bool sexContraception;

  final bool pain;

  bool isTracked(DiaryItem item) => switch (item) {
    DiaryItem.temperature => temperature,
    DiaryItem.mucus => mucus,
    DiaryItem.cervix => cervix,
    DiaryItem.sex => sex,
    DiaryItem.pain => pain,
  };

  DiaryTrack _copy({
    bool? temperature,
    bool? mucus,
    bool? cervix,
    bool? sex,
    bool? sexContraception,
    bool? pain,
  }) => DiaryTrack(
    temperature: temperature ?? this.temperature,
    mucus: mucus ?? this.mucus,
    cervix: cervix ?? this.cervix,
    sex: sex ?? this.sex,
    sexContraception: sexContraception ?? this.sexContraception,
    pain: pain ?? this.pain,
  );

  /// A copy with exactly one item's tracking flipped — the write the
  /// settings card's switches issue. The sex contraception sub-option is
  /// carried over in every branch.
  DiaryTrack withTracked(DiaryItem item, bool tracked) => switch (item) {
    DiaryItem.temperature => _copy(temperature: tracked),
    DiaryItem.mucus => _copy(mucus: tracked),
    DiaryItem.cervix => _copy(cervix: tracked),
    DiaryItem.sex => _copy(sex: tracked),
    DiaryItem.pain => _copy(pain: tracked),
  };

  /// Flips the sex contraception sub-option alone (the dependent settings
  /// switch).
  DiaryTrack withSexContraception(bool tracked) =>
      _copy(sexContraception: tracked);

  /// JSON-map form for the generic settings store (the exact shape the
  /// app_settings column holds).
  Map<String, Object?> toJson() => {
    for (final item in DiaryItem.values) item.name: isTracked(item),
    'sexContraception': sexContraception,
  };

  /// Restores a track map stored under [toJson]'s shape. Never throws:
  /// missing or mistyped items fall back item-by-item to their defaults,
  /// unknown keys (a newer app version's items) are ignored.
  static DiaryTrack fromJson(Map<String, Object?> json) => DiaryTrack(
    temperature: _boolOr(json['temperature'], true),
    mucus: _boolOr(json['mucus'], true),
    cervix: _boolOr(json['cervix'], false),
    sex: _boolOr(json['sex'], true),
    sexContraception: _boolOr(json['sexContraception'], false),
    pain: _boolOr(json['pain'], true),
  );

  static bool _boolOr(Object? value, bool fallback) =>
      value is bool ? value : fallback;

  @override
  bool operator ==(Object other) =>
      other is DiaryTrack &&
      other.temperature == temperature &&
      other.mucus == mucus &&
      other.cervix == cervix &&
      other.sex == sex &&
      other.sexContraception == sexContraception &&
      other.pain == pain;

  @override
  int get hashCode =>
      Object.hash(temperature, mucus, cervix, sex, sexContraception, pain);
}
