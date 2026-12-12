import 'package:material_ui/material_ui.dart';

/// App icon drawn from the launcher asset, with rounded corners.
///
/// The image is decoded at the size it is shown, not at its 1024 px source.
class AppLogo extends StatelessWidget {
  final double size;

  const AppLogo({super.key, this.size = 32});

  @override
  Widget build(BuildContext context) {
    final pixelRatio = MediaQuery.devicePixelRatioOf(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(size * 0.22),
      child: Image.asset(
        'assets/icon/icon.png',
        width: size,
        height: size,
        cacheWidth: (size * pixelRatio).round(),
        filterQuality: FilterQuality.medium,
        excludeFromSemantics: true,
      ),
    );
  }
}
