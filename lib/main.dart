import 'package:flutter/material.dart';

import 'checador/pantalla_principal.dart';

void main() {
  runApp(const RelojChecadorGenaApp());
}

class UsuarioApp {
  final String nombre;
  final String correo;
  final String password;
  final String rol; // 'Operador' o 'Supervisor'

  const UsuarioApp({
    required this.nombre,
    required this.correo,
    required this.password,
    required this.rol,
  });
}

class RelojChecadorGenaApp extends StatefulWidget {
  const RelojChecadorGenaApp({super.key});

  @override
  State<RelojChecadorGenaApp> createState() => _RelojChecadorGenaAppState();
}

class _RelojChecadorGenaAppState extends State<RelojChecadorGenaApp> {
  final List<UsuarioApp> _usuarios = [
    const UsuarioApp(
      nombre: 'Supervisor GENA',
      correo: 'admin@gena.com',
      password: '123',
      rol: 'Supervisor',
    ),
    const UsuarioApp(
      nombre: 'Operador Ruta 1',
      correo: 'chofer1@gena.com',
      password: '123',
      rol: 'Operador',
    ),
  ];

  UsuarioApp? _usuarioActual;

  void _onLogin(UsuarioApp usuario) {
    setState(() {
      _usuarioActual = usuario;
    });
  }

  void _onRegistrar(UsuarioApp nuevoUsuario) {
    setState(() {
      _usuarios.add(nuevoUsuario);
      _usuarioActual = nuevoUsuario;
    });
  }

  void _onLogout() {
    setState(() {
      _usuarioActual = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Reloj Checador Rutas Gena',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorSchemeSeed: const Color(0xFF1B5E20),
        useMaterial3: true,
      ),
      home: _usuarioActual == null
          ? AuthScreen(
              usuarios: _usuarios,
              onLogin: _onLogin,
              onRegistrar: _onRegistrar,
            )
          : PantallaPrincipal(
              nombre: _usuarioActual!.nombre,
              correo: _usuarioActual!.correo,
              rol: _usuarioActual!.rol,
              onLogout: _onLogout,
            ),
    );
  }
}

class AuthScreen extends StatefulWidget {
  final List<UsuarioApp> usuarios;
  final void Function(UsuarioApp usuario) onLogin;
  final void Function(UsuarioApp nuevoUsuario) onRegistrar;

  const AuthScreen({
    super.key,
    required this.usuarios,
    required this.onLogin,
    required this.onRegistrar,
  });

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  bool _modoRegistro = false;
  String _rolSeleccionado = 'Operador';

  final _nombreController = TextEditingController();
  final _correoController = TextEditingController();
  final _passwordController = TextEditingController();

  @override
  void dispose() {
    _nombreController.dispose();
    _correoController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _mostrarMensaje(String texto) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(texto)),
    );
  }

  void _enviarFormulario() {
    final correo = _correoController.text.trim().toLowerCase();
    final password = _passwordController.text.trim();
    final nombre = _nombreController.text.trim();

    if (correo.isEmpty || password.isEmpty || (_modoRegistro && nombre.isEmpty)) {
      _mostrarMensaje('Completa todos los campos requeridos.');
      return;
    }

    if (_modoRegistro) {
      final existe = widget.usuarios.any((u) => u.correo.toLowerCase() == correo);
      if (existe) {
        _mostrarMensaje('Ese correo ya está registrado.');
        return;
      }

      widget.onRegistrar(
        UsuarioApp(
          nombre: nombre,
          correo: correo,
          password: password,
          rol: _rolSeleccionado,
        ),
      );
      _mostrarMensaje('Usuario registrado correctamente.');
    } else {
      UsuarioApp? encontrado;
      for (final u in widget.usuarios) {
        if (u.correo.toLowerCase() == correo && u.password == password) {
          encontrado = u;
          break;
        }
      }

      if (encontrado == null) {
        _mostrarMensaje('Correo o contraseña incorrectos.');
        return;
      }

      widget.onLogin(encontrado);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_modoRegistro ? 'Registro · GENA' : 'Acceso · Reloj Checador'),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  height: 100,
                  child: Image.asset(
                    'assets/images/logo_gena.png',
                    fit: BoxFit.contain,
                    errorBuilder: (context, error, stackTrace) => const Icon(
                      Icons.local_shipping,
                      size: 68,
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                if (_modoRegistro) ...[
                  TextField(
                    controller: _nombreController,
                    decoration: const InputDecoration(
                      labelText: 'Nombre completo',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.person),
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: _rolSeleccionado,
                    decoration: const InputDecoration(
                      labelText: 'Rol',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.badge),
                    ),
                    items: const [
                      DropdownMenuItem(value: 'Operador', child: Text('Operador')),
                      DropdownMenuItem(value: 'Supervisor', child: Text('Supervisor')),
                    ],
                    onChanged: (valor) {
                      if (valor != null) {
                        setState(() => _rolSeleccionado = valor);
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                ],
                TextField(
                  controller: _correoController,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'Correo electrónico',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.email),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _passwordController,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Contraseña',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.lock),
                  ),
                ),
                const SizedBox(height: 18),
                FilledButton(
                  onPressed: _enviarFormulario,
                  child: Text(_modoRegistro ? 'Crear cuenta' : 'Iniciar sesión'),
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () {
                    setState(() {
                      _modoRegistro = !_modoRegistro;
                    });
                  },
                  child: Text(
                    _modoRegistro
                        ? '¿Ya tienes cuenta? Inicia sesión'
                        : '¿Nuevo usuario? Regístrate aquí',
                  ),
                ),
                const SizedBox(height: 12),
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(12),
                    child: Text(
                      'Prueba rápida:\n'
                      '• Supervisor: admin@gena.com / 123\n'
                      '• Operador: chofer1@gena.com / 123',
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
