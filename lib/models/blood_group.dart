/// ABO/Rh blood groups with red-cell compatibility rules.
enum BloodGroup {
  aPos('A+'),
  aNeg('A-'),
  bPos('B+'),
  bNeg('B-'),
  abPos('AB+'),
  abNeg('AB-'),
  oPos('O+'),
  oNeg('O-');

  const BloodGroup(this.label);

  /// Stored in Firestore exactly as shown to users (e.g. "A+").
  final String label;

  static BloodGroup? tryParse(Object? value) {
    if (value is! String) return null;
    for (final group in values) {
      if (group.label == value) return group;
    }
    return null;
  }

  /// Groups whose red cells this group can safely receive.
  List<BloodGroup> get canReceiveFrom => switch (this) {
    oNeg => const [oNeg],
    oPos => const [oPos, oNeg],
    aNeg => const [aNeg, oNeg],
    aPos => const [aPos, aNeg, oPos, oNeg],
    bNeg => const [bNeg, oNeg],
    bPos => const [bPos, bNeg, oPos, oNeg],
    abNeg => const [abNeg, aNeg, bNeg, oNeg],
    abPos => BloodGroup.values,
  };

  bool canDonateTo(BloodGroup recipient) =>
      recipient.canReceiveFrom.contains(this);
}
