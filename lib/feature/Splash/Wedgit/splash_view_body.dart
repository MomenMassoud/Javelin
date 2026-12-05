import 'package:flutter/material.dart';

import '../../../Core/Utils/app.colors.dart';
import '../../../Core/Utils/app.images.dart';
import 'circular_gradiant_opacity_container.dart';
import 'gradient_container.dart';

class SplashViewBody extends StatefulWidget {
  const SplashViewBody({super.key});

  @override
  State<SplashViewBody> createState() => _SplashViewBodyState();
}

class _SplashViewBodyState extends State<SplashViewBody>
    with SingleTickerProviderStateMixin {
  late AnimationController animationController;

  @override
  void initState() {
    faddingAnimation();
    super.initState();
  }

  @override
  void dispose() {
    animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final double screenHeight = MediaQuery.of(context).size.height;
    final double screenWidth = MediaQuery.of(context).size.width;
    return Scaffold(
      body: Stack(
        children: [
          GradientContainer(
            screenHeight: screenHeight,
            screenWidth: screenWidth,
            colorOne: Colors.white,
            colorTwo: Colors.white,
          ),
          Column(
            children: [
              Expanded(
                flex: 4, // Adjust this ratio as needed
                child: Container(), // Placeholder for top space
              ),
              Expanded(
                flex: 3, // Adjust this ratio as needed
                child: CircularGradiantOpacityContainer(
                  screenHeight: screenHeight,
                  screenWidth: screenWidth,
                  hightRatio: 0.45,
                  widthRatio: 0.65,
                  colorOne: Colors.white,
                  colorTwo: Colors.white,
                  colorOneOpacity: 0.4,
                  colorTwoOpacity: 0,
                  radius: 0.46,
                ),
              ),
              Expanded(
                flex: 3, // Adjust this ratio as needed
                child: SizedBox(
                  width: screenWidth * 0.45,
                  child: Opacity(
                    opacity: animationController.value,
                    child: Column(
                      children: [
                        CircleAvatar(
                          radius: 50,
                          backgroundImage: AssetImage(AppImages.appPLogo),
                        ),
                        SizedBox(height: 20,
                          child: Text("javelin chat",style: TextStyle(
                              fontWeight: FontWeight.bold
                          ),),)
                      ],
                    ),
                  ),
                ),
              ),
              Expanded(
                flex: 4, // Adjust this ratio as needed
                child: CircularGradiantOpacityContainer(
                  screenHeight: screenHeight,
                  screenWidth: screenWidth,
                  hightRatio: 0.45,
                  widthRatio: 0.65,
                  colorOne: Colors.white,
                  colorTwo: Colors.white,
                  colorOneOpacity: 0.1,
                  colorTwoOpacity: 0,
                  radius: 0.3,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void faddingAnimation() {
    animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
    animationController.addListener(() {
      setState(() {});
    });
    animationController.forward();
    animationController.repeat(reverse: true);
  }
}
