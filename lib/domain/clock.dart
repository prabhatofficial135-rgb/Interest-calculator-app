import 'local_date.dart';

/// Source of "now" so that business logic and tests are deterministic.
abstract class Clock {
  const Clock();
  DateTime now();
  LocalDate today() => LocalDate.fromDateTime(now());
}

class SystemClock extends Clock {
  const SystemClock();
  @override
  DateTime now() => DateTime.now();
}

class FixedClock extends Clock {
  final DateTime fixed;
  const FixedClock(this.fixed);
  @override
  DateTime now() => fixed;
}
