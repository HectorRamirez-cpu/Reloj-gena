// lib/admin_rutas.dart: pestaña «Rutas guardadas» del monitor (solo administrador).
// Uso: SizedBox(height: 500, child: AdminRutas())

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import 'admin_mapa.dart' show Capa;

class Ruta {
  String nombre;
  final List<LatLng> puntos;
  Ruta(this.nombre, this.puntos);
}

// TODO: carga estas rutas de la tabla rutas y guarda los cambios con update, insert y delete.
// Las políticas del servidor solo lo permiten al administrador.
final rutas = <Ruta>[
  Ruta('Tlalnepantla a Tepatitlán', [
    LatLng(19.5400, -99.1950),
    LatLng(19.6000, -99.3500),
    LatLng(20.0000, -101.0000),
    LatLng(20.8200, -102.7600),
  ]),
  Ruta('Base Central a Terminal Norte', [
    LatLng(19.4326, -99.1332),
    LatLng(19.4420, -99.1370),
    LatLng(19.4511, -99.1402),
  ]),
];

class Recorrido {
  final String chofer, destino;
  final DateTime inicio, fin;
  final List<LatLng> puntos;
  const Recorrido(this.chofer, this.inicio, this.fin, this.destino, this.puntos);
}

// TODO: carga los recorridos reales: de cada Entrada al siguiente Destino del mismo chofer
// (tabla checadas), con sus puntos de la tabla recorridos.
final recorridos = <Recorrido>[
  Recorrido('Luis Ramírez', DateTime(2026, 12, 11, 6, 2), DateTime(2026, 12, 11, 8, 40),
      'Distribuidora López', [LatLng(19.4326, -99.1332), LatLng(19.4800, -99.1900), LatLng(19.5400, -99.1950)]),
  Recorrido('Ana Torres', DateTime(2026, 12, 11, 6, 15), DateTime(2026, 12, 11, 9, 5),
      'Comercial Sol', [LatLng(19.4326, -99.1332), LatLng(19.4100, -99.1700), LatLng(19.3800, -99.2000)]),
  Recorrido('Marco Díaz', DateTime(2026, 12, 10, 6, 40), DateTime(2026, 12, 10, 10, 20),
      'Abarrotes Norte', [LatLng(19.4326, -99.1332), LatLng(19.4700, -99.1200), LatLng(19.5100, -99.1000)]),
];

// TODO: carga los choferes de la tabla perfiles.
const choferes = ['Luis Ramírez', 'Ana Torres', 'Marco Díaz'];

class AdminRutas extends StatefulWidget {
  const AdminRutas({super.key});
  @override
  State<AdminRutas> createState() => _AdminRutasState();
}

class _AdminRutasState extends State<AdminRutas> {
  int sel = 0;
  final alertas = <String>[];
  // TODO: suscríbete a los cambios de la tabla alertas (Supabase Realtime) y agrega aquí
  // un texto como 'Luis Ramírez se desvió de la ruta X a las 10:42' con setState.

  Future<void> _renombrar(Ruta r) async {
    final c = TextEditingController(text: r.nombre);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: const Text('Nombre de la ruta'),
        content: TextField(controller: c, autofocus: true),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Guardar')),
        ],
      ),
    );
    if (ok == true && c.text.trim().isNotEmpty) {
      // TODO: update rutas set nombre = ... where id = ...
      setState(() => r.nombre = c.text.trim());
    }
  }

  String _hm(DateTime d) =>
      '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

  // El monitor elige un recorrido hecho (de la entrada al destino) y lo guarda como ruta.
  Future<void> _guardarRecorrido() async {
    final elegido = await showDialog<Recorrido>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Recorridos de la entrada al destino'),
        children: [
          for (final x in recorridos)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, x),
              child: Text('${x.chofer}, ${x.inicio.day}/${x.inicio.month} '
                  '${_hm(x.inicio)} a ${_hm(x.fin)}. Destino: ${x.destino}'),
            ),
        ],
      ),
    );
    if (elegido == null || !mounted) return;
    final c = TextEditingController(
        text: 'Ruta de ${elegido.chofer} ${elegido.inicio.day}/${elegido.inicio.month}');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: const Text('Nombre de la ruta'),
        content: TextField(controller: c, autofocus: true),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Guardar')),
        ],
      ),
    );
    if (ok != true || c.text.trim().isEmpty) return;
    // TODO: await supabase.rpc('guardar_ruta_desde_recorrido', params: {
    //   'p_chofer': <id del chofer>, 'p_desde': elegido.inicio.toIso8601String(),
    //   'p_hasta': elegido.fin.toIso8601String(), 'p_nombre': c.text.trim()});
    // y vuelve a cargar la tabla rutas.
    setState(() {
      rutas.add(Ruta(c.text.trim(), elegido.puntos));
      sel = rutas.length - 1;
    });
  }

  Future<void> _asignar(Ruta r) async {
    var chofer = choferes.first;
    var fecha = DateTime.now();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
        scrollable: true,
          title: Text('Asignar «${r.nombre}»'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            DropdownButton<String>(
              value: chofer,
              isExpanded: true,
              items: [for (final c in choferes) DropdownMenuItem(value: c, child: Text(c))],
              onChanged: (v) => setD(() => chofer = v!),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: () async {
                final f = await showDatePicker(
                    context: ctx,
                    initialDate: fecha,
                    firstDate: DateTime(2024),
                    lastDate: DateTime(2100));
                if (f != null) setD(() => fecha = f);
              },
              child: Text('${fecha.day}/${fecha.month}/${fecha.year}'),
            ),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Asignar')),
          ],
        ),
      ),
    );
    if (ok != true) return;
    // TODO: insert into asignaciones_ruta (ruta_id, chofer_id, fecha) values (...)
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Ruta asignada a $chofer.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = rutas.isEmpty ? null : rutas[sel.clamp(0, rutas.length - 1)];
    return Column(children: [
      if (alertas.isNotEmpty)
        Container(
          width: double.infinity,
          color: Colors.red.shade100,
          padding: const EdgeInsets.all(12),
          child: Text(alertas.join('\n'), style: TextStyle(color: Colors.red.shade900)),
        ),
      Expanded(
        child: LayoutBuilder(builder: (context, c) {
          final estrecho = c.maxWidth < 720;
          return Flex(direction: estrecho ? Axis.vertical : Axis.horizontal, children: [
          Expanded(
            child: r == null
                ? const Center(child: Text('No hay rutas guardadas.'))
                : FlutterMap(
                    key: ValueKey(r),
                    options: MapOptions(
                      initialCameraFit: CameraFit.coordinates(
                          coordinates: r.puntos, padding: const EdgeInsets.all(48)),
                    ),
                    children: [
                      TileLayer(
                        urlTemplate: Capa.calles.url,
                        userAgentPackageName: 'com.example.checador',
                      ),
                      PolylineLayer(polylines: [
                        Polyline(points: r.puntos, strokeWidth: 5, color: Colors.blue),
                      ]),
                      MarkerLayer(markers: [
                        Marker(
                            point: r.puntos.first,
                            child: const Icon(Icons.trip_origin, color: Colors.green)),
                        Marker(
                            point: r.puntos.last,
                            child: const Icon(Icons.flag, color: Colors.red)),
                      ]),
                      RichAttributionWidget(
                          attributions: [TextSourceAttribution(Capa.calles.atribucion)]),
                    ],
                  ),
          ),
          SizedBox(
            width: estrecho ? null : 340,
            height: estrecho ? 220 : null,
            child: ListView(children: [
              Padding(
                padding: const EdgeInsets.all(12),
                child: FilledButton.icon(
                  onPressed: _guardarRecorrido,
                  icon: const Icon(Icons.save_alt),
                  label: const Text('Guardar un recorrido como ruta'),
                ),
              ),
              for (final (i, x) in rutas.indexed)
                ListTile(
                  selected: x == r,
                  title: Text(x.nombre),
                  subtitle: Text('${x.puntos.length} puntos'),
                  onTap: () => setState(() => sel = i),
                  trailing: PopupMenuButton<String>(
                    onSelected: (v) {
                      if (v == 'nombre') _renombrar(x);
                      if (v == 'asignar') _asignar(x);
                      if (v == 'borrar') {
                        // TODO: delete from rutas where id = ...
                        setState(() => rutas.remove(x));
                      }
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 'nombre', child: Text('Cambiar nombre')),
                      PopupMenuItem(value: 'asignar', child: Text('Asignar a un chofer')),
                      PopupMenuItem(value: 'borrar', child: Text('Eliminar')),
                    ],
                  ),
                ),
            ]),
          ),
        ]);
        }),
      ),
    ]);
  }
}
