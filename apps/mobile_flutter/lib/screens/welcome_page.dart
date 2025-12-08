import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:mobile_flutter/screens/login_page.dart';
import 'package:mobile_flutter/screens/signup_page.dart';

class WelcomePage extends StatelessWidget {
  const WelcomePage({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
               Color.fromARGB(255, 0, 15, 81),  // Dark blue
              Color.fromARGB(255, 46, 60, 125), // Mid blue
              Color.fromARGB(255, 46, 60, 125),  // Orange
            ],
            stops: [0.0, 0.5, 1.0],
          ),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Spacer(flex: 2),
                
                // Logo
                SvgPicture.asset(
                  'assets/logo.svg',
                  height: 120,
                  width: 120,
                ),
                
                SizedBox(height: 24),
                
                // App Name
                Text(
                  'SkipIt',
                  style: TextStyle(
                    fontSize: 56,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                    letterSpacing: -1,
                  ),
                ),
                
                SizedBox(height: 16),
                
                // Mascot
                SvgPicture.asset(
                  'assets/ticket.svg',
                  height: 250,
                  width: 250,
                ),
                
                Spacer(flex: 1),
                
                // Get Started Button
                SizedBox(
                  width: double.infinity,
                  height: 56,
                  child: ElevatedButton(
                    onPressed: () {
                      // Navigate to sign up or main app
                      Navigator.push(context, MaterialPageRoute(builder: (context) => SignUpPage()));
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Color(0xFFFF8C42),
                      foregroundColor: Color(0xFF1E3A5F),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(28),
                      ),
                      elevation: 0,
                    ),
                    child: Text(
                      'Get Started',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
                
                SizedBox(height: 16),
                
                // Already have account
                TextButton(
                  onPressed: () {
                    // Navigate to login page
                    Navigator.push(context, MaterialPageRoute(builder: (context) => LoginPage()));
                  },
                  child: Text(
                    'I already have an account',
                    style: TextStyle(
                      fontSize: 16,
                      color:   Colors.white,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                
                SizedBox(height: 32),
              ],
            ),
          ),
        ),
      ),
    );
  }
}