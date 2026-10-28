import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';
import 'home_screen.dart';
import '../services/auth_service.dart';

class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key});

  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();

  final _cities = const ['Barcelona, ES', 'Madrid, ES', 'CDMX, MX', 'Bogotá, CO'];
  String _city = 'Barcelona, ES';
  bool _hide = true;
  bool _priority = true;
  bool _loading = false;
  int _strength = 0;
  final _authService = AuthService();

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  int _calcStrength(String p) {
    int s = 0;
    if (p.length >= 8) s++;
    if (RegExp(r'[A-Z]').hasMatch(p)) s++;
    if (RegExp(r'[0-9]').hasMatch(p)) s++;
    if (RegExp(r'[^A-Za-z0-9]').hasMatch(p)) s++;
    return s;
  }

  String get _strengthLabel =>
      ['VACÍO', 'DÉBIL', 'MEDIA', 'BUENA', 'FUERTE'][_strength];

  Color get _strengthColor {
    if (_strength <= 1) return AppColors.pink;
    if (_strength == 2) return Colors.amber;
    return AppColors.cyan;
  }

  Future<void> _signup() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);

    try {
      final response = await _authService.signUp(
        name: _name.text,
        email: _email.text,
        password: _password.text,
        city: _city,
        priorityAccess: _priority,
      );

      if (!mounted) return;
      if (response.session == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Cuenta creada. Confirma tu correo y después inicia sesión.',
            ),
          ),
        );
        Navigator.of(context).pop();
        return;
      }

      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const HomeScreen()),
        (_) => false,
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se pudo crear la cuenta: $error')),
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        title: const EventSeekLogo(),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                HeroCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppColors.cyan.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Text('ÚNETE A LA COMUNIDAD NOCTURNA',
                            style: TextStyle(
                                color: AppColors.cyan,
                                fontSize: 9,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.8)),
                      ),
                      const SizedBox(height: 10),
                      ShaderMask(
                        shaderCallback: (r) =>
                            AppColors.gradient.createShader(r),
                        child: const Text('Crea tu cuenta',
                            style: TextStyle(
                                color: Colors.white,
                                fontSize: 28,
                                fontWeight: FontWeight.w800)),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Descubre conciertos, festivales y fiestas exclusivas cerca de ti con la vibra exacta que buscas.',
                        style:
                            TextStyle(color: AppColors.textDim, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 22),
                EventSeekField(
                  label: 'Nombre completo',
                  hint: 'Ej. Mateo Valenzuela',
                  icon: Icons.person_outline,
                  controller: _name,
                  validator: (v) => (v == null || v.trim().length < 3)
                      ? 'Ingresa tu nombre'
                      : null,
                ),
                const SizedBox(height: 16),
                EventSeekField(
                  label: 'Correo electrónico',
                  hint: 'mateo@eventseek.com',
                  icon: Icons.mail_outline,
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) return 'Ingresa tu correo';
                    final ok = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v.trim());
                    return ok ? null : 'Correo no válido';
                  },
                ),
                const SizedBox(height: 16),
                EventSeekField(
                  label: 'Contraseña',
                  hint: 'Mínimo 8 caracteres',
                  icon: Icons.lock_outline,
                  controller: _password,
                  obscure: _hide,
                  onChanged: (v) => setState(() => _strength = _calcStrength(v)),
                  validator: (v) =>
                      (v == null || v.length < 8) ? 'Mínimo 8 caracteres' : null,
                  labelTrailing: Text('NIVEL: $_strengthLabel',
                      style: TextStyle(
                          color: _strengthColor,
                          fontSize: 9,
                          fontWeight: FontWeight.w800)),
                  trailing: IconButton(
                    icon: Icon(
                        _hide ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                        size: 18,
                        color: AppColors.textDim),
                    onPressed: () => setState(() => _hide = !_hide),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: List.generate(4, (i) {
                    final active = i < _strength;
                    return Expanded(
                      child: Container(
                        height: 4,
                        margin: EdgeInsets.only(right: i == 3 ? 0 : 6),
                        decoration: BoxDecoration(
                          color: active ? _strengthColor : AppColors.border,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    );
                  }),
                ),
                const SizedBox(height: 6),
                const Text('8+ caracteres, con números y símbolos',
                    style: TextStyle(color: AppColors.textDim, fontSize: 10)),
                const SizedBox(height: 18),
                Row(
                  children: const [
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
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _cities.map((c) {
                    final selected = c == _city;
                    return ChoiceChip(
                      label: Text(c),
                      selected: selected,
                      onSelected: (_) => setState(() => _city = c),
                      showCheckmark: false,
                      labelStyle: TextStyle(
                          color: selected ? AppColors.cyan : Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w600),
                      backgroundColor: AppColors.field,
                      selectedColor: AppColors.cyan.withOpacity(0.15),
                      side: BorderSide(
                          color: selected ? AppColors.cyan : AppColors.border),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20)),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 18),
                InkWell(
                  onTap: () => setState(() => _priority = !_priority),
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.card,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Row(
                      children: [
                        Checkbox(
                          value: _priority,
                          activeColor: AppColors.cyan,
                          onChanged: (v) =>
                              setState(() => _priority = v ?? false),
                        ),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Acceso prioritario y preventas secretas',
                                  style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700)),
                              SizedBox(height: 2),
                              Text(
                                  'Recibe avisos tempranos antes del agotamiento general de entradas.',
                                  style: TextStyle(
                                      color: AppColors.textDim, fontSize: 10)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 22),
                GradientButton(
                    label: 'Crear Cuenta',
                    loading: _loading,
                    onPressed: _signup),
                const SizedBox(height: 22),
                Center(
                  child: GestureDetector(
                    onTap: () => Navigator.of(context).pop(),
                    child: const Text.rich(
                      TextSpan(
                        text: '¿Ya tienes cuenta en EventSeek? ',
                        style: TextStyle(color: AppColors.textDim, fontSize: 13),
                        children: [
                          TextSpan(
                            text: 'Inicia sesión',
                            style: TextStyle(
                                color: AppColors.purple,
                                fontWeight: FontWeight.w800),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}