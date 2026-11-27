import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';
import 'login_screen.dart';
import 'my_events_screen.dart';

Future<void> _logout(BuildContext context) async {
  try {
    await AuthService().signOut();
  } catch (error) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('No se pudo cerrar sesión: $error')),
    );
    return;
  }
  if (!context.mounted) return;
  Navigator.of(context).pushAndRemoveUntil(
    MaterialPageRoute(builder: (_) => const LoginScreen()),
    (_) => false,
  );
}

/// Vista de solo lectura del perfil; el engranaje abre la edición.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _authService = AuthService();

  Map<String, dynamic>? _profile;
  bool _loading = true;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final profile = await _authService.fetchProfile();
      if (!mounted) return;
      setState(() {
        _profile = profile;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loadError = 'No se pudo cargar tu perfil: $error';
        _loading = false;
      });
    }
  }

  Future<void> _openSettings() async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => EditProfileScreen(profile: _profile!)),
    );
    if (saved == true) _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _loadError != null
                ? _errorView()
                : _view(),
      ),
    );
  }

  Widget _errorView() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_loadError!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.pink)),
            const SizedBox(height: 12),
            TextButton(onPressed: _load, child: const Text('Reintentar')),
            TextButton(
              onPressed: () => _logout(context),
              child: const Text('Cerrar sesión',
                  style: TextStyle(color: AppColors.pink)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _view() {
    final p = _profile!;
    final city = p['ciudad']?.toString();

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 24),
      child: Column(
        children: [
          Row(
            children: [
              const BackButton(color: Colors.white),
              const Expanded(
                child: Text('Mi perfil',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w800)),
              ),
              PopupMenuButton<VoidCallback>(
                tooltip: 'Opciones',
                icon: const Icon(Icons.settings_outlined, color: Colors.white),
                color: AppColors.card,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: const BorderSide(color: AppColors.border),
                ),
                onSelected: (action) => action(),
                itemBuilder: (_) => [
                  PopupMenuItem(
                    value: _openSettings,
                    child: const ListTile(
                      leading: Icon(Icons.edit_outlined, color: Colors.white),
                      title: Text('Editar perfil'),
                    ),
                  ),
                  PopupMenuItem(
                    value: () => _logout(context),
                    child: const ListTile(
                      leading: Icon(Icons.logout, color: AppColors.pink),
                      title: Text('Cerrar sesión',
                          style: TextStyle(color: AppColors.pink)),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 24),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Column(
              children: [
                // Contenedor de la foto; se llenará cuando exista el bucket.
                Container(
                  width: 128,
                  height: 128,
                  padding: const EdgeInsets.all(3),
                  decoration: const BoxDecoration(
                      gradient: AppColors.gradient, shape: BoxShape.circle),
                  child: const CircleAvatar(
                    backgroundColor: AppColors.card,
                    child: Icon(Icons.person,
                        size: 64, color: AppColors.textDim),
                  ),
                ),
                const SizedBox(height: 20),
                Text(p['nombre']?.toString() ?? '',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.w800)),
                const SizedBox(height: 12),
                _infoRow(Icons.mail_outline, p['email']?.toString() ?? ''),
                const SizedBox(height: 8),
                _infoRow(Icons.place_outlined, city ?? 'Sin ciudad preferente'),
                const SizedBox(height: 24),
                Container(
                  decoration: BoxDecoration(
                    color: AppColors.card,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: ListTile(
                    leading: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppColors.cyan.withOpacity(0.15),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.campaign,
                          color: AppColors.cyan, size: 20),
                    ),
                    title: const Text(
                      'Mis Eventos Creados',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                    subtitle: const Text(
                      'Edita la descripción, estado y detalles de tus eventos',
                      style:
                          TextStyle(color: AppColors.textDim, fontSize: 11),
                    ),
                    trailing: const Icon(Icons.chevron_right,
                        color: AppColors.textDim),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) =>
                            const MyEventsScreen(showBackButton: true),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _infoRow(IconData icon, String text) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(icon, size: 16, color: AppColors.textDim),
        const SizedBox(width: 6),
        Flexible(
          child: Text(text,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: AppColors.textDim, fontSize: 13)),
        ),
      ],
    );
  }
}

/// Edición del perfil. Regresa `true` al guardar para que la vista se recargue.
class EditProfileScreen extends StatefulWidget {
  final Map<String, dynamic> profile;

  const EditProfileScreen({super.key, required this.profile});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _name =
      TextEditingController(text: widget.profile['nombre']?.toString());
  final _authService = AuthService();

  late String? _city = widget.profile['ciudad']?.toString();
  late bool _priority = widget.profile['acceso_prioritario'] as bool? ?? true;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);

    try {
      await _authService.updateProfile(
        name: _name.text,
        city: _city,
        priorityAccess: _priority,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Perfil actualizado')),
      );
      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se pudo guardar: $error')),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text('Editar perfil',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                EventSeekField(
                  label: 'Nombre completo',
                  hint: 'Ej. Mateo Valenzuela',
                  icon: Icons.person_outline,
                  controller: _name,
                  validator: (v) => (v == null || v.trim().length < 3)
                      ? 'Ingresa tu nombre'
                      : null,
                ),
                const SizedBox(height: 18),
                const Row(
                  children: [
                    Icon(Icons.explore_outlined,
                        size: 14, color: AppColors.cyan),
                    SizedBox(width: 6),
                    Text('Ciudad de exploración',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w700)),
                  ],
                ),
                const SizedBox(height: 10),
                CityChips(
                  selected: _city,
                  onSelected: (c) => setState(() => _city = c),
                ),
                const SizedBox(height: 18),
                Container(
                  decoration: BoxDecoration(
                    color: AppColors.card,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: SwitchListTile(
                    value: _priority,
                    activeThumbColor: AppColors.cyan,
                    onChanged: (v) => setState(() => _priority = v),
                    title: const Text('Acceso prioritario y preventas secretas',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w700)),
                    subtitle: const Text(
                        'Recibe avisos tempranos antes del agotamiento general de entradas.',
                        style:
                            TextStyle(color: AppColors.textDim, fontSize: 10)),
                  ),
                ),
                const SizedBox(height: 22),
                GradientButton(
                    label: 'Guardar Cambios',
                    loading: _saving,
                    onPressed: _save),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
