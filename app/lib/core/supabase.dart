import 'package:supabase_flutter/supabase_flutter.dart';

/// Shortcut to the initialised Supabase client.
SupabaseClient get sb => Supabase.instance.client;

/// Current signed-in auth user id, or null.
String? get uid => sb.auth.currentUser?.id;
