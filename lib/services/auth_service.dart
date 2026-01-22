import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:google_sign_in/google_sign_in.dart';

class AuthService {
  final SupabaseClient _supabase = Supabase.instance.client;

  // Google Sign In instance (Remove hostedDomain temporarily)
  final GoogleSignIn _googleSignIn = GoogleSignIn(
    scopes: ['email', 'profile','openid'],
      serverClientId: '939407857811-9n1r9brdvqk89suq4l7kru3ebrf4qjf8.apps.googleusercontent.com'
    // Remove hostedDomain for now - add it back after testing
  );

  // Get current user
  User? get currentUser => _supabase.auth.currentUser;

  // Sign in with Google (Simplified version)
  Future<Map<String, dynamic>> signInWithGoogle() async {
    try {
      // Sign out first to ensure account chooser shows
      await _googleSignIn.signOut();

      final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();

      if (googleUser == null) {
        return {'success': false, 'message': 'Sign in cancelled'};
      }

      final GoogleSignInAuthentication googleAuth =
      await googleUser.authentication;

      final String? idToken = googleAuth.idToken;
      final String? accessToken = googleAuth.accessToken;

      if (idToken == null) {
        return {'success': false, 'message': 'Failed to get ID token. Please check Google Cloud Console setup.'};
      }

      print('ID Token: ${idToken.substring(0, 20)}...'); // Debug log
      print('Access Token: ${accessToken?.substring(0, 20)}...'); // Debug log

      // Verify college email AFTER successful sign-in
      if (!googleUser.email.endsWith('@citchennai.net')) {
        await _googleSignIn.signOut();
        return {
          'success': false,
          'message': 'Please use your college email (@citchennai.net)'
        };
      }

      // Sign in to Supabase with Google credentials
      final AuthResponse response = await _supabase.auth.signInWithIdToken(
        provider: OAuthProvider.google,
        idToken: idToken,
        accessToken: accessToken,
      );

      return {
        'success': true,
        'user': response.user,
        'email': googleUser.email,
      };
    } catch (e) {
      print('Sign in error: $e');
      return {'success': false, 'message': 'Sign in failed: $e'};
    }
  }

  // Sign out
  Future<void> signOut() async {
    await _googleSignIn.signOut();
    await _supabase.auth.signOut();
  }

  // Check if user is logged in
  bool isLoggedIn() {
    return _supabase.auth.currentUser != null;
  }
}
