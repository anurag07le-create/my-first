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

  /// Email-free self sign-up via a server function (no confirmation email, so
  /// no rate limit), then signs the new user in. They have no role until the
  /// admin approves them.
  Future<void> selfSignUp(String email, String pin, String name) async {
    await sb.rpc('public_signup', params: {
      'p_email': email.trim().toLowerCase(),
      'p_pin': pin,
      'p_name': name,
    });
    await signIn(email, pin);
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
  Future<void> requestRole(AppRole role, {String? fullName, String? photoPath, String? mobile, String? altMobile}) async {
    final id = uid;
    if (id == null) return;
    await sb.from('profiles').update({
      'role_requested': role.db,
      if (fullName != null) 'full_name': fullName,
      if (photoPath != null) 'photo_url': photoPath,
      if (mobile != null) 'mobile': mobile,
      if (altMobile != null && altMobile.isNotEmpty) 'alt_mobile': altMobile,
    }).eq('id', id);
  }

  /// Admin creates a login (worker or admin) with a temporary PIN; returns the
  /// new user id. The account must reset its PIN on first login.
  Future<String> adminCreateUser({
    required String email,
    required String pin,
    required AppRole role,
    required String name,
    String? mobile,
  }) async {
    final res = await sb.rpc('admin_create_user', params: {
      'p_email': email.trim().toLowerCase(),
      'p_pin': pin,
      'p_role': role.db,
      'p_name': name,
      'p_mobile': mobile,
    });
    return '${res ?? ''}';
  }

  /// Admin sets a person's full set of accesses (roles). Primary role mirrors.
  Future<void> adminSetRoles(String userId, List<AppRole> roles) async {
    await sb.rpc('admin_set_roles', params: {
      'p_user_id': userId,
      'p_roles': roles.map((r) => r.db).toList(),
    });
  }

  /// Admin resets a user's PIN to a fresh temporary one (returned to show).
  Future<String> adminResetPin(String userId) async {
    final res = await sb.rpc('admin_reset_pin', params: {'p_user_id': userId});
    return '${res ?? ''}';
  }

  /// Clear the must-reset flag after the user sets their own PIN.
  Future<void> clearMustReset() => sb.rpc('clear_must_reset');

  Future<void> signOut() => sb.auth.signOut();
}
