enum PlanStatus { planned, ongoing, completed, cancelled }

extension PlanStatusX on PlanStatus {
  String get label => switch (this) {
    PlanStatus.planned => 'Planned',
    PlanStatus.ongoing => 'Ongoing',
    PlanStatus.completed => 'Completed',
    PlanStatus.cancelled => 'Cancelled',
  };

  String get dbValue => name;

  static PlanStatus fromDb(String v) => PlanStatus.values.firstWhere(
    (s) => s.name == v,
    orElse: () => PlanStatus.planned,
  );
}
