import 'package:supabase_flutter/supabase_flutter.dart';

import '../supabase_client.dart';

class AuthService {
  Future<void> signIn({
    required String email,
    required String password,
  }) async {
    final response = await supabase.auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );

    final user = response.user;
    if (user == null) {
      throw StateError('Supabase no devolvió el usuario autenticado.');
    }

    // Comprueba que la cuenta de Auth tenga su perfil enlazado en usuarios.
    final profile = await supabase
        .from('usuarios')
        .select('id')
        .eq('auth_user_id', user.id)
        .maybeSingle();

    if (profile == null) {
      throw StateError(
        'La sesión se creó, pero falta el perfil en usuarios. '
        'Revisa que hayas ejecutado setup_auth_profile.sql en Supabase.',
      );
    }
  }

  Future<Map<String, dynamic>> fetchProfile() {
    return supabase
        .from('usuarios')
        .select('nombre,email,ciudad,acceso_prioritario')
        .eq('auth_user_id', supabase.auth.currentUser!.id)
        .single();
  }

  Future<void> updateProfile({
    required String name,
    required String? city,
    required bool priorityAccess,
  }) async {
    final rows = await supabase
        .from('usuarios')
        .update({
          'nombre': name.trim(),
          'ciudad': city,
          'acceso_prioritario': priorityAccess,
        })
        .eq('auth_user_id', supabase.auth.currentUser!.id)
        .select('id');

    // Sin la política de UPDATE, Supabase no da error: simplemente no cambia filas.
    if (rows.isEmpty) {
      throw StateError(
        'No se actualizó el perfil. '
        'Vuelve a ejecutar setup_auth_profile.sql en Supabase.',
      );
    }
  }

  Future<void> signOut() => supabase.auth.signOut();

  Future<AuthResponse> signUp({
    required String name,
    required String email,
    required String password,
    required String city,
    required bool priorityAccess,
  }) {
    return supabase.auth.signUp(
      email: email.trim(),
      password: password,
      data: {
        'full_name': name.trim(),
        'city': city,
        'priority_access': priorityAccess,
      },
    );
  }
}
