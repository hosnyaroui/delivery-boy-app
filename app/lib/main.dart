import 'package:material_ui/material_ui.dart';

import 'anmeldung.dart';
import 'api.dart';

void main() => runApp(DeliveryApp(api: Api()));

class DeliveryApp extends StatelessWidget {
  const DeliveryApp({super.key, required this.api});
  final Api api;

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Delivery Boy',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(colorSchemeSeed: const Color(0xFF17518F)),
        home: Anmeldung(api: api),
      );
}
