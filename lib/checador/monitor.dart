// lib/checador/monitor.dart: monitor del administrador (rol Supervisor).
// Se adapta al ancho: menú lateral extendido (monitor grande), menú lateral compacto
// (laptop o tableta) y menú deslizable (celular). Los reportes en PDF solo se muestran en escritorio.

import 'package:flutter/material.dart';

import 'admin_geocercas.dart';
import 'admin_mapa.dart';
import 'admin_reporte_horarios.dart';
import 'admin_reportes.dart';
import 'admin_rutas.dart';
import 'admin_solicitudes.dart';

class MonitorHome extends StatefulWidget {
  final String nombre;
  final VoidCallback onLogout;
  const MonitorHome({super.key, required this.nombre, required this.onLogout});
  @override
  State<MonitorHome> createState() => _MonitorHomeState();
}

class _MonitorHomeState extends State<MonitorHome> {
  int indice = 0;

  late final secciones = <(String, IconData, Widget)>[
    ('Paradas', Icons.place, MapaParadas(paradas: paradasEjemplo)),
    ('Geocercas', Icons.radar, const AdminGeocercas()),
    ('Rutas', Icons.route, const AdminRutas()),
    ('Solicitudes', Icons.mark_email_unread, const AdminSolicitudes()),
    ('Reportes', Icons.picture_as_pdf, const AdminReportes()),
    ('Horarios', Icons.schedule, const AdminReporteHorarios()),
  ];

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, c) {
        final contenido = IndexedStack(
          index: indice,
          children: [for (final s in secciones) s.$3],
        );
        final salir = IconButton(
          tooltip: 'Cerrar sesión (${widget.nombre})',
          onPressed: widget.onLogout,
          icon: const Icon(Icons.exit_to_app),
        );

        // Celular, o ventana muy baja: barra superior y menú deslizable.
        if (c.maxWidth < 600 || c.maxHeight < 480) {
          return Scaffold(
            appBar: AppBar(title: Text(secciones[indice].$1), actions: [salir]),
            drawer: NavigationDrawer(
              selectedIndex: indice,
              onDestinationSelected: (i) {
                setState(() => indice = i);
                Navigator.pop(context);
              },
              children: [
                const SizedBox(height: 12),
                for (final s in secciones)
                  NavigationDrawerDestination(icon: Icon(s.$2), label: Text(s.$1)),
              ],
            ),
            body: SafeArea(child: contenido),
          );
        }

        // Tableta, laptop y monitor: menú lateral. Con 1000 px o más se muestra extendido.
        final extendido = c.maxWidth >= 1000;
        return Scaffold(
          body: SafeArea(
            child: Row(children: [
              NavigationRail(
                selectedIndex: indice,
                extended: extendido,
                labelType: extendido
                    ? NavigationRailLabelType.none
                    : NavigationRailLabelType.all,
                onDestinationSelected: (i) => setState(() => indice = i),
                destinations: [
                  for (final s in secciones)
                    NavigationRailDestination(icon: Icon(s.$2), label: Text(s.$1)),
                ],
                trailing: Expanded(
                  child: Align(
                    alignment: Alignment.bottomCenter,
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: salir,
                    ),
                  ),
                ),
              ),
              const VerticalDivider(width: 1),
              Expanded(child: contenido),
            ]),
          ),
        );
      });
}
