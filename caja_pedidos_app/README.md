# App de caja — Sistema de pedidos de restaurante

Flutter + Provider + http. Consume las rutas `/restaurantes/{id}/caja/...` del
backend. Es un proyecto aparte de las apps del cliente y de cocina, con el
mismo aspecto que la del cliente.

## Integrarla

1. `flutter create caja_pedidos_app` y entrá a esa carpeta.
2. Instalá las dependencias:
   ```powershell
   flutter pub add http provider shared_preferences google_fonts
   ```
3. Reemplazá la carpeta `lib/` generada por la de este zip.
4. Reemplazá `test/widget_test.dart` por esto (el generado apunta a `MyApp`,
   que ya no existe):
   ```dart
   import 'package:flutter/material.dart';
   import 'package:flutter_test/flutter_test.dart';
   import 'package:shared_preferences/shared_preferences.dart';
   import 'package:caja_pedidos_app/main.dart';

   void main() {
     testWidgets('La app arranca sin tirar error', (WidgetTester tester) async {
       SharedPreferences.setMockInitialValues({});
       await tester.pumpWidget(const App());
       await tester.pump();
       expect(find.byType(MaterialApp), findsOneWidget);
     });
   }
   ```
5. Lanzala con un puerto distinto al de las otras apps:
   ```powershell
   flutter run -d web-server --web-port 8082
   ```
   y abrí `http://localhost:8082`.

No usa cámara ni plugins nativos, así que no hay permisos que agregar.

## Estructura

```
lib/
  models/cuenta_caja.dart        cuenta, pedido e ítem vistos desde caja
  services/
    api_caja.dart                llamadas HTTP al backend
    sesion_store.dart            guarda config y token en el dispositivo
    vida_token.dart              lee cuándo vence el token, para renovarlo
  state/caja_provider.dart       estado central y sincronización
  screens/
    login_screen.dart            URL + restaurante + usuario + PIN
    tablero_screen.dart          lista de mesas + detalle (PC y tablet)
  widgets/detalle_cuenta.dart    pedidos, total, cerrar cuenta, cancelar pedido
  theme/tema.dart                paleta y tipografías
  util/formato.dart              importes y tiempos
  main.dart
```

## Cómo funciona

- Pide la lista de mesas abiertas cada 5 segundos, y refresca también el
  detalle de la mesa elegida.
- **Pantalla ancha** (PC o tablet apaisada): lista a la izquierda, cuenta a la
  derecha. **Pantalla angosta**: la lista, y el detalle se abre aparte.
- El **total a cobrar** se calcula sumando cantidad por precio de los pedidos
  que no están cancelados; no está guardado en la base.
- Una mesa con 2 o más cancelaciones del cliente aparece marcada con una
  alerta. Con 3, el cliente ya no puede cancelar solo y el pedido se cancela
  desde acá.
- **Cerrar cuenta** libera la mesa para el próximo cliente. Avisa si cocina
  todavía no marcó algún pedido como listo.
- El token se renueva solo al pasar la mitad de su vida.

## Notas

- No hay un botón "Liberar mesa": cerrar la cuenta libera la mesa, que es lo
  mismo que hace esa ruta del backend.
- El listado no trae el nombre de los platos; el detalle sí, y se carga al
  elegir la mesa.
- Para usarla en una tablet, mismo procedimiento que con las otras apps:
  versión compilada (`flutter build web --release`) servida con `npx serve`,
  y la URL de la API con la IP de la PC en vez de `localhost`.

## Pendientes

- Imprimir un resumen de la cuenta, y exportar el detalle para facturación
  (el formato de facturación está pospuesto).
- Aviso sonoro o visual cuando una mesa hace un pedido nuevo.
