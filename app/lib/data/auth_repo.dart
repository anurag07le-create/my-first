import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/supabase.dart';
import '../models/enums.dart';
import '../models/profile.dart';

class AuthRepo {
  Stream<AuthState> get authChanges => sb.auth.onAuthStateChange;
  bool get signedIn => sb.auth.currentUser != null;

  /// Sign in with email + 6-digit PIN (the account password).
  Future<void> signIn(String email, String pin) async {
    await sb.auth.signInWithPassword(email: email.trim(), password: pin);
  }

  /// First-time login: create the account with email + PIN.
  /// Returns true if a session is active immediately (no email confirmation).
  Future<bool> signUp(String email, String pin, {String? fullName}) async {
    final res = await sb.auth.signUp(
      email: email.trim(),
      password: pin,
      data: {if (fullName != null) 'full_name': fullName},
    );
    return res.session != null;
  }

  /// Change the current user's PIN.
  Future<void> setPin(String pin) async {
    await sb.auth.updateUser(UserAttributes(password: pin));
  }

  Future<Profile?> loadProfile() async {
    final id = uid;
    if (id == null) return null;
    final row = await sb.from('profiles').select().eq('id', id).maybeSingle();
    return row == null ? null : Profile.fromMap(row);
  }

  Future<void> setLanguage(String lang) async {
    final id = uid;
    if (id == null) return;
    await sb.from('profiles').update({'language': lang}).eq('id', id);
  }

  /// Worker asks for a section; admin approves (sets the real role).
  Future<void> requestRole(AppRole role, {String? fullName}) async {
    final id = uid;
    if (id == null) return;
    await sb.from('profiles').update({
      'role_requested': role.db,
      if (fullName != null) 'full_name': fullName,
    }).eq('id', id);
  }

  /// Admin: calls a server-side function (service key) to reset a worker's PIN.
  Future<String> adminResetPin(String workerUserId) async {
    final res = await sb.functions.invoke('admin-reset-pin',
        body: {'user_id': workerUserId});
    final data = res.data;
    if (data is Map && data['temp_pin'] != null) return '${data['temp_pin']}';
    return '';
  }

  Future<void> signOut() => sb.auth.signOut();
}
