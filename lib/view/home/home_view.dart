import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../controller/auth_controller.dart';
import '../debug/notification_debug_view.dart';
import '../students/students_list_view.dart';

class HomeView extends StatelessWidget {
  const HomeView({super.key});

  String _formatDate(DateTime? date) {
    if (date == null) return '-';
    final localDate = date.toLocal();
    String twoDigits(int value) => value.toString().padLeft(2, '0');
    return '${localDate.year}-${twoDigits(localDate.month)}-${twoDigits(localDate.day)} '
        '${twoDigits(localDate.hour)}:${twoDigits(localDate.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AuthController>();
    final user = controller.user;
    final theme = Theme.of(context);
    final displayName = user?.displayName ?? '';
    final name = displayName.isEmpty ? 'there' : displayName;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Home'),
        actions: [
          if (kDebugMode)
            IconButton(
              tooltip: 'Notification debug',
              icon: const Icon(Icons.notifications_outlined),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const NotificationDebugView(),
                ),
              ),
            ),
          IconButton(
            tooltip: 'Sign out',
            icon: const Icon(Icons.logout),
            onPressed: controller.signOut,
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            CircleAvatar(
              radius: 44,
              backgroundColor: theme.colorScheme.primaryContainer,
              child: Text(
                name.characters.first.toUpperCase(),
                style: theme.textTheme.headlineLarge?.copyWith(
                  color: theme.colorScheme.onPrimaryContainer,
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Hello, $name 👋',
              textAlign: TextAlign.center,
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'You are signed in.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: 24),
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.email_outlined),
                    title: const Text('Email'),
                    subtitle: Text(user?.email ?? '-'),
                  ),
                  ListTile(
                    leading: const Icon(Icons.calendar_today_outlined),
                    title: const Text('Member since'),
                    subtitle: Text(_formatDate(user?.createdAt)),
                  ),
                  ListTile(
                    leading: const Icon(Icons.access_time),
                    title: const Text('Last sign-in'),
                    subtitle: Text(_formatDate(user?.lastSignInAt)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const StudentsListView()),
              ),
              icon: const Icon(Icons.groups_outlined),
              label: const Text('Students'),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: controller.signOut,
              icon: const Icon(Icons.logout),
              label: const Text('Sign out'),
            ),
          ],
        ),
      ),
    );
  }
}
