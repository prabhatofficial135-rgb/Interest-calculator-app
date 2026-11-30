import 'package:byaj_book/domain/date_span.dart';
import 'package:byaj_book/domain/local_date.dart';
import 'package:byaj_book/domain/rational.dart';
import 'package:flutter_test/flutter_test.dart';

LocalDate d(String iso) => LocalDate.parse(iso);
DateSpan span(String a, String b) => DateSpan.between(d(a), d(b));

void main() {
  group('LocalDate.addMonths (anchor day, clamp to month end)', () {
    test('31 Jan + 1 month = 28 Feb (non-leap) / 29 Feb (leap)', () {
      expect(d('2023-01-31').addMonths(1), d('2023-02-28'));
      expect(d('2024-01-31').addMonths(1), d('2024-02-29'));
    });
    test('31 Jan + 2 months = 31 Mar (anchor kept, not 28 Mar)', () {
      expect(d('2023-01-31').addMonths(2), d('2023-03-31'));
    });
    test('29 Feb 2024 + 12 months = 28 Feb 2025; + 48 months = 29 Feb 2028', () {
      expect(d('2024-02-29').addMonths(12), d('2025-02-28'));
      expect(d('2024-02-29').addMonths(48), d('2028-02-29'));
    });
    test('crosses year boundary', () {
      expect(d('2023-11-30').addMonths(3), d('2024-02-29'));
      expect(d('2023-12-15').addMonths(1), d('2024-01-15'));
    });
  });

  group('DateSpan.between', () {
    test('same date is zero', () {
      expect(span('2017-01-01', '2017-01-01'), DateSpan.zero);
      expect(span('2017-01-01', '2017-01-01').monthsFactor, Rational.zero);
    });

    test('Test C span: 01-Jan-2017 to 16-Jan-2017 = 0 m 15 d = 0.5 month', () {
      final s = span('2017-01-01', '2017-01-16');
      expect(s, const DateSpan(0, 0, 15));
      expect(s.monthsFactor, Rational.fromInt(1, 2));
    });

    test('exact year', () {
      expect(span('2017-01-01', '2018-01-01'), const DateSpan(1, 0, 0));
      expect(span('2017-01-01', '2018-01-01').monthsFactor, Rational.fromInt(12));
    });

    test('years, months and days', () {
      expect(span('2017-01-01', '2019-03-16'), const DateSpan(2, 2, 15));
      expect(span('2017-01-01', '2019-03-16').monthsFactor, Rational.fromInt(26 * 30 + 15, 30));
      expect(span('2020-05-10', '2020-06-09'), const DateSpan(0, 0, 30));
      expect(span('2020-05-10', '2020-06-10'), const DateSpan(0, 1, 0));
    });

    group('month-end start dates', () {
      test('31 Jan -> 28 Feb 2023 is one whole month', () {
        expect(span('2023-01-31', '2023-02-28'), const DateSpan(0, 1, 0));
      });
      test('31 Jan -> 29 Feb 2024 is one whole month; -> 28 Feb 2024 is 28 days', () {
        expect(span('2024-01-31', '2024-02-29'), const DateSpan(0, 1, 0));
        expect(span('2024-01-31', '2024-02-28'), const DateSpan(0, 0, 28));
      });
      test('31 Jan -> 1 Mar 2023 is 1 month 1 day (anchor 28 Feb)', () {
        expect(span('2023-01-31', '2023-03-01'), const DateSpan(0, 1, 1));
      });
      test('31 Jan -> 31 Mar 2023 is 2 months; 30 Mar is 1 month 30 days', () {
        expect(span('2023-01-31', '2023-03-31'), const DateSpan(0, 2, 0));
        expect(span('2023-01-31', '2023-03-30'), const DateSpan(0, 1, 30));
      });
      test('31 Mar -> 30 Apr and 31 Aug 2023 -> 29 Feb 2024 are whole months', () {
        expect(span('2023-03-31', '2023-04-30'), const DateSpan(0, 1, 0));
        expect(span('2023-08-31', '2024-02-29'), const DateSpan(0, 6, 0));
      });
    });

    group('leap years', () {
      test('29 Feb 2024 -> 28 Feb 2025 is one year; -> 1 Mar 2025 is 1 y 1 d', () {
        expect(span('2024-02-29', '2025-02-28'), const DateSpan(1, 0, 0));
        expect(span('2024-02-29', '2025-03-01'), const DateSpan(1, 0, 1));
      });
      test('28 Feb 2023 -> 29 Feb 2024 is 1 y 1 d', () {
        expect(span('2023-02-28', '2024-02-29'), const DateSpan(1, 0, 1));
      });
      test('leap year (366 days) is still exactly 12 months', () {
        expect(span('2024-01-01', '2025-01-01'), const DateSpan(1, 0, 0));
      });
      test('February days counted exactly in leap vs non-leap year', () {
        expect(span('2024-02-20', '2024-03-05'), const DateSpan(0, 0, 14));
        expect(span('2023-02-20', '2023-03-05'), const DateSpan(0, 0, 13));
        expect(span('2024-02-01', '2024-03-01'), const DateSpan(0, 1, 0));
      });
    });

    test('rejects a start date after the end date', () {
      expect(() => span('2018-01-02', '2018-01-01'), throwsArgumentError);
    });
  });

  test('LocalDate parse/format and validation', () {
    expect(d('2017-01-01').toDmy(), '01/01/2017');
    expect(d('2024-02-29').toIso(), '2024-02-29');
    expect(() => LocalDate(2023, 2, 29), throwsArgumentError);
    expect(() => LocalDate.parse('01-01-2017'), throwsFormatException);
  });
}
