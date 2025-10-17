import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:go_router/go_router.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../services/auth_service.dart';

class SignUpPage extends StatefulWidget {
  const SignUpPage({super.key});

  @override
  State<SignUpPage> createState() => _SignUpPageState();
}

class _SignUpPageState extends State<SignUpPage> {
  final _email = TextEditingController();
  final _code  = TextEditingController();
  final _pw    = TextEditingController();
  final _pw2   = TextEditingController();

  bool _loading = false;
  bool _codeSending = false;
  bool _codeSent = false;
  bool _obscure1 = true;
  bool _obscure2 = true;

  String? _generatedCode;

  // quick email check (simple) // before existing account verification
  final _emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  Future<void> _sendCode() async {
    if (!_emailRegex.hasMatch(_email.text.trim())) {
      _snack('Enter a valid email first.');
      return;
    }
    setState(() => _codeSending = true);
    await Future.delayed(const Duration(milliseconds: 500)); // simulate loading
    // generate a 6-digit code
    _generatedCode = '123456';
    setState(() {
      _codeSent = true;
      _codeSending = false;
    });
    _snack('Verification code sent to ${_email.text} (enter this for now: $_generatedCode)');
  }

  Future<void> _signUp() async {
    // basic validation before checking existing account (database comparison)
    final email = _email.text.trim();
    final pw = _pw.text;
    final pw2 = _pw2.text;
    final code = _code.text.trim();

    if (!_emailRegex.hasMatch(email)) {
      _snack('Please enter a valid email.');
      return;
    }
    if (!_codeSent) {
      _snack('Please send a verification code first.');
      return;
    }
    if (_generatedCode == null || code != _generatedCode) {
      _snack('Incorrect verification code.');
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
    // simulate signup loading
    await Future.delayed(const Duration(milliseconds: 600));
    if (!mounted) return;
    context.go('/'); // if success → go home
  }

  void _snack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  void dispose() {
    _email.dispose();
    _code.dispose();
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

                    // send code button
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        onPressed: _codeSending ? null : _sendCode,
                        icon: _codeSending
                            ? const SizedBox(
                                width: 16, height: 16,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.mark_email_read_outlined),
                        label: Text(
                          _codeSent ? 'Resend Code' : 'Send Verification Code',
                          style: const TextStyle(
                            color: orange,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),

                    // verification code input (shows after sending)
                    if (_codeSent) ...[
                      const SizedBox(height: 8),
                      TextField(
                        controller: _code,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          labelText: 'Verification Code',
                          prefixIcon: Icon(Icons.verified_outlined,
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
                    ],

                    const SizedBox(height: 20),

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

 