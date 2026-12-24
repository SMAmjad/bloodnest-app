import 'package:bloodnest/models/blood_group.dart';
import 'package:bloodnest/models/enums.dart';
import 'package:bloodnest/models/user_profile.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('BloodGroup compatibility', () {
    test('O- is the universal donor', () {
      for (final recipient in BloodGroup.values) {
        expect(
          BloodGroup.oNeg.canDonateTo(recipient),
          isTrue,
          reason: '$recipient',
        );
      }
    });

    test('AB+ is the universal recipient', () {
      expect(
        BloodGroup.abPos.canReceiveFrom.toSet(),
        BloodGroup.values.toSet(),
      );
    });

    test('O- can only receive O-', () {
      expect(BloodGroup.oNeg.canReceiveFrom, [BloodGroup.oNeg]);
    });

    test('Rh+ blood is never given to Rh- recipients', () {
      const positives = [
        BloodGroup.aPos,
        BloodGroup.bPos,
        BloodGroup.abPos,
        BloodGroup.oPos,
      ];
      const negatives = [
        BloodGroup.aNeg,
        BloodGroup.bNeg,
        BloodGroup.abNeg,
        BloodGroup.oNeg,
      ];
      for (final donor in positives) {
        for (final recipient in negatives) {
          expect(
            donor.canDonateTo(recipient),
            isFalse,
            reason: '$donor -> $recipient',
          );
        }
      }
    });

    test('A and B are not interchangeable', () {
      expect(BloodGroup.aPos.canDonateTo(BloodGroup.bPos), isFalse);
      expect(BloodGroup.bNeg.canDonateTo(BloodGroup.aNeg), isFalse);
    });

    test('labels round-trip', () {
      for (final g in BloodGroup.values) {
        expect(BloodGroup.tryParse(g.label), g);
      }
      expect(BloodGroup.tryParse('X+'), isNull);
    });
  });

  group('Donor eligibility', () {
    UserProfile donor(DateTime? last) => UserProfile(
      uid: 'u',
      name: 'Test Donor',
      role: UserRole.donor,
      phone: '03001234567',
      lastDonationAt: last,
    );

    test('never donated is eligible', () {
      expect(donor(null).isEligibleToDonate, isTrue);
    });

    test('donated 30 days ago is not eligible', () {
      final d = donor(DateTime.now().subtract(const Duration(days: 30)));
      expect(d.isEligibleToDonate, isFalse);
    });

    test('donated 91 days ago is eligible', () {
      final d = donor(DateTime.now().subtract(const Duration(days: 91)));
      expect(d.isEligibleToDonate, isTrue);
    });
  });

  test('hospital compatible stock counts only compatible groups', () {
    const hospital = UserProfile(
      uid: 'h',
      name: 'City Hospital',
      role: UserRole.hospital,
      phone: '021',
      inventory: {BloodGroup.aPos: 3, BloodGroup.oNeg: 2, BloodGroup.bPos: 5},
    );
    expect(hospital.compatibleStockFor(BloodGroup.aPos), 5); // A+ and O-
    expect(hospital.compatibleStockFor(BloodGroup.oNeg), 2);
    expect(hospital.totalStock, 10);
  });
}
