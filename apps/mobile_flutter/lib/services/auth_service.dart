import 'package:firebase_auth/firebase_auth.dart';

// tiny wrapper around FirebaseAuth so we do not sprinkle auth calls everywhere
class AuthService {
  final _auth = FirebaseAuth.instance;

  // Stream to watch sign-in / sign-out
  Stream<User?> authStateChanges() => _auth.authStateChanges();

  // Email/password sign in
  Future<UserCredential> signIn({
    required String email,
    required String password,
  }) {
    return _auth.signInWithEmailAndPassword(email: email, password: password);
  }

  // Email/password sign up (use if you add a signup screen)
  Future<UserCredential> signUp({
    required String email,
    required String password,
  }) {
    return _auth.createUserWithEmailAndPassword(email: email, password: password);
  }

  // Send password reset email
  Future<void> sendPasswordReset(String email) {
    return _auth.sendPasswordResetEmail(email: email);
  }

  // Sign out
  Future<void> signOut() => _auth.signOut();
}
