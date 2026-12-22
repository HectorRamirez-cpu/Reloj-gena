// lib/admin_reportes.dart: reportes de paradas en PDF.
// SOLO para la app de escritorio (Windows y Mac). No lo incluyas en la app del
// chofer ni en la versión web; además, la pantalla se oculta fuera de escritorio.
//
// pubspec.yaml (dependencies): pdf: ^3.11.0, printing: ^5.13.0
// (más flutter_map y latlong2, que ya usa el mapa)
// macOS: activa com.apple.security.network.client y
// com.apple.security.files.user-selected.read-write en los .entitlements.

import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:latlong2/latlong.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import 'admin_mapa.dart' show MapaParadas, Parada;

bool get esEscritorio =>
    !kIsWeb &&
    (defaultTargetPlatform == TargetPlatform.windows ||
        defaultTargetPlatform == TargetPlatform.macOS);

class Checada {
  final String chofer, unidad, tipo;
  final String? motivo;
  final Duration? duracion; // duracion_s de la base de datos
  final DateTime hora;
  final LatLng punto;
  const Checada(this.chofer, this.unidad, this.tipo, this.hora, this.punto,
      [this.motivo, this.duracion]);
}

// TODO: reemplaza con la consulta a la tabla checadas (solo el administrador
// puede leerla), ordenada por fecha_hora.
final checadasEjemplo = <Checada>[
  Checada('Luis Ramírez', 'Unidad 12', 'Entrada', DateTime(2026, 12, 11, 6, 2), LatLng(19.4326, -99.1332)),
  Checada('Luis Ramírez', 'Unidad 12', 'Parada', DateTime(2026, 12, 11, 9, 10), LatLng(19.4511, -99.1402), 'Carga de combustible', Duration(minutes: 22)),
  Checada('Luis Ramírez', 'Unidad 12', 'Parada', DateTime(2026, 12, 11, 11, 40), LatLng(19.4402, -99.1203), 'Comida', Duration(minutes: 35)),
  Checada('Luis Ramírez', 'Unidad 12', 'Salida', DateTime(2026, 12, 11, 15, 0), LatLng(19.4326, -99.1332)),
  Checada('Ana Torres', 'Unidad 07', 'Entrada', DateTime(2026, 12, 11, 6, 15), LatLng(19.4326, -99.1332)),
  Checada('Ana Torres', 'Unidad 07', 'Parada', DateTime(2026, 12, 11, 10, 25), LatLng(19.4020, -99.1700), 'Falla en llanta', Duration(minutes: 48)),
  Checada('Ana Torres', 'Unidad 07', 'Salida', DateTime(2026, 12, 11, 14, 50), LatLng(19.4326, -99.1332)),
];

class ParadaReporte {
  final int n;
  final Checada c;
  final Duration? duracion; // de la parada hasta que el vehículo sale del radio de 30 m
  const ParadaReporte(this.n, this.c, this.duracion);
}

String _dos(int v) => v.toString().padLeft(2, '0');
String hhmm(DateTime d) => '${_dos(d.hour)}:${_dos(d.minute)}';
String fechaTxt(DateTime d) => '${_dos(d.day)}/${_dos(d.month)}/${d.year}';
String ubicTxt(LatLng p) =>
    '${p.latitude.toStringAsFixed(5)}, ${p.longitude.toStringAsFixed(5)}';
String duracionTxt(Duration? d) => d == null
    ? 'Sin dato'
    : '${d.inHours > 0 ? '${d.inHours} h ' : ''}${d.inMinutes % 60} min';

class AdminReportes extends StatefulWidget {
  const AdminReportes({super.key});
  @override
  State<AdminReportes> createState() => _AdminReportesState();
}

class _AdminReportesState extends State<AdminReportes> {
  final _mapaKey = GlobalKey();
  String unidad = 'Unidad 12';
  DateTime fecha = DateTime(2026, 12, 11);
  TimeOfDay ini = const TimeOfDay(hour: 0, minute: 0);
  TimeOfDay fin = const TimeOfDay(hour: 23, minute: 59);
  List<ParadaReporte>? paradas;

  List<String> get unidades => {for (final c in checadasEjemplo) c.unidad}.toList();

  Future<void> _elegirFecha() async {
    final f = await showDatePicker(
        context: context,
        initialDate: fecha,
        firstDate: DateTime(2024),
        lastDate: DateTime(2100));
    if (f != null) setState(() => fecha = f);
  }

  Future<void> _elegirHora(bool inicio) async {
    final h = await showTimePicker(context: context, initialTime: inicio ? ini : fin);
    if (h != null) setState(() => inicio ? ini = h : fin = h);
  }

  void _generar() {
    final desde = DateTime(fecha.year, fecha.month, fecha.day, ini.hour, ini.minute);
    final hasta = DateTime(fecha.year, fecha.month, fecha.day, fin.hour, fin.minute, 59);
    final lista = <ParadaReporte>[];
    for (final c in checadasEjemplo.where((c) =>
        c.unidad == unidad &&
        c.tipo == 'Parada' &&
        !c.hora.isBefore(desde) &&
        !c.hora.isAfter(hasta))) {
      lista.add(ParadaReporte(lista.length + 1, c, c.duracion));
    }
    setState(() => paradas = lista);
  }

  Future<void> _pdf() async {
    await Future.delayed(const Duration(seconds: 2)); // deja cargar los mosaicos del mapa
    final limite = _mapaKey.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await limite.toImage(pixelRatio: 2);
    final png = (await img.toByteData(format: ui.ImageByteFormat.png))!
        .buffer
        .asUint8List();
    final doc = pw.Document();
    doc.addPage(pw.MultiPage(build: (_) => [
          pw.Header(level: 0, child: pw.Text('Reporte de paradas: $unidad')),
          pw.Text('Fecha: ${fechaTxt(fecha)}   Horario: ${ini.hour}:${_dos(ini.minute)} a ${fin.hour}:${_dos(fin.minute)}'),
          pw.SizedBox(height: 12),
          pw.Image(pw.MemoryImage(png), height: 260, fit: pw.BoxFit.contain),
          pw.SizedBox(height: 12),
          pw.TableHelper.fromTextArray(
            headers: ['Parada', 'Chofer', 'Hora', 'Ubicación', 'Duración', 'Motivo'],
            data: [
              for (final p in paradas!)
                ['Parada ${p.n}', p.c.chofer, hhmm(p.c.hora), ubicTxt(p.c.punto), duracionTxt(p.duracion), p.c.motivo ?? ''],
            ],
          ),
        ]));
    await Printing.sharePdf(
        bytes: await doc.save(), filename: 'reporte-${unidad.replaceAll(' ', '-')}.pdf');
  }

  @override
  Widget build(BuildContext context) {
    if (!esEscritorio) {
      return const Center(
          child: Text('Los reportes solo están disponibles en la app de escritorio.'));
    }
    final lista = paradas;
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(children: [
        Wrap(spacing: 12, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
          DropdownButton<String>(
            value: unidad,
            items: [for (final u in unidades) DropdownMenuItem(value: u, child: Text(u))],
            onChanged: (v) => setState(() => unidad = v!),
          ),
          OutlinedButton(onPressed: _elegirFecha, child: Text(fechaTxt(fecha))),
          OutlinedButton(onPressed: () => _elegirHora(true), child: Text('Desde ${ini.format(context)}')),
          OutlinedButton(onPressed: () => _elegirHora(false), child: Text('Hasta ${fin.format(context)}')),
          FilledButton(onPressed: _generar, child: const Text('Generar reporte')),
          if (lista != null && lista.isNotEmpty)
            FilledButton.icon(
                onPressed: _pdf,
                icon: const Icon(Icons.picture_as_pdf),
                label: const Text('Descargar PDF')),
        ]),
        const Divider(height: 24),
        Expanded(
          child: lista == null
              ? const Center(child: Text('Elige unidad, fecha y horario, y toca Generar reporte.'))
              : lista.isEmpty
                  ? const Center(child: Text('No hay paradas con esos filtros.'))
                  : Flex(direction: MediaQuery.sizeOf(context).width < 720 ? Axis.vertical : Axis.horizontal, children: [
                      Expanded(
                        flex: 3,
                        child: RepaintBoundary(
                          key: _mapaKey,
                          child: MapaParadas(
                            paraReporte: true,
                            paradas: [
                              for (final p in lista)
                                Parada(p.c.chofer, p.c.unidad, p.c.motivo ?? '', p.c.hora, p.c.punto),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 16, height: 16),
                      Expanded(
                        flex: 2,
                        child: ListView(children: [
                          for (final p in lista)
                            ListTile(
                              isThreeLine: true,
                              leading: CircleAvatar(child: Text('${p.n}')),
                              title: Text('Parada ${p.n}: ${p.c.motivo ?? ''}'),
                              subtitle: Text('${p.c.chofer}, ${hhmm(p.c.hora)}, duración ${duracionTxt(p.duracion)}\n${ubicTxt(p.c.punto)}'),
                            ),
                        ]),
                      ),
                    ]),
        ),
      ]),
    );
  }
}
