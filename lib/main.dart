import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_gemini/flutter_gemini.dart';
import 'Core/Utils/app_routes.dart';
import 'feature/Splash/View/splash_view.dart';
import 'firebase_options.dart';
String apiKey = 'AQ.Ab8RN6L28SMT4_0zlHeiFUX2q_a63axKoNwaKlVIpndtNi-fvA';

Future<void> main()async {
  Gemini.init(apiKey: apiKey,enableDebugging: true);
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform
  );
  runApp(
      const ChatBotApp()


  );
}

class ChatBotApp extends StatelessWidget {
  const ChatBotApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: "javelin chat",
      //localizationsDelegates: context.localizationDelegates,
      //supportedLocales: context.supportedLocales,
      //locale: context.locale,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        scaffoldBackgroundColor: Colors.white,
      ),
      routes: appRoutes,
      initialRoute: SplashView.id,

    );
  }
}