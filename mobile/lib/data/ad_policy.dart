import 'package:flutter/foundation.dart';

/// Advertising decisions use rendered content metadata, never reading history.
class AdEligibility {
  const AdEligibility({
    required this.contentLanguages,
    this.rightsApproved = false,
    this.placementApproved = false,
    this.policyReviewed = false,
    this.audienceReviewed = false,
    this.hasContent = false,
    this.personal = false,
    this.placementKey = '',
  });
  final Set<String> contentLanguages;
  final String placementKey;
  final bool rightsApproved,
      placementApproved,
      policyReviewed,
      audienceReviewed,
      hasContent,
      personal;
  bool get _contentAllowed =>
      contentLanguages.length == 1 &&
      {'en', 'fr'}.contains(contentLanguages.single) &&
      rightsApproved &&
      hasContent &&
      !personal;
  bool get allowed =>
      _contentAllowed &&
      placementApproved &&
      policyReviewed &&
      audienceReviewed;

  /// Sample creatives in an explicitly enabled device-test build only.
  /// This does not grant policy/audience approval for monetization.
  bool get sampleAllowed => _contentAllowed && placementApproved;

  @override
  bool operator ==(Object other) =>
      other is AdEligibility &&
      setEquals(contentLanguages, other.contentLanguages) &&
      placementKey == other.placementKey &&
      rightsApproved == other.rightsApproved &&
      placementApproved == other.placementApproved &&
      policyReviewed == other.policyReviewed &&
      audienceReviewed == other.audienceReviewed &&
      hasContent == other.hasContent &&
      personal == other.personal;

  @override
  int get hashCode => Object.hash(
    Object.hashAllUnordered(contentLanguages),
    placementKey,
    rightsApproved,
    placementApproved,
    policyReviewed,
    audienceReviewed,
    hasContent,
    personal,
  );
}
