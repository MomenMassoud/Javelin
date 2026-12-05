import 'package:chatbot/feature/home/Wedgit/admin_panal.dart';
import 'package:flutter/material.dart';
import '../../feature/Splash/View/splash_view.dart';
import '../../feature/home/View/home_view.dart';

Map<String, Widget Function(BuildContext)> appRoutes = {
  SplashView.id: (context) => const SplashView(),
  HomeView.id: (context) => HomeView(),
};
