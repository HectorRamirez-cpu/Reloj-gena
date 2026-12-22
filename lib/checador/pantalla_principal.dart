// lib/checador/pantalla_principal.dart: elige la pantalla según el rol de tu acceso.
// Operador = chofer (flujo de checadas). Supervisor = monitor del administrador.

import 'package:flutter/material.dart';

import 'chofer.dart';
import 'monitor.dart';

class PantallaPrincipal extends StatelessWidget {
  final String nombre, correo, rol;
  final VoidCallback onLogout;
  const PantallaPrincipal({
    super.key,
    required this.nombre,
    required this.correo,
    required this.rol,
    required this.onLogout,
  });

  @override
  Widget build(BuildContext context) => rol == 'Supervisor'
      ? MonitorHome(nombre: nombre, onLogout: onLogout)
      : ChoferFlujo(nombre: nombre, correo: correo, onLogout: onLogout);
}
