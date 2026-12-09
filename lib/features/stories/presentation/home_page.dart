import 'package:flutter/material.dart';

class HomePage extends StatelessWidget {
  final String userName;

  const HomePage({
    super.key,
    required this.userName,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Nearby Stories'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: ListView(
          children: [
            Text(
              'Welcome, $userName',
              style: const TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 16),
            const Card(
              child: ListTile(
                title: Text('Your app foundation is ready'),
                subtitle: Text(
                  'Next we will add real authentication, stories, replies, matches, groups, and chat.',
                ),
              ),
            ),
            const SizedBox(height: 12),
            const Card(
              child: ListTile(
                title: Text('Nearby Story Example'),
                subtitle: Text('“At the rooftop, who is here?”'),
              ),
            ),
            const Card(
              child: ListTile(
                title: Text('Nearby Group Example'),
                subtitle: Text('“Afterparty group near the DJ table”'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
