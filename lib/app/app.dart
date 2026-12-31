import 'package:flutter/material.dart';

/// Root widget for Boutique Manager.
class BoutiqueApp extends StatelessWidget {
  const BoutiqueApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Boutique Manager',
      debugShowCheckedModeBanner: false,
      home: const Scaffold(
        body: Center(
          child: Text('Boutique Manager'),
        ),
      ),
    );
  }
}
