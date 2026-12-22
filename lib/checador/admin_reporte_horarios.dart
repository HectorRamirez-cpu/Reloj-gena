// lib/admin_reporte_horarios.dart: reporte de horarios de un chofer.
// SOLO para la app de escritorio. Usa los mismos paquetes que admin_reportes.dart.
// Uso: SizedBox(height: 600, child: AdminReporteHorarios())

import 'package:flutter/material.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import 'admin_reportes.dart' show esEscritorio, hhmm, fechaTxt;

class Chofer {
  final String nombre, rfc, numEmpleado, area;
  const Chofer(this.nombre, this.rfc, this.numEmpleado, this.area);
}

class Evento {
  final String tipo, unidad;
  final String? texto; // motivo, cliente o siguiente destino
  final DateTime hora;
  final int paradaMin; // duración de la parada (duracion_s / 60)
  const Evento(this.tipo, this.hora, this.unidad, {this.texto, this.paradaMin = 0});

  String get detalle {
    if (tipo == 'Parada') return '${texto ?? ''} ($paradaMin min)';
    if (tipo == 'Destino') return 'Cliente: ${texto ?? ''}';
    if (tipo == 'Regreso de viaje' && (texto ?? '').isNotEmpty) return 'Sigue a: $texto';
    return '';
  }
}

// TODO: carga estos datos de la tabla perfiles (nombre, rfc, num_empleado)
// y de checadas (tipo, fecha_hora, unidad, motivo, cliente, siguiente, duracion_s).
const choferesEjemplo = {
  'Luis Ramírez': Chofer('Luis Ramírez', 'XAXX010101000', '1042', 'Distribución'),
};
final eventosEjemplo = <String, List<Evento>>{
  'Luis Ramírez': [
    Evento('Entrada', DateTime(2026, 12, 10, 6, 5), 'Unidad 07'),
    Evento('Destino', DateTime(2026, 12, 10, 7, 30), 'Unidad 07', texto: 'Abarrotes Norte'),
    Evento('Regreso de viaje', DateTime(2026, 12, 10, 8, 10), 'Unidad 07'),
    Evento('Salida', DateTime(2026, 12, 10, 9, 0), 'Unidad 07'),
    Evento('Entrada', DateTime(2026, 12, 11, 6, 2), 'Unidad 12'),
    Evento('Parada', DateTime(2026, 12, 11, 8, 0), 'Unidad 12', texto: 'Carga de combustible', paradaMin: 20),
    Evento('Destino', DateTime(2026, 12, 11, 9, 10), 'Unidad 12', texto: 'Distribuidora López'),
    Evento('Regreso de viaje', DateTime(2026, 12, 11, 10, 0), 'Unidad 12', texto: 'Comercial Sol'),
    Evento('Parada', DateTime(2026, 12, 11, 11, 0), 'Unidad 12', texto: 'Comida', paradaMin: 35),
    Evento('Destino', DateTime(2026, 12, 11, 12, 30), 'Unidad 12', texto: 'Comercial Sol'),
    Evento('Regreso de viaje', DateTime(2026, 12, 11, 13, 15), 'Unidad 12'),
    Evento('Salida', DateTime(2026, 12, 11, 14, 50), 'Unidad 12'),
  ],
};

class Viaje {
  final String cliente;
  final DateTime inicio, llegada;
  final Duration ruta, paradas, conCliente;
  const Viaje(this.cliente, this.inicio, this.llegada, this.ruta, this.paradas, this.conCliente);
}

class DiaHorario {
  final DateTime dia;
  final List<Evento> eventos;
  final List<Viaje> viajes;
  final Duration rutaFinal, paradasFinal; // regreso al punto de partida
  const DiaHorario(this.dia, this.eventos, this.viajes, this.rutaFinal, this.paradasFinal);

  Set<String> get unidades => {for (final e in eventos) e.unidad};
  Duration get jornada => eventos.last.hora.difference(eventos.first.hora);
  Duration get ruta => viajes.fold(rutaFinal, (s, v) => s + v.ruta);
  Duration get paradas => viajes.fold(paradasFinal, (s, v) => s + v.paradas);
  Duration get conClientes => viajes.fold(Duration.zero, (s, v) => s + v.conCliente);
}

String horasTxt(Duration d) => '${d.inHours} h ${d.inMinutes % 60} min';

// Un viaje va de la Entrada (o del Regreso) hasta el Destino, más el tiempo con el cliente.
// Las paradas hechas durante la visita al cliente cuentan como tiempo con el cliente.
DiaHorario calcularDia(DateTime dia, List<Evento> ev) {
  final viajes = <Viaje>[];
  DateTime? inicio, llegada;
  String? cliente;
  var par = Duration.zero, ruta = Duration.zero;
  var rutaFinal = Duration.zero, parFinal = Duration.zero;

  void cerrarVisita(DateTime fin) {
    viajes.add(Viaje(cliente!, inicio!, llegada!, ruta, par, fin.difference(llegada!)));
    cliente = null;
  }

  for (final e in ev) {
    switch (e.tipo) {
      case 'Entrada':
        inicio = e.hora;
        par = Duration.zero;
      case 'Parada':
        if (cliente == null) par += Duration(minutes: e.paradaMin);
      case 'Destino':
        ruta = e.hora.difference(inicio!) - par;
        llegada = e.hora;
        cliente = e.texto ?? '';
      case 'Regreso de viaje':
        if (cliente != null) cerrarVisita(e.hora);
        inicio = e.hora;
        par = Duration.zero;
      case 'Salida':
        if (cliente != null) {
          cerrarVisita(e.hora);
        } else if (inicio != null) {
          rutaFinal = e.hora.difference(inicio) - par;
          parFinal = par;
        }
    }
  }
  return DiaHorario(dia, ev, viajes, rutaFinal, parFinal);
}

class AdminReporteHorarios extends StatefulWidget {
  const AdminReporteHorarios({super.key});
  @override
  State<AdminReporteHorarios> createState() => _AdminReporteHorariosState();
}

class _AdminReporteHorariosState extends State<AdminReporteHorarios> {
  String chofer = choferesEjemplo.keys.first;
  DateTimeRange rango =
      DateTimeRange(start: DateTime(2026, 12, 10), end: DateTime(2026, 12, 11));
  List<DiaHorario>? dias;

  Future<void> _elegirRango() async {
    final r = await showDateRangePicker(
        context: context,
        initialDateRange: rango,
        firstDate: DateTime(2024),
        lastDate: DateTime(2100));
    if (r != null) setState(() => rango = r);
  }

  void _generar() {
    final ev = eventosEjemplo[chofer] ?? [];
    final lista = <DiaHorario>[];
    for (var d = rango.start; !d.isAfter(rango.end); d = d.add(const Duration(days: 1))) {
      final delDia = ev
          .where((e) => e.hora.year == d.year && e.hora.month == d.month && e.hora.day == d.day)
          .toList()
        ..sort((a, b) => a.hora.compareTo(b.hora));
      if (delDia.isNotEmpty) lista.add(calcularDia(d, delDia));
    }
    setState(() => dias = lista);
  }

  Duration _suma(Duration Function(DiaHorario) f) =>
      dias!.fold(Duration.zero, (s, d) => s + f(d));

  Future<void> _pdf() async {
    final c = choferesEjemplo[chofer]!;
    final doc = pw.Document();
    doc.addPage(pw.MultiPage(build: (_) => [
          pw.Header(level: 0, child: pw.Text('Reporte de horarios: ${c.nombre}')),
          pw.Text('RFC: ${c.rfc}   No. de empleado: ${c.numEmpleado}   Área: ${c.area}'),
          pw.Text('Periodo: ${fechaTxt(rango.start)} al ${fechaTxt(rango.end)}'),
          for (final d in dias!) ...[
            pw.SizedBox(height: 14),
            pw.Text('${fechaTxt(d.dia)}   Unidades: ${d.unidades.join(', ')}',
                style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
            pw.SizedBox(height: 4),
            pw.TableHelper.fromTextArray(
              headers: ['Checada', 'Hora', 'Unidad', 'Detalle'],
              data: [for (final e in d.eventos) [e.tipo, hhmm(e.hora), e.unidad, e.detalle]],
            ),
            pw.SizedBox(height: 6),
            pw.TableHelper.fromTextArray(
              headers: ['Viaje', 'Cliente', 'Salida', 'Llegada', 'En ruta', 'Paradas', 'Con el cliente'],
              data: [
                for (final (i, v) in d.viajes.indexed)
                  ['${i + 1}', v.cliente, hhmm(v.inicio), hhmm(v.llegada), horasTxt(v.ruta), horasTxt(v.paradas), horasTxt(v.conCliente)],
              ],
            ),
            pw.Text('Regreso al punto de partida: en ruta ${horasTxt(d.rutaFinal)}, paradas ${horasTxt(d.paradasFinal)}'),
            pw.Text('Jornada ${horasTxt(d.jornada)}. En ruta ${horasTxt(d.ruta)}. Paradas ${horasTxt(d.paradas)}. Con clientes ${horasTxt(d.conClientes)}.'),
          ],
          pw.SizedBox(height: 14),
          pw.Text('Total del periodo', style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
          pw.Text('Jornada ${horasTxt(_suma((d) => d.jornada))}. En ruta ${horasTxt(_suma((d) => d.ruta))}. '
              'Paradas ${horasTxt(_suma((d) => d.paradas))}. Con clientes ${horasTxt(_suma((d) => d.conClientes))}.'),
        ]));
    await Printing.sharePdf(
        bytes: await doc.save(),
        filename: 'horarios-${c.nombre.replaceAll(' ', '-')}.pdf');
  }

  @override
  Widget build(BuildContext context) {
    if (!esEscritorio) {
      return const Center(child: Text('Los reportes solo están disponibles en la app de escritorio.'));
    }
    final lista = dias;
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(children: [
        Wrap(spacing: 12, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
          DropdownButton<String>(
            value: chofer,
            items: [for (final n in choferesEjemplo.keys) DropdownMenuItem(value: n, child: Text(n))],
            onChanged: (v) => setState(() => chofer = v!),
          ),
          OutlinedButton(
              onPressed: _elegirRango,
              child: Text('${fechaTxt(rango.start)} al ${fechaTxt(rango.end)}')),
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
              ? const Center(child: Text('Elige chofer y fechas, y toca Generar reporte.'))
              : lista.isEmpty
                  ? const Center(child: Text('No hay checadas en ese rango.'))
                  : ListView(children: [
                      Text('${choferesEjemplo[chofer]!.nombre}. RFC: ${choferesEjemplo[chofer]!.rfc}. '
                          'No. de empleado: ${choferesEjemplo[chofer]!.numEmpleado}. Área: ${choferesEjemplo[chofer]!.area}'),
                      for (final d in lista)
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text('${fechaTxt(d.dia)}   Unidades: ${d.unidades.join(', ')}',
                                  style: const TextStyle(fontWeight: FontWeight.bold)),
                              const SizedBox(height: 6),
                              for (final e in d.eventos)
                                Text('${hhmm(e.hora)}  ${e.tipo}  ${e.unidad}  ${e.detalle}'),
                              const Divider(),
                              for (final (i, v) in d.viajes.indexed)
                                Text('Viaje ${i + 1}, ${v.cliente}: en ruta ${horasTxt(v.ruta)}, '
                                    'paradas ${horasTxt(v.paradas)}, con el cliente ${horasTxt(v.conCliente)}'),
                              Text('Regreso al punto de partida: en ruta ${horasTxt(d.rutaFinal)}, '
                                  'paradas ${horasTxt(d.paradasFinal)}'),
                              const SizedBox(height: 6),
                              Text('Jornada ${horasTxt(d.jornada)}. En ruta ${horasTxt(d.ruta)}. '
                                  'Paradas ${horasTxt(d.paradas)}. Con clientes ${horasTxt(d.conClientes)}.',
                                  style: const TextStyle(fontWeight: FontWeight.bold)),
                            ]),
                          ),
                        ),
                    ]),
        ),
      ]),
    );
  }
}
