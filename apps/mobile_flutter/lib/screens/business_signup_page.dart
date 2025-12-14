import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../services/auth_service.dart';
import '../services/user_service.dart';

// sign up screen for business owners, separate from the normal customer flow
class BusinessSignUpPage extends StatefulWidget {
  const BusinessSignUpPage({super.key});

  @override
  State<BusinessSignUpPage> createState() => _BusinessSignUpPageState();
}

class _BusinessSignUpPageState extends State<BusinessSignUpPage> {
  final _businessName = TextEditingController();
  final _email = TextEditingController();
  final _pw = TextEditingController();
  final _pw2 = TextEditingController();

  final _emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
  // quick list of categories we let the business pick from
  final List<String> _categories = const [
    'Restaurant',
    'Cafe',
    'Gym',
    'Retail',
    'Salon',
    'Other',
  ];

  String _selectedCategory = 'Restaurant';
  bool _loading = false;
  bool _obscure1 = true;
  bool _obscure2 = true;

  @override
  void dispose() {
    _businessName.dispose();
    _email.dispose();
    _pw.dispose();
    _pw2.dispose();
    super.dispose();
  }

  // main handler that validates the form and creates the business account plus queue
  Future<void> _signUpBusiness() async {
    final name = _businessName.text.trim();
    final email = _email.text.trim();
    final pw = _pw.text;
    final pw2 = _pw2.text;

    if (name.isEmpty) {
      _snack('Please enter your business name.');
      return;
    }
    if (!_emailRegex.hasMatch(email)) {
      _snack('Please enter a valid email.');
      return;
    }
    if (pw.length < 8) {
      _snack('Password must be at least 8 characters.');
      return;
    }
    if (pw != pw2) {
      _snack('Passwords do not match.');
      return;
    }

    setState(() => _loading = true);

    try {
      final cred = await AuthService().signUp(email: email, password: pw);
      final uid = cred.user?.uid;

      if (uid == null) {
        throw FirebaseAuthException(
          code: 'missing-user',
          message: 'Account could not be created.',
        );
      }

      await cred.user?.updateDisplayName(name);

      // Create queue doc owned by this business
      final queueRef =
          FirebaseFirestore.instance.collection('skipit-queues').doc();

      await queueRef.set({
        'name': name,
        'category': _selectedCategory,
        'ownerId': uid,
        'businessEmail': email,
        'description': 'Managed by $name on SkipIt',
        'waitTime': 'No wait',
        'status': 'open',
        'isOpen': true,
        'waitingCount': 0,
        'avgServiceRatePerMin': 4,
        'createdAt': FieldValue.serverTimestamp(),
        'imageUrl': '',
        'location': '',
      });

      await UserService.instance.saveUserRole(
        uid: uid,
        role: 'business',
        email: email,
        businessName: name,
        ownedQueueId: queueRef.id,
      );

      await cred.user?.sendEmailVerification();

      if (!mounted) return;
      _snack('Business created! You can now manage your queues.');
      context.go('/business-home');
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
      _snack('$friendly (code: ${e.code})');
    } catch (e) {
      _snack('Sign up failed. Please try again.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  // tiny helper to show feedback without repeating SnackBar code
  void _snack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    const orange = Color.fromARGB(255, 248, 149, 68);
    const darkBlue = Color.fromARGB(255, 0, 37, 96);
    const lightBlue = Color.fromARGB(255, 0, 20, 134);

    // gradient background with the business sign up form in the center
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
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
              constraints: const BoxConstraints(maxWidth: 460),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.92),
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
                            'Create Business Account',
                            style: TextStyle(
                              color: darkBlue,
                              fontSize: 28,
                              fontWeight: FontWeight.bold,
                            ),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Sign up to manage your queues on SkipIt',
                            style: TextStyle(
                              color: Colors.grey[600],
                              fontSize: 15,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 28),

                    TextField(
                      controller: _businessName,
                      decoration: InputDecoration(
                        labelText: 'Business Name',
                        prefixIcon: Icon(Icons.store_mall_directory_outlined,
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

                    TextField(
                      controller: _email,
                      keyboardType: TextInputType.emailAddress,
                      decoration: InputDecoration(
                        labelText: 'Business Email',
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

                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      decoration: BoxDecoration(
                        color: Colors.grey[100],
                        borderRadius: BorderRadius.circular(40),
                        border: Border.all(
                          color: lightBlue.withOpacity(0.2),
                          width: 1.2,
                        ),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          isExpanded: true,
                          value: _selectedCategory,
                          borderRadius: BorderRadius.circular(20),
                          items: _categories
                              .map(
                                (c) => DropdownMenuItem<String>(
                                  value: c,
                                  child: Text(c),
                                ),
                              )
                              .toList(),
                          onChanged: (v) {
                            if (v == null) return;
                            setState(() => _selectedCategory = v);
                          },
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),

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
                          onPressed: () =>
                              setState(() => _obscure1 = !_obscure1),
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
                          onPressed: () =>
                              setState(() => _obscure2 = !_obscure2),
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

                    const SizedBox(height: 18),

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
                        onPressed: _loading ? null : _signUpBusiness,
                        child: _loading
                            ? const CircularProgressIndicator(
                                color: Colors.white)
                            : const Text('Create Business Account'),
                      ),
                    ),

                    const SizedBox(height: 16),

                    Center(
                      child: RichText(
                        text: TextSpan(
                          text: "Want to sign up as a customer? ",
                          style: TextStyle(color: Colors.grey[700]),
                          children: [
                            TextSpan(
                              text: 'Back to Sign Up',
                              style: const TextStyle(
                                color: lightBlue,
                                fontWeight: FontWeight.w600,
                              ),
                              recognizer: TapGestureRecognizer()
                                ..onTap = () => context.go('/signup'),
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
