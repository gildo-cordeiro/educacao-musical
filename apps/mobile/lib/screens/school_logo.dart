import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

class SchoolLogo extends StatelessWidget {
  const SchoolLogo({super.key, required this.bytes, this.size = 48});

  final Uint8List? bytes;
  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        width: size,
        height: size,
        child: bytes == null
            ? ColoredBox(color: colors.surfaceContainerHigh, child: Icon(Icons.school, color: colors.primary))
            : Image.memory(
                bytes!,
                fit: BoxFit.cover,
                semanticLabel: 'Logo da escola',
                errorBuilder: (_, _, _) =>
                    ColoredBox(color: colors.surfaceContainerHigh, child: Icon(Icons.school, color: colors.primary)),
              ),
      ),
    );
  }
}
