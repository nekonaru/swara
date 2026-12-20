import 'package:flutter_test/flutter_test.dart';
import 'package:swara/screens/wrapped_screen.dart';

// Guard: the recap year chips stay newest first. The current year is always
// offered, but it must land in order even when it has no plays yet.
void main() {
  test('current year without plays leads the chips', () {
    expect(recapYearChips([2024, 2023], 2025), [2025, 2024, 2023]);
  });

  test('current year with plays is not duplicated', () {
    expect(recapYearChips([2025, 2024, 2022], 2025), [2025, 2024, 2022]);
  });

  test('an out of order input is sorted descending', () {
    expect(recapYearChips([2023, 2025, 2024], 2025), [2025, 2024, 2023]);
  });

  test('empty history still offers the current year', () {
    expect(recapYearChips(const [], 2026), [2026]);
  });
}
