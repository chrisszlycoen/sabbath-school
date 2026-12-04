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
  });
  final Set<String> contentLanguages;
  final bool rightsApproved,
      placementApproved,
      policyReviewed,
      audienceReviewed,
      hasContent,
      personal;
  bool get allowed =>
      contentLanguages.length == 1 &&
      {'en', 'fr'}.contains(contentLanguages.single) &&
      rightsApproved &&
      placementApproved &&
      policyReviewed &&
      audienceReviewed &&
      hasContent &&
      !personal;
}
