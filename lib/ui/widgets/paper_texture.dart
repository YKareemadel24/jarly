/// Static repeating paper-grain overlay used behind screen content in place
/// of expensive runtime blend layers.
library;

import 'package:flutter/material.dart';

class PaperTexture extends StatelessWidget {
  const PaperTexture({super.key});

  static const String assetPath = 'assets/images/paper-grain.png';

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.brightnessOf(context) == Brightness.dark;
    return IgnorePointer(
      child: ExcludeSemantics(
        child: Opacity(
          opacity: isDark ? 0.5 : 1.0,
          child: const DecoratedBox(
            decoration: BoxDecoration(
              image: DecorationImage(
                image: AssetImage(assetPath),
                repeat: ImageRepeat.repeat,
                alignment: Alignment.topLeft,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
