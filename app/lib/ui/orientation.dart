import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart' hide Card;

/// Screens narrower than this on their shortest side are phones.
const phoneShortestSide = 600.0;

/// Keeps phones upright. The table fits a phone on its side (issue #72),
/// but only with cards about half their upright size, so phones stay in
/// portrait; tablets, and foldables once unfolded, still rotate. Only the
/// Android and iOS apps are affected.
class PhoneOrientation extends StatefulWidget {
  final Widget child;
  const PhoneOrientation({super.key, required this.child});

  @override
  State<PhoneOrientation> createState() => _PhoneOrientationState();
}

class _PhoneOrientationState extends State<PhoneOrientation> {
  bool? _locked;

  static bool get _mobile =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  @override
  Widget build(BuildContext context) {
    if (_mobile) {
      final size = MediaQuery.sizeOf(context);
      // Zero before the first frame on some devices; wait for real metrics.
      if (!size.isEmpty) {
        final phone = size.shortestSide < phoneShortestSide;
        if (phone != _locked) {
          _locked = phone;
          SystemChrome.setPreferredOrientations(
            phone
                ? const [
                    DeviceOrientation.portraitUp,
                    DeviceOrientation.portraitDown,
                  ]
                : const [],
          );
        }
      }
    }
    return widget.child;
  }
}
