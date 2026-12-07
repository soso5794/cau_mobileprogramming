import 'package:flutter/material.dart';

/// The same horizontal brand lockup on login and during startup.
class LinkUpBrand extends StatelessWidget {
  const LinkUpBrand({super.key});

  static const name = 'Link UP';
  static const asset = 'assets/branding/linkup_mark.png';

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Image.asset(asset, width: 54, height: 54, excludeFromSemantics: true),
        const SizedBox(width: 12),
        const Text(
          name,
          style: TextStyle(
            fontFamily: 'AssistSans',
            fontSize: 32,
            fontWeight: FontWeight.w500,
            letterSpacing: -1.2,
            color: Color(0xFF111111),
            height: 1.1,
          ),
        ),
      ],
    ),
  );
}

/// Shown while the existing asynchronous initialization completes.
class LinkUpStartup extends StatelessWidget {
  const LinkUpStartup({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: LinkUpBrand.name,
    debugShowCheckedModeBanner: false,
    theme: ThemeData.light(),
    home: const Scaffold(
      backgroundColor: Colors.white,
      body: Center(
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 24),
          child: LinkUpBrand(key: Key('linkup-startup-brand')),
        ),
      ),
    ),
  );
}
