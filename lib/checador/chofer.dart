// lib/checador/chofer.dart: flujo del chofer (datos, Entrada, Parada, Destino, Regreso, Salida).
// Lo abre PantallaPrincipal cuando el usuario de tu acceso tiene el rol Operador.
// Usa local_auth 3.x (igual que tu app) y geolocator 13.

import 'dart:async';

import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:local_auth/local_auth.dart';
import 'package:permission_handler/permission_handler.dart';

import 'responsive.dart';

// Envía la checada al servidor, que valida geocerca, precisión y hora.
// La app no guarda ni puede modificar las geocercas.
Future<String?> registrarEnServidor(String tipo, Position pos, String? motivo,
    {String? rumbo}) async {
  // TODO: con Supabase (ver schema.sql):
  // await supabase.rpc('registrar_checada', params: {
  //   'p_tipo': tipo == 'Regreso de viaje' ? 'regreso' : tipo.toLowerCase(),
  //   'p_lat': pos.latitude,
  //   'p_lng': pos.longitude,
  //   'p_precision': pos.accuracy,
  //   'p_falsa': pos.isMocked,
  //   'p_motivo': tipo == 'Parada' ? motivo : null,
  //   'p_siguiente': tipo == 'Regreso de viaje' ? motivo : null,
  //   'p_rumbo': rumbo,
  //   'p_cliente': tipo == 'Destino' ? motivo : null,
  // });
  // Si el servidor rechaza la entrada, lanza una excepción con el motivo.
  return null; // devuelve el id de la checada que entrega registrar_checada
}

// Pide al servidor cerrar la parada: él comprueba que ya saliste del radio y calcula la duración.
Future<void> cerrarParadaEnServidor(String? id, Position pos) async {
  // TODO: await supabase.rpc('cerrar_parada', params: {
  //   'p_id': id, 'p_lat': pos.latitude, 'p_lng': pos.longitude});
}

// Envía un punto del recorrido. El servidor lo compara con la ruta asignada y responde
// true si el vehículo lleva varias lecturas seguidas fuera del corredor de 100 m.
Future<bool> registrarPuntoEnServidor(Position p) async {
  // TODO: final r = await supabase.rpc('registrar_punto',
  //     params: {'p_lat': p.latitude, 'p_lng': p.longitude});
  // return r as bool;
  return false;
}

// Envía al administrador la solicitud para cancelar la entrada registrada por error.
Future<void> pedirCancelarEntradaEnServidor(String motivo) async {
  // TODO: await supabase.rpc('pedir_cancelar_entrada', params: {'p_motivo': motivo});
}

// Datos del chofer en memoria. Luego se guardan en la base de datos.
String nombreChofer = '', unidad = '', placa = '', modelo = '', asignacion = '', area = '', usuarioActual = '';
const opcionesAsignacion = ['Temporal', 'Permanente', 'Préstamo'];

Widget campo(TextEditingController c, String etiqueta, {bool oculto = false}) =>
    Padding(
      padding: const EdgeInsets.only(top: 14),
      child: TextField(
        controller: c,
        obscureText: oculto,
        decoration: InputDecoration(labelText: etiqueta, border: const OutlineInputBorder()),
      ),
    );

void aviso(BuildContext context, String texto) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(texto)));

/// Flujo del chofer dentro de tu app: primero sus datos y luego el panel de checadas.
class ChoferFlujo extends StatefulWidget {
  final String nombre, correo;
  final VoidCallback onLogout;
  const ChoferFlujo({
    super.key,
    required this.nombre,
    required this.correo,
    required this.onLogout,
  });
  @override
  State<ChoferFlujo> createState() => _ChoferFlujoState();
}

class _ChoferFlujoState extends State<ChoferFlujo> {
  bool datosListos = false;

  @override
  void initState() {
    super.initState();
    usuarioActual = widget.correo;
  }

  @override
  Widget build(BuildContext context) => datosListos
      ? PanelPage(onLogout: widget.onLogout)
      : DatosPage(onContinuar: () => setState(() => datosListos = true));
}

class DatosPage extends StatelessWidget {
  final VoidCallback onContinuar;
  const DatosPage({super.key, required this.onContinuar});
  @override
  Widget build(BuildContext context) {
    final n = TextEditingController(), a = TextEditingController();
    final u = TextEditingController(), m = TextEditingController(), ar = TextEditingController();
    final pl = TextEditingController();
    String? asig;
    return Scaffold(
      appBar: AppBar(title: const Text('Datos del chofer')),
      body: Centrado(child: ListView(padding: const EdgeInsets.all(20), children: [
        campo(n, 'Nombre'),
        campo(a, 'Apellidos'),
        campo(u, 'Unidad'),
        campo(pl, 'Matrícula / Placa'),
        campo(m, 'Modelo'),
        campo(ar, 'Área'),
        StatefulBuilder(
          builder: (context, setS) => Padding(
            padding: const EdgeInsets.only(top: 14),
            child: DropdownButtonFormField<String>(
              value: asig,
              decoration: const InputDecoration(
                  labelText: 'Asignación', border: OutlineInputBorder()),
              items: [
                for (final o in opcionesAsignacion)
                  DropdownMenuItem(value: o, child: Text(o)),
              ],
              onChanged: (v) => setS(() => asig = v),
            ),
          ),
        ),
        const SizedBox(height: 20),
        FilledButton(
          onPressed: () {
            if (asig == null || [n, a, u, pl, m, ar].any((c) => c.text.trim().isEmpty)) {
              return aviso(context, 'Completa todos los campos y elige la asignación.');
            }
            nombreChofer = '${n.text.trim()} ${a.text.trim()}';
            unidad = u.text.trim();
            placa = pl.text.trim().toUpperCase();
            modelo = m.text.trim();
            asignacion = asig!;
            area = ar.text.trim();
            onContinuar();
          },
          child: const Text('Continuar'),
        ),
      ])),
    );
  }
}

class PanelPage extends StatefulWidget {
  final VoidCallback onLogout;
  const PanelPage({super.key, required this.onLogout});
  @override
  State<PanelPage> createState() => _PanelPageState();
}

class _PanelPageState extends State<PanelPage> {
  final registros = <Map<String, dynamic>>[];
  static const radioParada = 30.0; // metros: geocerca temporal de cada parada
  StreamSubscription<Position>? _vigilancia;
  int _fuera = 0;
  bool _solicitudPendiente = false; // pidió ayuda para cancelar su entrada
  StreamSubscription<Position>? _viaje;

  @override
  void initState() {
    super.initState();
    // Android 13 o más nuevo: sin este permiso no se muestra la notificación del servicio.
    if (defaultTargetPlatform == TargetPlatform.android) {
      Permission.notification.request();
    }
  }

  @override
  void dispose() {
    _vigilancia?.cancel();
    _viaje?.cancel();
    super.dispose();
  }

  // Al registrar cualquier checada nueva, el servidor cierra la parada abierta.
  void _cerrarParadaAbierta() {
    _vigilancia?.cancel();
    _vigilancia = null;
    for (final r in registros) {
      if (r['tipo'] == 'Parada' && r['fin'] == null) {
        r['fin'] = DateTime.now().toIso8601String();
      }
    }
  }

  // Geocerca temporal: vive solo en el teléfono mientras dura la parada.
  // Al salir del radio se cierra la parada, se guarda y la geocerca desaparece.
  void _vigilarParada(Map<String, dynamic> parada, String? id, Position origen) {
    _vigilancia?.cancel();
    _fuera = 0;
    _vigilancia = Geolocator.getPositionStream(
      locationSettings: _ajustes(),
    ).listen((p) async {
      final d = Geolocator.distanceBetween(
          origen.latitude, origen.longitude, p.latitude, p.longitude);
      _fuera = d > radioParada ? _fuera + 1 : 0;
      if (_fuera < 2) return; // dos lecturas seguidas fuera, para evitar falsas salidas del GPS
      try {
        await cerrarParadaEnServidor(id, p);
      } catch (_) {
        _fuera = 0;
        return;
      }
      _vigilancia?.cancel();
      _vigilancia = null;
      if (mounted) setState(() => parada['fin'] = DateTime.now().toIso8601String());
    });
  }

  // En Android, la lectura de ubicación corre como servicio en primer plano
  // (con una notificación) mientras dura la parada, así sigue con la pantalla apagada.
  // En iPhone usa la ubicación en segundo plano, con el indicador azul del sistema.
  LocationSettings _ajustes({
    String titulo = 'Parada en curso',
    String texto = 'Se está midiendo la duración de la parada.',
    int filtro = 3,
  }) {
    if (defaultTargetPlatform == TargetPlatform.android) {
      return AndroidSettings(
        accuracy: LocationAccuracy.best,
        distanceFilter: filtro,
        foregroundNotificationConfig: ForegroundNotificationConfig(
          notificationTitle: titulo,
          notificationText: texto,
          enableWakeLock: true,
        ),
      );
    }
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      return AppleSettings(
        accuracy: LocationAccuracy.best,
        activityType: ActivityType.automotiveNavigation,
        distanceFilter: filtro,
        pauseLocationUpdatesAutomatically: false,
        showBackgroundLocationIndicator: true,
        allowBackgroundLocationUpdates: true,
      );
    }
    return const LocationSettings(accuracy: LocationAccuracy.best, distanceFilter: filtro);
  }

  // Registro del recorrido: desde la entrada hasta el destino. El servidor compara
  // cada punto con la ruta asignada y avisa si el vehículo se desvía.
  void _iniciarViaje() {
    _viaje?.cancel();
    _viaje = Geolocator.getPositionStream(
      locationSettings: _ajustes(
          titulo: 'Viaje en curso', texto: 'Se está registrando tu recorrido.', filtro: 25),
    ).listen((p) async {
      try {
        if (await registrarPuntoEnServidor(p) && mounted) {
          aviso(context, 'Te desviaste de la ruta asignada. Regresa a la ruta.');
        }
      } catch (_) {}
    });
  }

  void _detenerViaje() {
    _viaje?.cancel();
    _viaje = null;
  }

  // Fase del día según lo registrado (debe coincidir con tipos_permitidos() del servidor).
  // TODO: al abrir la sesión, carga las checadas de hoy (o llama a tipos_permitidos())
  // para restaurar los botones si el chofer ya había empezado su jornada.
  String get _estado {
    var estado = 'inicio';
    for (final r in registros.reversed) { // registros guarda el más nuevo primero
      switch (r['tipo']) {
        case 'Entrada':
          estado = 'ruta';
        case 'Destino':
          estado = 'cliente';
        case 'Salida':
          estado = 'fin';
        case 'Regreso de viaje':
          estado = switch (r['rumbo']) {
            'otro_cliente' => 'ruta',
            'punto_partida' => 'base_camino',
            _ => 'base',
          };
      }
    }
    return estado;
  }

  // Botones habilitados en cada fase.
  Set<String> get _permitidos => _solicitudPendiente ? <String>{} : switch (_estado) {
        'inicio' => {'Entrada'},
        'ruta' => {'Parada', 'Destino'},
        'cliente' => {'Parada', 'Destino', 'Regreso de viaje'},
        'base_camino' => {'Parada', 'Regreso de viaje'},
        'base' => {'Parada', 'Salida'},
        _ => <String>{},
      };

  String _estadoParada(Map<String, dynamic> r) {
    if (r['tipo'] != 'Parada') return '';
    if (r['fin'] == null) return '\nParada en curso (termina al salir de 30 m)';
    final d = DateTime.parse(r['fin'] as String)
        .difference(DateTime.parse(r['hora'] as String));
    return '\nDuración: ${d.inMinutes} min ${d.inSeconds % 60} s';
  }

  // El chofer registró la entrada por error: pide ayuda al administrador.
  Future<void> _pedirAyuda() async {
    final motivo = await _pedirTexto('Explica por qué se registró la entrada por error');
    if (motivo == null) return;
    try {
      await pedirCancelarEntradaEnServidor(motivo);
      setState(() => _solicitudPendiente = true);
      if (mounted) aviso(context, 'Solicitud enviada. Espera la respuesta del administrador.');
    } catch (e) {
      if (mounted) aviso(context, 'No se pudo enviar la solicitud: $e');
    }
  }

  // Llamar cuando el servidor avise que el administrador aprobó (o rechazó) la solicitud.
  // TODO: suscríbete a la tabla solicitudes (Realtime) o consulta cada 15 segundos.
  void entradaCancelada({required bool aprobada}) {
    _cerrarParadaAbierta();
    setState(() {
      _solicitudPendiente = false;
      if (aprobada) registros.clear(); // vuelve al inicio: solo Entrada habilitada
    });
  }

  // Al salir de un cliente: ¿va con otro cliente o regresa a su punto de partida?
  Future<({String rumbo, String texto})?> _pedirRumbo() {
    String? rumbo;
    final c = TextEditingController();
    return showDialog<({String rumbo, String texto})>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
        scrollable: true,
          title: const Text('¿A dónde sigues?'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            RadioListTile<String>(
              title: const Text('Voy con otro cliente'),
              value: 'otro_cliente',
              groupValue: rumbo,
              onChanged: (v) => setD(() => rumbo = v),
            ),
            RadioListTile<String>(
              title: const Text('Regreso a mi punto de partida'),
              value: 'punto_partida',
              groupValue: rumbo,
              onChanged: (v) => setD(() => rumbo = v),
            ),
            TextField(
              controller: c,
              decoration: const InputDecoration(
                  labelText: 'Nombre del cliente o lugar', helperText: 'Opcional'),
            ),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
            FilledButton(
              onPressed: rumbo == null
                  ? null
                  : () => Navigator.pop(ctx, (rumbo: rumbo!, texto: c.text.trim())),
              child: const Text('Continuar'),
            ),
          ],
        ),
      ),
    );
  }

  Future<String?> _pedirTexto(String titulo, {bool obligatorio = true}) {
    final c = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: Text(titulo),
        content: TextField(
            controller: c,
            autofocus: true,
            decoration: InputDecoration(labelText: titulo, helperText: obligatorio ? 'Obligatorio' : 'Opcional'),
          ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          FilledButton(
            onPressed: () {
              if (!obligatorio || c.text.trim().isNotEmpty) Navigator.pop(ctx, c.text.trim());
            },
            child: const Text('Continuar'),
          ),
        ],
      ),
    );
  }

  Future<Position> _ubicacion() async {
    var permiso = await Geolocator.checkPermission();
    if (permiso == LocationPermission.denied) permiso = await Geolocator.requestPermission();
    if (permiso == LocationPermission.denied || permiso == LocationPermission.deniedForever) {
      throw Exception('Se necesita el permiso de ubicación.');
    }
    return Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(accuracy: LocationAccuracy.best),
    );
  }

  Future<void> _cuenta() async {
    final u = TextEditingController(text: usuarioActual);
    final actual = TextEditingController(), nueva = TextEditingController();
    String? error;
    final guardado = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
        scrollable: true,
          title: const Text('Usuario y contraseña'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            campo(u, 'Usuario'),
            campo(actual, 'Contraseña actual', oculto: true),
            campo(nueva, 'Contraseña nueva (opcional)', oculto: true),
            if (error != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(error!, style: const TextStyle(color: Colors.red)),
              ),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
            FilledButton(
              onPressed: () {
                if (u.text.trim().isEmpty || actual.text.isEmpty) {
                  return setD(() => error = 'Escribe el usuario y tu contraseña actual.');
                }
                if (nueva.text.isNotEmpty && nueva.text.length < 6) {
                  return setD(() => error = 'La contraseña nueva debe tener al menos 6 caracteres.');
                }
                Navigator.pop(ctx, true);
              },
              child: const Text('Guardar cambios'),
            ),
          ],
        ),
      ),
    );
    if (guardado != true) return;
    // TODO: verificar la contraseña actual y guardar los cambios en el backend
    // (por ejemplo Supabase auth.updateUser).
    usuarioActual = u.text.trim();
    if (mounted) aviso(context, 'Cambios guardados.');
  }

  void _perfil() => showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
        scrollable: true,
          title: const Text('Perfil del chofer'),
          content: Text('$nombreChofer\nUnidad: $unidad\nPlaca: $placa\nModelo: $modelo\nAsignación: $asignacion\nÁrea: $area\nChecadas de hoy: ${registros.length}\nUsuario: $usuarioActual'),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(ctx);
                _cuenta();
              },
              child: const Text('Cambiar usuario o contraseña'),
            ),
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cerrar')),
          ],
        ),
      );

  void _salir() {
    _cerrarParadaAbierta();
    _detenerViaje();
    nombreChofer = unidad = placa = modelo = asignacion = area = '';
    // TODO: cerrar la sesión en el backend (por ejemplo Supabase signOut).
    widget.onLogout(); // tu acceso vuelve a mostrar la pantalla de inicio de sesión
  }

  Future<void> _checar(String tipo) async {
    try {
      String? motivo;
      if (tipo == 'Parada' || tipo == 'Destino') {
        motivo = await _pedirTexto(
            tipo == 'Destino'
                ? 'Nombre del cliente'
                : tipo == 'Parada'
                    ? 'Motivo de la parada'
                    : 'Siguiente destino (otro cliente o punto de partida)',
            obligatorio: tipo != 'Regreso de viaje');
        if (motivo == null) return;
      }
      String? rumbo;
      if (tipo == 'Regreso de viaje') {
        if (_estado == 'base_camino') {
          rumbo = 'llegada_base'; // el chofer llegó a su punto de partida
        } else {
          final r = await _pedirRumbo();
          if (r == null) return;
          rumbo = r.rumbo;
          motivo = r.texto;
        }
      }
      final ok = await LocalAuthentication().authenticate(
        localizedReason: 'Confirma tu identidad para registrar $tipo',
        biometricOnly: true,
      );
      if (!ok) return;
      final pos = await _ubicacion();
      final registro = {
        'tipo': tipo,
        'hora': DateTime.now().toIso8601String(),
        'lat': pos.latitude,
        'lng': pos.longitude,
        'motivo': tipo == 'Parada' ? motivo : null,
        'siguiente': tipo == 'Regreso de viaje' && (motivo ?? '').isNotEmpty ? motivo : null,
        'cliente': tipo == 'Destino' ? motivo : null,
        'rumbo': rumbo,
        'unidad': unidad,
        'placa': placa,
      };
      // TODO: insertar en la tabla checadas (la hora oficial la pone el servidor).
      // La geocerca la valida el servidor, no el teléfono.
      final id = await registrarEnServidor(tipo, pos, motivo, rumbo: rumbo);
      _cerrarParadaAbierta();
      setState(() => registros.insert(0, registro));
      if (tipo == 'Parada') _vigilarParada(registro, id, pos);
      if (tipo == 'Entrada') _iniciarViaje();
      if (tipo == 'Destino') _detenerViaje();
    } catch (e) {
      if (mounted) aviso(context, 'No se pudo registrar: $e');
    }
  }

  bool _compacto = false; // pantallas bajas (celular en horizontal): botones más delgados

  @override
  Widget build(BuildContext context) {
    _compacto = MediaQuery.sizeOf(context).height < 640;
    final acciones = <Widget>[
      Row(children: [
        Expanded(child: boton('Entrada', Colors.green.shade700, habilitado: _permitidos.contains('Entrada'))),
        const SizedBox(width: 12),
        Expanded(child: boton('Salida', Colors.red.shade700, habilitado: _permitidos.contains('Salida'))),
      ]),
      const SizedBox(height: 12),
      boton('Parada', Colors.orange.shade800, habilitado: _permitidos.contains('Parada')),
      const SizedBox(height: 12),
      boton('Destino', Colors.blue.shade700, habilitado: _permitidos.contains('Destino')),
      const SizedBox(height: 12),
      boton('Regreso de viaje', Colors.blueGrey.shade700,
          habilitado: _permitidos.contains('Regreso de viaje')),
      if (!_solicitudPendiente &&
          _estado == 'ruta' &&
          !registros.any((r) => r['tipo'] == 'Destino'))
        TextButton(
          onPressed: _pedirAyuda,
          child: const Text('Registré la entrada por error: pedir ayuda al administrador',
              textAlign: TextAlign.center),
        ),
      if (_solicitudPendiente)
        const Padding(
          padding: EdgeInsets.only(top: 8),
          child: Text('Solicitud enviada. Esperando al administrador.',
              textAlign: TextAlign.center),
        ),
    ];
    final historial = <Widget>[
      for (final r in registros)
        ListTile(
          title: Text('${r['tipo']}  ${r['hora'].toString().substring(11, 19)}'),
          subtitle: Text('${r['lat']}, ${r['lng']}'
              '${r['motivo'] != null ? '\nMotivo: ${r['motivo']}' : ''}'
              '${r['cliente'] != null ? '\nCliente: ${r['cliente']}' : ''}'
              '${r['siguiente'] != null ? '\nSiguiente destino: ${r['siguiente']}' : ''}'
              '${_estadoParada(r)}'),
        ),
    ];
    const vacio = Center(
      child: Padding(padding: EdgeInsets.all(16), child: Text('Aún no hay checadas.')),
    );

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(icon: const Icon(Icons.person), tooltip: 'Perfil', onPressed: _perfil),
        actions: [IconButton(icon: const Icon(Icons.logout), tooltip: 'Cerrar sesión', onPressed: _salir)],
        title: Text(nombreChofer, overflow: TextOverflow.ellipsis),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(28),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Text('$unidad, $modelo', overflow: TextOverflow.ellipsis),
          ),
        ),
      ),
      body: SafeArea(
        child: LayoutBuilder(builder: (context, c) {
          if (c.maxWidth >= 720) {
            // Pantalla ancha (tableta o celular en horizontal): botones a la izquierda e historial a la derecha.
            return Row(children: [
              Expanded(flex: 5, child: ListView(padding: const EdgeInsets.all(16), children: acciones)),
              const VerticalDivider(width: 1),
              Expanded(flex: 4, child: historial.isEmpty ? vacio : ListView(children: historial)),
            ]);
          }
          // Celular en vertical: todo en una sola columna con desplazamiento.
          return Centrado(
            child: ListView(padding: const EdgeInsets.all(16), children: [
              ...acciones,
              const Divider(height: 32),
              if (historial.isEmpty) vacio else ...historial,
            ]),
          );
        }),
      ),
    );
  }

  Widget boton(String tipo, Color color, {bool habilitado = true}) => SizedBox(
        width: double.infinity,
        child: FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: color,
            padding: EdgeInsets.symmetric(vertical: _compacto ? 14 : 28),
            textStyle: TextStyle(fontSize: _compacto ? 17 : 20, fontWeight: FontWeight.bold),
          ),
          onPressed: habilitado ? () => _checar(tipo) : null,
          child: Text(tipo, textAlign: TextAlign.center),
        ),
      );
}
