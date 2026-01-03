import 'package:flutter/cupertino.dart';
import 'package:lottie/lottie.dart';
import 'package:safar_cash/core/gen/assets.gen.dart';

Future<LottieComposition?> customDecoder(List<int> bytes) async {
  // Some Lottie assets are zipped (with animations/...) and some are plain JSON.
  // Guard against empty bytes to avoid RangeError and gracefully fall back.
  if (bytes.isEmpty) return null;

  try {
    // Zip path first, with custom picker to prefer files under animations/.
    final fromZip = await LottieComposition.decodeZip(
      bytes,
      filePicker: (files) => files.firstWhere(
        (f) => f.name.startsWith('animations/') && f.name.endsWith('.json'),
        orElse: () => files.firstWhere((f) => f.name.endsWith('.json')),
      ),
    );
    if (fromZip != null) return fromZip;
  } catch (_) {
    // Ignore and try JSON fallback below.
  }

  // Fallback: parse plain JSON bytes (covers non-zip assets).
  try {
    return LottieComposition.parseJsonBytes(bytes);
  } catch (_) {
    return null;
  }
}

class ButtonLoading extends StatelessWidget {
  final double size;
  const ButtonLoading({super.key, this.size = 40});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Lottie.asset(
        Assets.lottie.buttonLoading,
        decoder: customDecoder,
        width: size,
        height: size,
        fit: BoxFit.cover,
      ),
    );
  }
}
