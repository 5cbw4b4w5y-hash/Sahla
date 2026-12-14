import 'package:material_ui/material_ui.dart';

import '../../widgets/sign_out_button.dart';
import 'chauffeurs_tab.dart';
import 'my_offers_tab.dart';
import 'my_vehicles_tab.dart';
import 'open_requests_tab.dart';

/// Startseite für Fahrer: Anfragen, eigene Angebote, eigene Fahrzeuge.
class DriverHomeScreen extends StatelessWidget {
  const DriverHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 4,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('سياحة'),
          automaticallyImplyLeading: false,
          actions: const [SignOutButton()],
          bottom: const TabBar(
            labelColor: Colors.white,
            unselectedLabelColor: Color(0xFFB7DDE3),
            indicatorColor: Colors.white,
            labelStyle: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            tabs: [
              Tab(text: 'الطلبات'),
              Tab(text: 'عروضي'),
              Tab(text: 'سياراتي'),
              Tab(text: 'السائقون'),
            ],
          ),
        ),
        body: const TabBarView(
          children: [
            OpenRequestsTab(),
            MyOffersTab(),
            MyVehiclesTab(),
            ChauffeursTab(),
          ],
        ),
      ),
    );
  }
}
