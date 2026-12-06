import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'market_design.dart';
import 'market_state.dart';
import 'market_errors.dart';
import 'market_welcome.dart';
import 'native_google.dart';

String? get authRedirect =>
    kIsWeb ? Uri.base.origin : 'pucallpamarket://auth-callback';

/// The public part of the app has its own scaffold, outside the market routes.
class MarketAuthPage extends StatefulWidget {
  const MarketAuthPage({
    super.key,
    required this.market,
    this.initialMode = 'login',
    this.changePassword = false,
  });
  final MarketState market;
  final String initialMode;
  final bool changePassword;
  @override
  State<MarketAuthPage> createState() => _MarketAuthPageState();
}

class _MarketAuthPageState extends State<MarketAuthPage> {
  final scroll = ScrollController();
  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  void toTop() {
    if (scroll.hasClients) scroll.jumpTo(0);
  }

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: SystemUiOverlayStyle.dark,
    child: Scaffold(
      backgroundColor: const Color(0xFFFFFAF7),
      appBar: widget.changePassword
          ? AppBar(
              backgroundColor: const Color(0xFFFFFAF7),
              title: const Text('Cambiar contraseña'),
            )
          : null,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: SingleChildScrollView(
              key: const ValueKey('auth-scroll'),
              controller: scroll,
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
              child: AuthView(
                market: widget.market,
                initialMode: widget.initialMode,
                changePassword: widget.changePassword,
                onModeChanged: toTop,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class AuthView extends StatefulWidget {
  const AuthView({
    super.key,
    required this.market,
    this.changePassword = false,
    this.initialMode = 'login',
    this.onModeChanged,
  });
  final MarketState market;
  final bool changePassword;
  final String initialMode;
  final VoidCallback? onModeChanged;
  @override
  State<AuthView> createState() => _AuthViewState();
}

class _AuthViewState extends State<AuthView> {
  final fullName = TextEditingController();
  final email = TextEditingController(),
      password = TextEditingController(),
      confirmation = TextEditingController(),
      code = TextEditingController();
  final form = GlobalKey<FormState>();
  late String mode;
  String? message;
  bool busy = false, hide = true, hideConfirmation = true, failed = false;

  @override
  void initState() {
    super.initState();
    mode = widget.changePassword || widget.market.recoveryRequested
        ? 'password'
        : widget.initialMode;
  }

  @override
  void didUpdateWidget(covariant AuthView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.market.recoveryRequested && mode != 'password') {
      mode = 'password';
      message = null;
      password.clear();
      confirmation.clear();
    }
  }

  @override
  void dispose() {
    fullName.dispose();
    email.dispose();
    password.dispose();
    confirmation.dispose();
    code.dispose();
    super.dispose();
  }

  void switchMode(String next) {
    if (busy) return;
    FocusScope.of(context).unfocus();
    form.currentState?.reset();
    setState(() {
      mode = next;
      message = null;
      failed = false;
      hide = hideConfirmation = true;
      password.clear();
      confirmation.clear();
      code.clear();
    });
    widget.onModeChanged?.call();
  }

  Future<void> google() async {
    final client = widget.market.client;
    if (busy || client == null) return;
    setState(() {
      busy = true;
      message = null;
    });
    try {
      if (await signInWithNativeGoogle(client)) await widget.market.refresh();
    } catch (e, stackTrace) {
      if (mounted) {
        setState(() {
          message = friendlyError(e, stackTrace: stackTrace);
          failed = true;
        });
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> submit() async {
    if (busy || !form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    final auth = widget.market.client?.auth;
    if (auth == null) {
      setState(() {
        message = 'No se pudo conectar. Inténtalo de nuevo.';
        failed = true;
      });
      return;
    }
    setState(() {
      busy = true;
      message = null;
      failed = false;
    });
    try {
      switch (mode) {
        case 'confirm':
          await auth.resend(
            type: OtpType.signup,
            email: email.text.trim(),
            emailRedirectTo: authRedirect,
          );
          if (mounted) {
            setState(
              () => message =
                  'Solicitud aceptada. Revisa tu bandeja de entrada y el correo no deseado.',
            );
          }
          break;
        case 'signup':
          final response = await auth.signUp(
            data: {'full_name': fullName.text.trim()},
            email: email.text.trim(),
            password: password.text,
            emailRedirectTo: authRedirect,
          );
          TextInput.finishAutofillContext();
          if (mounted && response.session == null) {
            password.clear();
            confirmation.clear();
            setState(() => mode = 'confirm');
            widget.onModeChanged?.call();
          }
          break;
        case 'reset':
          await auth.resetPasswordForEmail(
            email.text.trim(),
            redirectTo: authRedirect,
          );
          if (mounted) {
            setState(() => mode = 'verify');
            widget.onModeChanged?.call();
          }
          break;
        case 'verify':
          final response = await auth.verifyOTP(
            email: email.text.trim(),
            token: code.text.trim(),
            type: OtpType.recovery,
          );
          if (response.session == null) {
            throw const MarketUserException('No se pudo verificar el código.');
          }
          if (mounted) setState(() => mode = 'password');
          break;
        case 'password':
          await auth.updateUser(UserAttributes(password: password.text));
          TextInput.finishAutofillContext();
          if (widget.market.recoveryRequested) {
            widget.market.completePasswordRecovery();
          }
          if (mounted) {
            password.clear();
            confirmation.clear();
            setState(() => mode = 'done');
          }
          break;
        default:
          await auth.signInWithPassword(
            email: email.text.trim(),
            password: password.text,
          );
          TextInput.finishAutofillContext();
      }
    } catch (e, stackTrace) {
      if (mounted) {
        setState(() {
          if (mode == 'login' &&
              e is AuthException &&
              e.code == 'email_not_confirmed') {
            mode = 'confirm';
            password.clear();
          }
          message = friendlyError(e, stackTrace: stackTrace);
          failed = true;
        });
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  InputDecoration decoration(
    String hint,
    IconData icon, {
    Widget? suffix,
    String? helper,
  }) => InputDecoration(
    hintText: hint,
    helperText: helper,
    helperMaxLines: 2,
    hintStyle: const TextStyle(color: Color(0xFF9B9197), fontSize: 14),
    filled: true,
    fillColor: Colors.white,
    prefixIcon: Icon(icon, size: 20, color: marketMuted),
    suffixIcon: suffix,
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 17),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: Color(0xFFE2D9DC)),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: Color(0xFFE2D9DC)),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: actionRed, width: 1.5),
    ),
    errorMaxLines: 2,
  );

  Widget label(String title) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(
      title,
      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
    ),
  );

  Widget primary(String title, VoidCallback? onTap) => SizedBox(
    width: double.infinity,
    child: FilledButton(
      onPressed: busy ? null : onTap,
      style: FilledButton.styleFrom(
        backgroundColor: actionRed,
        foregroundColor: Colors.white,
        minimumSize: const Size(0, 54),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
        textStyle: const TextStyle(
          fontFamily: 'Lufga',
          fontSize: 15,
          fontWeight: FontWeight.w700,
        ),
      ),
      child: busy
          ? const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: Colors.white,
              ),
            )
          : Text(title),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final title = switch (mode) {
      'signup' => 'Crea tu cuenta',
      'reset' => '¿Olvidaste tu contraseña?',
      'verify' => 'Revisa tu correo',
      'confirm' => 'Confirma tu correo',
      'password' => 'Nueva contraseña',
      'done' => 'Todo listo',
      _ => 'Inicia sesión',
    };
    final subtitle = switch (mode) {
      'signup' =>
        'Tu cuenta para comprar en los comercios de Pucallpa y seguir cada pedido.',
      'reset' => 'Escribe tu correo y te ayudaremos a recuperar el acceso.',
      'verify' =>
        'Si hay una cuenta con ese correo, recibirás un enlace de recuperación. Ábrelo en este teléfono o ingresa el código, si el mensaje lo incluye.',
      'confirm' =>
        'Busca el enlace de confirmación en ${email.text.trim()}, también en correo no deseado. Si no aparece, puedes solicitar otro.',
      'password' =>
        'Elige una contraseña de al menos 8 caracteres para proteger tu cuenta.',
      'done' => 'Tu contraseña se actualizó correctamente.',
      _ =>
        'Qué bueno verte de nuevo. Entra y encuentra tus comercios favoritos.',
    };
    final credentials = ['login', 'signup'].contains(mode);
    final hasPassword = ['login', 'signup', 'password'].contains(mode);
    return AutofillGroup(
      child: Form(
        key: form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const MarketLockup(),
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFE7EE),
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: const Icon(
                    Icons.storefront_outlined,
                    color: actionRed,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 34),
            Row(
              children: [
                Container(width: 24, height: 3, color: actionRed),
                const SizedBox(width: 8),
                Text(
                  mode == 'signup' ? 'TU BARRIO TE ESPERA' : 'CERCA DE TI',
                  style: const TextStyle(
                    color: actionRed,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.8,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 13),
            Text(
              title,
              style: const TextStyle(
                fontSize: 32,
                height: 1.12,
                fontWeight: FontWeight.w900,
                letterSpacing: -1.2,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              subtitle,
              style: const TextStyle(
                fontSize: 14,
                height: 1.5,
                color: marketMuted,
              ),
            ),
            const SizedBox(height: 28),
            if (credentials && nativeGooglePlatform) ...[
              OutlinedButton.icon(
                key: const ValueKey('auth-google'),
                onPressed: busy || !googleReady ? null : google,
                icon: SvgPicture.asset(
                  'assets/images/google-g-2015.svg',
                  width: 24,
                  height: 24,
                  excludeFromSemantics: true,
                ),
                label: const Text('Continuar con Google'),
                style: OutlinedButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: marketInk,
                  disabledForegroundColor: marketMuted,
                  side: const BorderSide(color: Color(0xFFE2D9DC)),
                  minimumSize: const Size(0, 52),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(15),
                  ),
                  textStyle: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    fontFamily: 'Lufga',
                  ),
                ),
              ),
              if (!googleReady)
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: Text(
                    'Disponible pronto. Puedes continuar con tu correo.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: marketMuted, fontSize: 11),
                  ),
                ),
              const SizedBox(height: 20),
              const Row(
                children: [
                  Expanded(child: Divider(color: Color(0xFFE5DADD))),
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: 14),
                    child: Text(
                      'o con tu correo',
                      style: TextStyle(fontSize: 12, color: marketMuted),
                    ),
                  ),
                  Expanded(child: Divider(color: Color(0xFFE5DADD))),
                ],
              ),
              const SizedBox(height: 20),
            ],
            if (['confirm', 'verify', 'done'].contains(mode)) ...[
              Container(
                height: 90,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: const Color(0xFFFFE7EE),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Icon(
                  mode == 'done'
                      ? Icons.check_circle_outline
                      : Icons.mark_email_read_outlined,
                  size: 40,
                  color: actionRed,
                ),
              ),
              const SizedBox(height: 24),
            ],
            if (credentials || mode == 'reset') ...[
              if (mode == 'signup') ...[
                label('Nombre completo'),
                TextFormField(
                  key: const ValueKey('auth-name'),
                  controller: fullName,
                  enabled: !busy,
                  autofillHints: const [AutofillHints.name],
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                  maxLength: 100,
                  decoration: decoration(
                    '¿Cómo te llamas?',
                    Icons.person_outline,
                  ).copyWith(counterText: ''),
                  validator: (v) =>
                      (v ?? '').trim().length < 2 ? 'Escribe tu nombre.' : null,
                ),
                const SizedBox(height: 18),
              ],
              label('Correo electrónico'),
              TextFormField(
                key: const ValueKey('auth-email'),
                controller: email,
                enabled: !busy,
                keyboardType: TextInputType.emailAddress,
                textInputAction: mode == 'reset'
                    ? TextInputAction.done
                    : TextInputAction.next,
                autofillHints: const [
                  AutofillHints.email,
                  AutofillHints.username,
                ],
                autocorrect: false,
                decoration: decoration(
                  'tucorreo@ejemplo.com',
                  Icons.mail_outline,
                ),
                validator: (v) =>
                    RegExp(
                      r'^[^\s@]+@[^\s@]+\.[^\s@]+$',
                    ).hasMatch(v?.trim() ?? '')
                    ? null
                    : 'Escribe un correo válido.',
                onFieldSubmitted: mode == 'reset' ? (_) => submit() : null,
              ),
              const SizedBox(height: 18),
            ],
            if (hasPassword) ...[
              label('Contraseña'),
              TextFormField(
                key: const ValueKey('auth-password'),
                controller: password,
                enabled: !busy,
                obscureText: hide,
                autocorrect: false,
                enableSuggestions: false,
                textInputAction: mode == 'login'
                    ? TextInputAction.done
                    : TextInputAction.next,
                autofillHints: mode == 'login'
                    ? const [AutofillHints.password]
                    : const [AutofillHints.newPassword],
                decoration: decoration(
                  mode == 'login' ? 'Tu contraseña' : 'Al menos 8 caracteres',
                  Icons.lock_outline,
                  suffix: IconButton(
                    tooltip: hide ? 'Mostrar contraseña' : 'Ocultar contraseña',
                    onPressed: () => setState(() => hide = !hide),
                    icon: Icon(
                      hide
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      size: 20,
                    ),
                  ),
                ),
                validator: (v) => (v ?? '').length < (mode == 'login' ? 1 : 8)
                    ? (mode == 'login'
                          ? 'Escribe tu contraseña.'
                          : 'Usa al menos 8 caracteres.')
                    : null,
                onFieldSubmitted: mode == 'login' ? (_) => submit() : null,
              ),
            ],
            if (mode == 'signup' || mode == 'password') ...[
              const SizedBox(height: 18),
              label('Confirma tu contraseña'),
              TextFormField(
                key: const ValueKey('auth-confirmation'),
                controller: confirmation,
                enabled: !busy,
                obscureText: hideConfirmation,
                autocorrect: false,
                enableSuggestions: false,
                textInputAction: TextInputAction.done,
                decoration: decoration(
                  'Repite tu contraseña',
                  Icons.lock_outline,
                  suffix: IconButton(
                    tooltip: hideConfirmation
                        ? 'Mostrar confirmación'
                        : 'Ocultar confirmación',
                    onPressed: () =>
                        setState(() => hideConfirmation = !hideConfirmation),
                    icon: Icon(
                      hideConfirmation
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      size: 20,
                    ),
                  ),
                ),
                validator: (v) => (v ?? '').isEmpty
                    ? 'Confirma tu contraseña.'
                    : v != password.text
                    ? 'Las contraseñas no coinciden.'
                    : null,
                onFieldSubmitted: (_) => submit(),
              ),
            ],
            if (mode == 'verify') ...[
              label('Código de recuperación'),
              TextFormField(
                key: const ValueKey('auth-code'),
                controller: code,
                enabled: !busy,
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.done,
                autofillHints: const [AutofillHints.oneTimeCode],
                decoration: decoration(
                  'Código del correo',
                  Icons.password_outlined,
                ),
                validator: (v) => (v ?? '').trim().length < 6
                    ? 'Escribe el código del correo.'
                    : null,
                onFieldSubmitted: (_) => submit(),
              ),
            ],
            if (mode == 'login')
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: busy ? null : () => switchMode('reset'),
                  child: const Text(
                    'Olvidé mi contraseña',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                ),
              ),
            if (message != null)
              Padding(
                padding: const EdgeInsets.only(top: 14),
                child: Semantics(
                  liveRegion: true,
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: failed
                          ? const Color(0xFFFFE7EE)
                          : const Color(0xFFE5F3EA),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      message!,
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.4,
                        color: failed ? actionRed : const Color(0xFF16613D),
                      ),
                    ),
                  ),
                ),
              ),
            SizedBox(height: mode == 'login' ? 8 : 24),
            primary(
              switch (mode) {
                'signup' => 'Crear cuenta',
                'reset' => 'Enviar enlace',
                'verify' => 'Verificar código',
                'confirm' => 'Ya confirmé: iniciar sesión',
                'password' => 'Guardar contraseña',
                'done' => 'Volver a mi cuenta',
                _ => 'Iniciar sesión',
              },
              mode == 'confirm'
                  ? () => switchMode('login')
                  : mode == 'done'
                  ? () => Navigator.of(context).maybePop()
                  : submit,
            ),
            const SizedBox(height: 14),
            if (credentials)
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Flexible(
                    child: Text(
                      mode == 'login'
                          ? '¿Eres nuevo aquí?'
                          : '¿Ya tienes cuenta?',
                      style: const TextStyle(fontSize: 12, color: marketMuted),
                    ),
                  ),
                  TextButton(
                    onPressed: busy
                        ? null
                        : () =>
                              switchMode(mode == 'login' ? 'signup' : 'login'),
                    child: Text(
                      mode == 'login' ? 'Crear una cuenta' : 'Iniciar sesión',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            if (mode == 'confirm')
              TextButton(
                onPressed: busy ? null : submit,
                child: const Text('Reenviar confirmación'),
              ),
            if (['reset', 'verify', 'confirm'].contains(mode))
              TextButton(
                onPressed: busy
                    ? null
                    : () => switchMode(mode == 'confirm' ? 'signup' : 'login'),
                child: Text(
                  mode == 'confirm'
                      ? 'Usar otro correo'
                      : 'Volver al inicio de sesión',
                ),
              ),
            if (credentials) ...[
              const SizedBox(height: 12),
              const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.location_on_outlined,
                    size: 14,
                    color: marketMuted,
                  ),
                  SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      'Hecho para comprar cerca de ti.',
                      style: TextStyle(fontSize: 11, color: marketMuted),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
