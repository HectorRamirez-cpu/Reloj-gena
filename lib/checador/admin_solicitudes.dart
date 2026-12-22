// lib/checador/admin_solicitudes.dart: solicitudes de los choferes para cancelar una entrada por error.
// Uso: SizedBox(height: 500, child: AdminSolicitudes())

import 'package:flutter/material.dart';

import 'admin_reportes.dart' show hhmm;
import 'responsive.dart';

class Solicitud {
  final String id, chofer, unidad, motivo;
  final DateTime entrada;
  String estado; // pendiente, aprobada o rechazada
  Solicitud(this.id, this.chofer, this.unidad, this.motivo, this.entrada, this.estado);
}

// TODO: carga la tabla solicitudes (la lee el administrador) y suscríbete a Realtime
// para recibir las nuevas al instante.
final solicitudes = <Solicitud>[
  Solicitud('s1', 'Luis Ramírez', 'Unidad 12',
      'Marqué la entrada por error, todavía estoy en casa.',
      DateTime(2026, 12, 11, 6, 2), 'pendiente'),
];

class AdminSolicitudes extends StatefulWidget {
  const AdminSolicitudes({super.key});
  @override
  State<AdminSolicitudes> createState() => _AdminSolicitudesState();
}

class _AdminSolicitudesState extends State<AdminSolicitudes> {
  void _resolver(Solicitud s, bool aprobar) {
    // TODO: await supabase.rpc('resolver_solicitud',
    //     params: {'p_id': s.id, 'p_aprobar': aprobar});
    // Al aprobar, el servidor anula la entrada y las paradas posteriores del chofer.
    setState(() => s.estado = aprobar ? 'aprobada' : 'rechazada');
  }

  @override
  Widget build(BuildContext context) {
    if (solicitudes.isEmpty) {
      return const Center(child: Text('No hay solicitudes.'));
    }
    return Centrado(
      ancho: 900,
      child: ListView(padding: const EdgeInsets.all(16), children: [
        for (final s in solicitudes)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${s.chofer}, ${s.unidad}',
                    style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 4),
                Text('Entrada a las ${hhmm(s.entrada)}'),
                Text(s.motivo),
                const SizedBox(height: 8),
                if (s.estado == 'pendiente')
                  OverflowBar(
                    alignment: MainAxisAlignment.end,
                    spacing: 8,
                    overflowSpacing: 8,
                    children: [
                      OutlinedButton(
                          onPressed: () => _resolver(s, false),
                          child: const Text('Rechazar')),
                      FilledButton(
                          onPressed: () => _resolver(s, true),
                          child: const Text('Aprobar')),
                    ],
                  )
                else
                  Chip(label: Text(s.estado)),
              ]),
            ),
          ),
      ]),
    );
  }
}
