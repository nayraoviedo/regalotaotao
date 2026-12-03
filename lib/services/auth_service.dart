import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'user_service.dart';

class AuthService {
  AuthService._();
  static final instance = AuthService._();

  final _auth = FirebaseAuth.instance;

  Stream<User?> get authChanges => _auth.authStateChanges();
  String? get uid => _auth.currentUser?.uid;

  Future<void> signIn(String email, String password) =>
      _auth.signInWithEmailAndPassword(email: email, password: password);

  Future<void> register(String name, String email, String password) async {
    final cred = await _auth.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );
    await cred.user!.updateDisplayName(name);
    await UserService.instance.ensureProfile(
      cred.user!.uid,
      name,
      email: email,
    );
  }

  /// Cliente OAuth Web (tipo 3) de android/app/google-services.json.
  static const _googleWebClientId =
      '1094425418741-35aj3eeql5qpqj8u34nnninv09gn46b3.apps.googleusercontent.com';

  Future<void>? _googleSignInInit;

  /// Inicia sesión con Google. En web abre una ventana emergente; en
  /// Android/iOS usa google_sign_in nativo (Credential Manager en Android),
  /// que evita el flujo Generic IDP que falla en MIUI/HyperOS.
  /// Devuelve false si la persona cerró el selector sin elegir cuenta.
  Future<bool> signInWithGoogle() async {
    if (kIsWeb) return _signInWithGoogleWeb();
    return _signInWithGoogleNative();
  }

  Future<bool> _signInWithGoogleWeb() async {
    final provider = GoogleAuthProvider()
      ..setCustomParameters({'prompt': 'select_account'});
    try {
      final cred = await _auth.signInWithPopup(provider);
      await _guardarPerfil(cred);
      return true;
    } on FirebaseAuthException catch (e, st) {
      _logFirebaseError('web', e, st);
      const cancelled = {
        'popup-closed-by-user',
        'cancelled-popup-request',
        'web-context-canceled',
        'canceled',
      };
      if (cancelled.contains(e.code)) return false;
      // Cuando Google no está activado en Firebase, a veces llega como
      // internal-error con este texto.
      final msg = e.message ?? '';
      if (msg.contains('CONFIGURATION_NOT_FOUND') ||
          msg.contains('OPERATION_NOT_ALLOWED')) {
        throw FirebaseAuthException(
          code: 'operation-not-allowed',
          message: msg,
        );
      }
      rethrow;
    } catch (e, st) {
      _logError('web', e, st);
      rethrow;
    }
  }

  Future<bool> _signInWithGoogleNative() async {
    await (_googleSignInInit ??= GoogleSignIn.instance.initialize(
      serverClientId: _googleWebClientId,
    ));
    try {
      final googleUser = await GoogleSignIn.instance.authenticate();
      final idToken = googleUser.authentication.idToken;
      if (idToken == null || idToken.isEmpty) {
        throw FirebaseAuthException(
          code: 'missing-google-id-token',
          message: 'Google no devolvió un idToken. Revisa el cliente OAuth '
              'Web y el SHA-1 de la app en Firebase.',
        );
      }
      // google_sign_in 7.x ya no expone accessToken en authentication;
      // para Firebase basta el idToken.
      final credential = GoogleAuthProvider.credential(idToken: idToken);
      final cred = await _auth.signInWithCredential(credential);
      await _guardarPerfil(cred);
      return true;
    } on GoogleSignInException catch (e, st) {
      debugPrint(
        'Google Sign-In GoogleSignInException: code=${e.code}, '
        'description=${e.description}, details=${e.details}',
      );
      debugPrint('$st');
      if (e.code == GoogleSignInExceptionCode.canceled) return false;
      rethrow;
    } on FirebaseAuthException catch (e, st) {
      _logFirebaseError('nativo', e, st);
      if (e.code == 'canceled') return false;
      rethrow;
    } catch (e, st) {
      _logError('nativo', e, st);
      rethrow;
    }
  }

  Future<void> _guardarPerfil(UserCredential cred) async {
    final user = cred.user!;
    final name = user.displayName ?? user.email?.split('@').first ?? 'Yo';
    await UserService.instance.ensureProfile(
      user.uid,
      name,
      photoUrl: user.photoURL,
      email: user.email,
    );
  }

  void _logFirebaseError(String flujo, FirebaseAuthException e, StackTrace st) {
    debugPrint(
      'Google Sign-In ($flujo) FirebaseAuthException: '
      'code=${e.code}, message=${e.message}, '
      'email=${e.email}, credential=${e.credential}, '
      'phoneNumber=${e.phoneNumber}, tenantId=${e.tenantId}',
    );
    debugPrint('$st');
  }

  void _logError(String flujo, Object e, StackTrace st) {
    debugPrint('Google Sign-In ($flujo) error (${e.runtimeType}): $e');
    debugPrint('$st');
  }

  /// Envía el correo para restablecer la contraseña (en español).
  Future<void> sendPasswordReset(String email) async {
    await _auth.setLanguageCode('es');
    await _auth.sendPasswordResetEmail(
      email: email,
      // Al terminar, el botón del correo vuelve a la app en la web.
      actionCodeSettings: ActionCodeSettings(
        url: 'https://taotao-bd5ee.web.app/',
      ),
    );
  }

  Future<void> signOut() => _auth.signOut();

  /// Traduce los errores más comunes de Firebase Auth y de Google Sign-In.
  static String message(Object e) {
    if (e is GoogleSignInException) {
      switch (e.code) {
        case GoogleSignInExceptionCode.canceled:
          return 'Cancelaste el inicio de sesión con Google.';
        case GoogleSignInExceptionCode.clientConfigurationError:
        case GoogleSignInExceptionCode.providerConfigurationError:
          return 'La configuración de Google no es válida. Revisa el SHA-1 '
              'y el cliente OAuth Web en Firebase Console.';
        case GoogleSignInExceptionCode.uiUnavailable:
          return 'No se pudo abrir el selector de cuentas de Google. '
              'Intenta de nuevo.';
        case GoogleSignInExceptionCode.interrupted:
        case GoogleSignInExceptionCode.unknownError:
        case GoogleSignInExceptionCode.userMismatch:
          return 'No se pudo iniciar sesión con Google (${e.code.name}). '
              'Intenta de nuevo.';
      }
    }
    if (e is PlatformException) {
      return 'No se pudo iniciar sesión con Google (${e.code}). '
          '${e.message ?? ''}'
          .trim();
    }
    if (e is FirebaseAuthException) {
      switch (e.code) {
        case 'invalid-email':
          return 'El correo no es válido.';
        case 'user-not-found':
        case 'wrong-password':
        case 'invalid-credential':
          return 'Correo o contraseña incorrectos.';
        case 'email-already-in-use':
          return 'Ya existe una cuenta con ese correo.';
        case 'popup-blocked':
          return 'El navegador bloqueó la ventana de Google. Permite las '
              'ventanas emergentes e intenta de nuevo.';
        case 'operation-not-allowed':
          return 'Este método de inicio de sesión no está activado en Firebase.';
        case 'unauthorized-domain':
          return 'Esta dirección no está autorizada en Firebase. Agrégala en '
              'Authentication > Configuración > Dominios autorizados.';
        case 'web-storage-unsupported':
        case 'internal-error':
          return 'El navegador bloqueó el inicio con Google. Si usas Brave, '
              'baja los escudos (el león) para esta página o permite las '
              'cookies de terceros, y vuelve a intentar.';
        case 'network-request-failed':
          return 'No hay conexión. Revisa tu internet e intenta de nuevo.';
        case 'user-disabled':
          return 'Esta cuenta está desactivada.';
        case 'account-exists-with-different-credential':
          return 'Ya tienes una cuenta con ese correo. Entra con tu contraseña.';
        case 'missing-email':
          return 'Escribe tu correo.';
        case 'too-many-requests':
          return 'Demasiados intentos. Espera un momento y vuelve a probar.';
        case 'weak-password':
          return 'La contraseña debe tener al menos 6 caracteres.';
        case 'missing-google-id-token':
          return 'Google no devolvió el idToken. Revisa el SHA-1 y el cliente '
              'OAuth Web en Firebase Console.';
        case 'invalid-cert-hash':
          return 'La firma de esta app no está registrada en Firebase. Agrega '
              'su SHA-1 y SHA-256 en Firebase Console.';
      }
      // Mostramos el código para poder saber qué pasó.
      if (e.code == 'unknown' && (e.message ?? '').isNotEmpty) {
        return 'Ocurrió un error (${e.code}): ${e.message}';
      }
      return 'Ocurrió un error (${e.code}).';
    }
    return 'Ocurrió un error: $e';
  }
}
