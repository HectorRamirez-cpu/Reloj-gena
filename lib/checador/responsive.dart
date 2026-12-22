// lib/checador/responsive.dart: ayudas para que las pantallas se adapten al tamaño disponible.

import 'package:flutter/material.dart';

/// Centra el contenido y limita su ancho para que no se estire en pantallas grandes.
/// Incluye SafeArea para respetar muescas, esquinas y barras del sistema.
class Centrado extends StatelessWidget {
  final double ancho;
  final Widget child;
  const Centrado({super.key, this.ancho = 560, required this.child});

  @override
  Widget build(BuildContext context) => SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: ancho),
            child: child,
          ),
        ),
      );
}
