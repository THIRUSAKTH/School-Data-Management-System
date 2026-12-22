
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:schoolprojectjan/firebase_options.dart';
import 'package:schoolprojectjan/screens/get_started.dart';
import 'package:schoolprojectjan/screens/parents/parent_home_page.dart';
import 'package:schoolprojectjan/screens/parents/parent_login_page.dart';
import 'package:schoolprojectjan/screens/parents/select_child_page.dart';
import 'package:schoolprojectjan/services/fcm_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  await FCMService.initialize();

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'School Management System',

      home: GetStarted(),

      routes: {
        '/select_child': (context) => SelectChildPage(),

        '/parentLogin': (context) => ParentLoginPage(),

        // '/role_selection': (context) => GetStarted(),
        //
        // '/parent_home': (context) => const ParentHomePage(),
        '/role_selection': (context) => GetStarted(),
        '/parent_home': (context) => ParentHomePage(),
      },
    );
  }
}
