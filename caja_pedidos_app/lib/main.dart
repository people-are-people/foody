import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'screens/login_screen.dart';
import 'screens/tablero_screen.dart';
import 'state/caja_provider.dart';
import 'theme/fondo.dart';
import 'theme/tema.dart';

void main() {
  runApp(const App());
}

class App extends StatelessWidget {
  const App({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => CajaProvider(),
      child: MaterialApp(
        title: 'Caja',
        theme: construirTema(),
        // La marca de agua queda detrás de todas las pantallas.
        builder: (context, child) => Fondo(child: child ?? const SizedBox.shrink()),
        home: const _Inicio(),
      ),
    );
  }
}

/// Al abrir, intenta retomar la sesión guardada; si no hay, va al login.
/// Es la única pantalla que decide entre login y tablero, así que cerrar
/// sesión (o que el token venza) siempre vuelve al login.
class _Inicio extends StatefulWidget {
  const _Inicio();

  @override
  State<_Inicio> createState() => _InicioState();
}

class _InicioState extends State<_Inicio> {
  bool _cargando = true;

  @override
  void initState() {
    super.initState();
    _restaurar();
  }

  Future<void> _restaurar() async {
    await context.read<CajaProvider>().intentarRestaurarSesion();
    if (mounted) setState(() => _cargando = false);
  }

  @override
  Widget build(BuildContext context) {
    if (_cargando) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final tieneSesion = context.watch<CajaProvider>().tieneSesion;
    return tieneSesion ? const TableroScreen() : const LoginScreen();
  }
}
