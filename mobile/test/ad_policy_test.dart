import 'package:flutter_test/flutter_test.dart';
import 'package:rca_sda_mobile/data/ad_policy.dart';

void main() {
  AdEligibility screen(
    Set<String> languages, {
    bool personal = false,
    bool content = true,
    bool rights = true,
    bool placement = true,
    bool policy = true,
    bool audience = true,
  }) => AdEligibility(
    contentLanguages: languages,
    personal: personal,
    hasContent: content,
    rightsApproved: rights,
    placementApproved: placement,
    policyReviewed: policy,
    audienceReviewed: audience,
  );
  test(
    'only single supported rendered languages with every review gate are eligible',
    () {
      expect(screen({'en'}).allowed, isTrue);
      expect(screen({'fr'}).allowed, isTrue);
      for (final languages in [
        <String>{},
        {'rw'},
        {'sw'},
        {'en', 'rw'},
        {'en', 'fr'},
      ]) {
        expect(screen(languages).allowed, isFalse);
      }
      expect(screen({'en'}, personal: true).allowed, isFalse);
      expect(screen({'en'}, content: false).allowed, isFalse);
      expect(screen({'en'}, rights: false).allowed, isFalse);
      expect(screen({'en'}, placement: false).allowed, isFalse);
      expect(screen({'en'}, policy: false).allowed, isFalse);
      expect(screen({'en'}, audience: false).allowed, isFalse);
      expect(const AdEligibility(contentLanguages: {'en'}).allowed, isFalse);
    },
  );
}
