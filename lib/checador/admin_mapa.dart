// Panel de administrador: mapa de paradas con tres capas (calles, relieve y satélite).
//
// pubspec.yaml (dependencies):
//   flutter_map: ^7.0.2
//   latlong2: ^0.9.1
//
// macOS: activa com.apple.security.network.client en los archivos .entitlements.
// Cambia userAgentPackageName por el identificador real de tu app.
// Los servidores públicos de mapas son para uso ligero y exigen la atribución
// (ya incluida). Para producción conviene un proveedor propio (MapTiler, Stadia,
// Thunderforest) que ofrece calles, relieve y satélite con clave de API.

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

class Parada {
  final String chofer, unidad, motivo;
  final DateTime hora;
  final LatLng punto;
  const Parada(this.chofer, this.unidad, this.motivo, this.hora, this.punto);
}

// TODO: reemplaza estos datos con la consulta a la base de datos
// (tabla checadas, tipo = 'parada').
final paradasEjemplo = <Parada>[
  Parada('Luis Ramírez', 'Unidad 12', 'Carga de combustible',
      DateTime(2026, 12, 11, 9, 10), const LatLng(19.4511, -99.1402)),
  Parada('Ana Torres', 'Unidad 07', 'Falla en llanta',
      DateTime(2026, 12, 11, 10, 25), const LatLng(19.4020, -99.1700)),
  Parada('Marco Díaz', 'Unidad 03', 'Comida',
      DateTime(2026, 12, 11, 12, 30), const LatLng(19.4402, -99.1203)),
];

enum Capa {
  calles('Calles', 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
      '© OpenStreetMap contributors', 19),
  relieve('Relieve', 'https://tile.opentopomap.org/{z}/{x}/{y}.png',
      '© OpenStreetMap contributors, SRTM. Mapa: © OpenTopoMap (CC-BY-SA)', 17),
  satelite(
      'Satélite',
      'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}',
      'Tiles © Esri',
      19);

  final String nombre, url, atribucion;
  final int maxZoom;
  const Capa(this.nombre, this.url, this.atribucion, this.maxZoom);
}

// Uso: SizedBox(height: 400, child: MapaParadas(paradas: paradasEjemplo))
class MapaParadas extends StatefulWidget {
  final List<Parada> paradas;
  final bool paraReporte; // true: pines numerados y sin selector de capas (para el PDF)
  const MapaParadas({super.key, required this.paradas, this.paraReporte = false});
  @override
  State<MapaParadas> createState() => _MapaParadasState();
}

class _MapaParadasState extends State<MapaParadas> {
  Capa capa = Capa.calles;

  @override
  Widget build(BuildContext context) {
    final paradas = widget.paradas;
    if (paradas.isEmpty) {
      return const Center(child: Text('No hay paradas para mostrar.'));
    }
    final puntos = paradas.map((p) => p.punto).toList();
    return Stack(children: [
      FlutterMap(
        options: MapOptions(
          initialCenter: puntos.first,
          initialZoom: 14,
          initialCameraFit: puntos.length > 1
              ? CameraFit.coordinates(
                  coordinates: puntos, padding: const EdgeInsets.all(48))
              : null,
        ),
        children: [
          TileLayer(
            key: ValueKey(capa),
            urlTemplate: capa.url,
            maxNativeZoom: capa.maxZoom,
            userAgentPackageName: 'com.example.checador',
          ),
          MarkerLayer(markers: [
            for (final (i, p) in paradas.indexed)
              Marker(
                point: p.punto,
                width: 44,
                height: 44,
                alignment: Alignment.topCenter,
                child: GestureDetector(
                  onTap: () => _detalle(p),
                  child: _pin(i, const Icon(Icons.location_on,
                      color: Colors.deepOrange, size: 44)),
                ),
              ),
          ]),
          RichAttributionWidget(
              attributions: [TextSourceAttribution(capa.atribucion)]),
        ],
      ),
      if (!widget.paraReporte) Positioned(
        top: 12,
        right: 12,
        left: 12,
        child: Align(
          alignment: Alignment.topRight,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: SegmentedButton<Capa>(
          style: SegmentedButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.surface),
          segments: [
            for (final c in Capa.values)
              ButtonSegment(value: c, label: Text(c.nombre)),
          ],
          selected: {capa},
          onSelectionChanged: (s) => setState(() => capa = s.first),
        ))),
      ),
    ]);
  }

  Widget _pin(int i, Widget icono) => !widget.paraReporte
      ? icono
      : Stack(alignment: Alignment.topCenter, children: [
          icono,
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text('${i + 1}',
                style: const TextStyle(
                    color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14)),
          ),
        ]);

  void _detalle(Parada p) => showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          scrollable: true,
          title: Text(p.chofer),
          content: Text('${p.unidad}\n'
              '${p.hora.toString().substring(0, 16)}\n'
              'Motivo: ${p.motivo}'),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cerrar')),
          ],
        ),
      );
}
