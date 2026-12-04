import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import '../data/ad_policy.dart';
import '../state/ads_controller.dart';

final adsRouteObserver = RouteObserver<ModalRoute<void>>();

/// No placements currently use this widget. A placement needs an independent
/// policy review before supplying the explicit AdEligibility gates.
class PolicyBanner extends StatefulWidget {
  const PolicyBanner({
    super.key,
    required this.controller,
    required this.eligibility,
  });
  final AdsController controller;
  final AdEligibility eligibility;
  @override
  State<PolicyBanner> createState() => _PolicyBannerState();
}

class _PolicyBannerState extends State<PolicyBanner>
    with RouteAware, WidgetsBindingObserver {
  ModalRoute<void>? route;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final next = ModalRoute.of(context);
    if (route != next) {
      adsRouteObserver.unsubscribe(this);
      route = next;
      if (next != null) adsRouteObserver.subscribe(this, next);
      if (next?.isCurrent == true) {
        widget.controller.setScreen(widget.eligibility);
      }
    }
  }

  @override
  void didUpdateWidget(PolicyBanner old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) old.controller.deactivate();
    if (route?.isCurrent == true &&
        (old.controller != widget.controller ||
            old.eligibility != widget.eligibility)) {
      widget.controller.setScreen(widget.eligibility);
    }
  }

  @override
  void didPushNext() => widget.controller.deactivate();
  @override
  void didPopNext() => widget.controller.setScreen(widget.eligibility);
  @override
  void didPop() => widget.controller.deactivate();
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && route?.isCurrent == true) {
      widget.controller.setScreen(widget.eligibility);
    } else {
      widget.controller.deactivate();
    }
  }

  @override
  void dispose() {
    adsRouteObserver.unsubscribe(this);
    WidgetsBinding.instance.removeObserver(this);
    widget.controller.deactivate();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.controller,
    builder: (context, _) {
      final ad = widget.controller.banner;
      return widget.controller.visible && route?.isCurrent == true && ad != null
          ? SizedBox(
              width: ad.size.width.toDouble(),
              height: ad.size.height.toDouble(),
              child: AdWidget(ad: ad),
            )
          : const SizedBox.shrink();
    },
  );
}
