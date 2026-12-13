import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../screens/welcome_screen.dart';

class SignOutButton extends StatelessWidget {
  const SignOutButton({super.key});

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: 'خروج',
      icon: const Icon(Icons.logout),
      onPressed: () async {
        await AppScope.of(context).signOut();
        if (context.mounted) {
          Navigator.of(context).pushAndRemoveUntil(
            MaterialPageRoute<void>(builder: (_) => const WelcomeScreen()),
            (route) => false,
          );
        }
      },
    );
  }
}
