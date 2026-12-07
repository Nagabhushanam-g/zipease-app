import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

/// UMP consent gate for Google Play builds. If consent cannot be checked,
/// ZipEase remains usable but does not request ads.
class AdConsent {
  static Future<bool> canLoadAds() async {
    final completed = Completer<void>();

    void finish() {
      if (!completed.isCompleted) completed.complete();
    }

    try {
      ConsentInformation.instance.requestConsentInfoUpdate(
        ConsentRequestParameters(),
        () {
          try {
            ConsentForm.loadAndShowConsentFormIfRequired((error) {
              if (error != null) {
                debugPrint('ZipEase: consent form unavailable: ${error.message}');
              }
              finish();
            });
          } catch (error) {
            debugPrint('ZipEase: cannot open consent form: $error');
            finish();
          }
        },
        (error) {
          debugPrint('ZipEase: consent update unavailable: ${error.message}');
          finish();
        },
      );

      await completed.future.timeout(const Duration(seconds: 25));
      return await ConsentInformation.instance.canRequestAds();
    } catch (error) {
      debugPrint('ZipEase: ads disabled (consent unavailable): $error');
      return false;
    }
  }

  static Future<bool> privacyOptionsRequired() async {
    try {
      return await ConsentInformation.instance
          .getPrivacyOptionsRequirementStatus() ==
          PrivacyOptionsRequirementStatus.required;
    } catch (_) {
      return false;
    }
  }

  static void showPrivacyOptions(void Function() onFinished) {
    ConsentForm.showPrivacyOptionsForm((error) {
      if (error != null) {
        debugPrint('ZipEase: privacy options unavailable: ${error.message}');
      }
      onFinished();
    });
  }
}
