// lib/admin_geocercas.dart: el administrador crea geocercas tocando el mapa.
// Uso: SizedBox(height: 500, child: AdminGeocercas())

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import 'admin_mapa.dart' show Capa;
import 'geocercas.dart';

class AdminGeocercas extends StatefulWidget {
  const AdminGeocercas({super.key});
  @override
  State<AdminGeocercas> createState() => _AdminGeocercasState();
}

class _AdminGeocercasState extends State<AdminGeocercas> {
  Future<void> _nueva(LatLng punto) async {
    final nombre = TextEditingController();
    final radio = TextEditingController(text: '150');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: const Text('Nueva geocerca'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(
              controller: nombre,
              decoration: const InputDecoration(labelText: 'Nombre')),
          TextField(
              controller: radio,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Radio en metros')),
        ]),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Crear')),
        ],
      ),
    );
    if (ok != true) return;
    final r = double.tryParse(radio.text);
    if (nombre.text.trim().isEmpty || r == null || r < 20 || r > 5000) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Escribe un nombre y un radio entre 20 y 5000 metros.')));
      }
      return;
    }
    // TODO: guardar en la base de datos (tabla geocercas).
    setState(() => geocercas.add(Geocerca(
        DateTime.now().millisecondsSinceEpoch.toString(),
        nombre.text.trim(),
        punto,
        r)));
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, c) {
        final estrecho = c.maxWidth < 720;
        return Flex(direction: estrecho ? Axis.vertical : Axis.horizontal, children: [
        Expanded(
          child: FlutterMap(
            options: MapOptions(
              initialCenter: geocercas.isEmpty
                  ? const LatLng(19.4326, -99.1332)
                  : geocercas.first.centro,
              initialZoom: 13,
              onTap: (_, punto) => _nueva(punto),
            ),
            children: [
              TileLayer(
                urlTemplate: Capa.calles.url,
                userAgentPackageName: 'com.example.checador',
              ),
              CircleLayer(circles: [
                for (final g in geocercas)
                  CircleMarker(
                    point: g.centro,
                    radius: g.radioMetros,
                    useRadiusInMeter: true,
                    color: (g.activa ? Colors.blue : Colors.grey).withOpacity(0.25),
                    borderColor: g.activa ? Colors.blue : Colors.grey,
                    borderStrokeWidth: 2,
                  ),
              ]),
              RichAttributionWidget(
                  attributions: [TextSourceAttribution(Capa.calles.atribucion)]),
            ],
          ),
        ),
        SizedBox(
          width: estrecho ? null : 300,
          height: estrecho ? 220 : null,
          child: Column(children: [
            const Padding(
              padding: EdgeInsets.all(12),
              child: Text('Toca el mapa para crear una geocerca. '
                  'La entrada solo se puede registrar dentro de ellas.'),
            ),
            Expanded(
              child: ListView(children: [
                for (final g in geocercas)
                  ListTile(
                    leading: Switch(
                        value: g.activa,
                        onChanged: (v) => setState(() => g.activa = v)),
                    title: Text(g.nombre),
                    subtitle: Text('Radio: ${g.radioMetros.round()} m'),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete),
                      tooltip: 'Eliminar',
                      onPressed: () => setState(() => geocercas.remove(g)),
                    ),
                  ),
              ]),
            ),
          ]),
        ),
      ]);
      });
}
