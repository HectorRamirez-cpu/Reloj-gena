// lib/geocercas.dart: lo usan la app móvil y el panel de administrador.
// pubspec.yaml: la app móvil también necesita latlong2: ^0.9.1

import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

class Geocerca {
  final String id, nombre;
  final LatLng centro;
  final double radioMetros;
  bool activa;
  Geocerca(this.id, this.nombre, this.centro, this.radioMetros,
      {this.activa = true});
}

// TODO: carga las geocercas desde la base de datos (tabla geocercas) en la app
// móvil y guarda aquí las que cree el administrador.
final geocercas = <Geocerca>[
  Geocerca('g1', 'Base Central', LatLng(19.4326, -99.1332), 150),
  Geocerca('g2', 'Terminal Norte', LatLng(19.4511, -99.1402), 200),
];

double distanciaA(Geocerca g, double lat, double lng) =>
    Geolocator.distanceBetween(lat, lng, g.centro.latitude, g.centro.longitude);

/// Geocerca activa que contiene la posición, o null si está fuera de todas.
Geocerca? geocercaQueContiene(double lat, double lng) {
  for (final g in geocercas) {
    if (g.activa && distanciaA(g, lat, lng) <= g.radioMetros) return g;
  }
  return null;
}

/// Geocerca activa más cercana a la posición, o null si no hay ninguna.
Geocerca? geocercaMasCercana(double lat, double lng) {
  Geocerca? mejor;
  for (final g in geocercas.where((g) => g.activa)) {
    if (mejor == null ||
        distanciaA(g, lat, lng) < distanciaA(mejor, lat, lng)) {
      mejor = g;
    }
  }
  return mejor;
}
