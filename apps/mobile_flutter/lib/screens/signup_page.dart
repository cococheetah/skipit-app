import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:go_router/go_router.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../services/auth_service.dart';
import '../services/user_service.dart';

// customer facing sign up screen, separate from the business flow
class SignUpPage extends StatefulWidget {
  const SignUpPage({super.key});

  @override
  State<SignUpPage> createState() => _SignUpPageState();
}

class _SignUpPageState extends State<SignUpPage> {
  final _email = TextEditingController();
  final _pw    = TextEditingController();
  final _pw2   = TextEditingController();

  bool _loading = false;
  bool _obscure1 = true;
  bool _obscure2 = true;


  // quick email check before we even talk to Firebase
  final _emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  Future<void> _signUp() async {
    // basic validation before checking existing account (database comparison)
    final email = _email.text.trim();
    final pw = _pw.text;
    final pw2 = _pw2.text;

    if (!_emailRegex.hasMatch(email)) {
      _snack('Please enter a valid email.');
      return;
    }
    if (pw.length < 8) { // can change minimum length to smth else
      _snack('Password must be at least 8 characters.');
      return;
    }
    if (pw != pw2) {
      _snack('Passwords do not match.');
      return;
    }

    setState(() => _loading = true);

    try {
      // create account in Firebase
      final cred = await AuthService().signUp(email: email, password: pw);
      final uid = cred.user?.uid;

      // tag the account as a customer in Firestore
      if (uid != null) {
        await UserService.instance.saveUserRole(
          uid: uid,
          role: 'customer',
          email: email,
        );
      }

      // send email verification
      await cred.user?.sendEmailVerification();

      if (!mounted) return;
      _snack('Account created! A verification email was sent to $email.');
      context.go('/'); // success → home
    } on FirebaseAuthException catch (e) {
      final friendly = switch (e.code) {
        'email-already-in-use' => 'An account already exists for that email.',
        'invalid-email' => 'Invalid email format.',
        'weak-password' => 'Password is too weak.',
        'operation-not-allowed' =>
          'Email/password sign-in is not enabled for this project.',
        'network-request-failed' => 'Network error. Check your connection.',
        _ => 'Sign up failed.',
      };
      
      final details = '$friendly (code: ${e.code})';
      if (mounted) _snack(details);
    } catch (_) {
      if (mounted) {
        _snack('Sign up failed. Please try again.');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _openBusinessSignup() {
    if (_loading) return;
    context.go('/business-signup');
  }

  void _snack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  void dispose() {
    _email.dispose();
    _pw.dispose();
    _pw2.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const orange = Color.fromARGB(255, 248, 149, 68);
    const darkBlue = Color.fromARGB(255, 0, 37, 96);
    const lightBlue = Color.fromARGB(255, 0, 20, 134);

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter, end: Alignment.bottomCenter,
            colors: [
              Color.fromARGB(255, 0, 15, 81),
              Color.fromARGB(255, 46, 60, 125),
            ],
          ),
        ),
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 48),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.9),
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: darkBlue.withOpacity(0.15),
                      blurRadius: 20,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Column(
                        children: [
                          Text(
                            'Create Account',
                            style: TextStyle(
                              color: darkBlue,
                              fontSize: 30,
                              fontWeight: FontWeight.bold,
                            ),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Sign up to manage your place in line',
                            style: TextStyle(color: Colors.grey[600], fontSize: 15),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 32),

                    // email
                    TextField(
                      controller: _email,
                      keyboardType: TextInputType.emailAddress,
                      decoration: InputDecoration(
                        labelText: 'Email',
                        prefixIcon: Icon(Icons.email_outlined,
                            color: lightBlue.withOpacity(0.8)),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(40),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderSide: BorderSide(color: lightBlue, width: 2),
                          borderRadius: BorderRadius.circular(40),
                        ),
                        filled: true,
                        fillColor: Colors.grey[100],
                      ),
                    ),
                    const SizedBox(height: 12),

                    // password
                    TextField(
                      controller: _pw,
                      obscureText: _obscure1,
                      decoration: InputDecoration(
                        labelText: 'Password (min 8 chars)',
                        prefixIcon: Icon(Icons.lock_outline,
                            color: lightBlue.withOpacity(0.8)),
                        suffixIcon: IconButton(
                          icon: Icon(
                            _obscure1 ? Icons.visibility_off : Icons.visibility,
                            color: Colors.grey[600],
                          ),
                          onPressed: () => setState(() => _obscure1 = !_obscure1),
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(40),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderSide: BorderSide(color: lightBlue, width: 2),
                          borderRadius: BorderRadius.circular(40),
                        ),
                        filled: true,
                        fillColor: Colors.grey[100],
                      ),
                    ),
                    const SizedBox(height: 12),

                    // confirm password
                    TextField(
                      controller: _pw2,
                      obscureText: _obscure2,
                      decoration: InputDecoration(
                        labelText: 'Confirm Password',
                        prefixIcon: Icon(Icons.lock_person_outlined,
                            color: lightBlue.withOpacity(0.8)),
                        suffixIcon: IconButton(
                          icon: Icon(
                            _obscure2 ? Icons.visibility_off : Icons.visibility,
                            color: Colors.grey[600],
                          ),
                          onPressed: () => setState(() => _obscure2 = !_obscure2),
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(40),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderSide: BorderSide(color: lightBlue, width: 2),
                          borderRadius: BorderRadius.circular(40),
                        ),
                        filled: true,
                        fillColor: Colors.grey[100],
                      ),
                    ),

                    const SizedBox(height: 16),

                    // "Sign Up" button
                    SizedBox(
                      width: double.infinity,
                      height: 55,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: lightBlue,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(40),
                          ),
                          textStyle: const TextStyle(
                            fontSize: 18, fontWeight: FontWeight.w600),
                          shadowColor: darkBlue.withOpacity(0.3),
                          elevation: 6,
                        ),
                        onPressed: _loading ? null : _signUp,
                        child: _loading
                            ? const CircularProgressIndicator(color: Colors.white)
                            : const Text('Sign Up'),
                      ),
                    ),

                    const SizedBox(height: 24),

                    // business signup button
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: OutlinedButton.icon(
                        onPressed: _loading ? null : _openBusinessSignup,
                        icon: const Icon(Icons.store_mall_directory_outlined),
                        label: const Text('Not a customer? Register your business'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: lightBlue,
                          side: BorderSide(color: lightBlue.withOpacity(0.6)),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(40),
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 16),

                    // "Already have an account? Log In" text; only 'Log In' is a button)
                    Center(
                      child: RichText(
                        text: TextSpan(
                          text: "Already have an account? ",
                          style: TextStyle(color: Colors.grey[700]),
                          children: [
                            TextSpan(
                              text: 'Log In',
                              style: const TextStyle(
                                color: lightBlue,
                                fontWeight: FontWeight.w600,
                              ),
                              recognizer: TapGestureRecognizer()
                                ..onTap = () => context.go('/login'),
                            ),
                          ],
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
