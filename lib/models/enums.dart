enum UserRole {
  patient('Patient'),
  donor('Donor'),
  hospital('Hospital');

  const UserRole(this.label);
  final String label;

  static UserRole parse(Object? value) =>
      values.firstWhere((r) => r.name == value, orElse: () => UserRole.patient);
}

enum Gender {
  male('Male'),
  female('Female'),
  other('Other');

  const Gender(this.label);
  final String label;

  static Gender? tryParse(Object? value) {
    for (final g in values) {
      if (g.name == value) return g;
    }
    return null;
  }
}

enum Urgency {
  low('Low'),
  medium('Medium'),
  high('High');

  const Urgency(this.label);
  final String label;

  static Urgency parse(Object? value) =>
      values.firstWhere((u) => u.name == value, orElse: () => Urgency.medium);
}

enum RequestStatus {
  pending('Pending'),
  matched('Matched'),
  completed('Completed'),
  cancelled('Cancelled');

  const RequestStatus(this.label);
  final String label;

  bool get isActive => this == pending || this == matched;

  static RequestStatus parse(Object? value) => values.firstWhere(
    (s) => s.name == value,
    orElse: () => RequestStatus.pending,
  );
}
