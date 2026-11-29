// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Spanish Castilian (`es`).
class AppLocalizationsEs extends AppLocalizations {
  AppLocalizationsEs([String locale = 'es']) : super(locale);

  @override
  String get appTitle => 'EasyFleet';

  @override
  String get signIn => 'Iniciar sesión';

  @override
  String get signOut => 'Cerrar sesión';

  @override
  String get email => 'Correo';

  @override
  String get password => 'Contraseña';

  @override
  String get dashboard => 'Panel';

  @override
  String get trips => 'Viajes';

  @override
  String get liveTracking => 'Seguimiento en vivo';

  @override
  String get inspections => 'Inspecciones';

  @override
  String get alerts => 'Alertas';

  @override
  String get settings => 'Ajustes';

  @override
  String get map => 'Mapa';

  @override
  String get offline => 'Estás sin conexión';

  @override
  String get retry => 'Reintentar';

  @override
  String get noData => 'Aún no hay datos';

  @override
  String get loading => 'Cargando…';

  @override
  String get error => 'Algo salió mal';

  @override
  String get currentTrip => 'Viaje actual';

  @override
  String get wallet => 'Cartera';

  @override
  String get payouts => 'Pagos';

  @override
  String get vehicles => 'Vehículos';

  @override
  String get dispatch => 'Despacho';

  @override
  String get loadingReceipts => 'Recibos de carga';

  @override
  String get unloadTrips => 'Descargas';

  @override
  String get signUp => 'Registrarse';

  @override
  String get fullName => 'Nombre completo';

  @override
  String get confirmPassword => 'Confirmar contraseña';

  @override
  String get alreadyHaveAccount => '¿Ya tienes una cuenta? Inicia sesión';

  @override
  String get dontHaveAccount => '¿No tienes una cuenta? Regístrate';

  @override
  String get checkYourEmail =>
      'Cuenta creada. Revisa tu correo para confirmarla y luego inicia sesión.';

  @override
  String get signUpSuccess => 'Cuenta creada.';

  @override
  String get nameRequired => 'Introduce tu nombre';

  @override
  String get passwordTooShort => 'Usa al menos 6 caracteres';

  @override
  String get passwordMismatch => 'Las contraseñas no coinciden';

  @override
  String get adminPricing => 'Precios (admin)';

  @override
  String get currentPrice => 'Precio actual';

  @override
  String get newAmount => 'Nuevo importe';

  @override
  String get effectiveDate => 'Fecha de vigencia';

  @override
  String get currency => 'Moneda';

  @override
  String get savePrice => 'Guardar precio';

  @override
  String get priceHistory => 'Historial de precios';

  @override
  String get pendingPayments => 'Pagos pendientes';

  @override
  String get approvePayment => 'Aprobar pago';

  @override
  String get paymentApproved => 'Pago aprobado';

  @override
  String get priceUpdated => 'Precio actualizado';

  @override
  String get requestRecorded => 'Solicitud registrada';

  @override
  String get paymentPending => 'Pago pendiente';

  @override
  String get authorizationRequired => 'Se requiere autorización';

  @override
  String get pricingAdminOnly =>
      'Solo un administrador puede cambiar los precios.';

  @override
  String get amountMismatch => 'El importe no coincide con el precio aprobado.';

  @override
  String confirmPriceChange(String amount) {
    return '¿Cambiar el precio a $amount?';
  }

  @override
  String get confirmPaymentApproval => '¿Aprobar este pago?';

  @override
  String get updatedBy => 'Actualizado por';

  @override
  String get previousAmount => 'Importe anterior';

  @override
  String get applicablePrice => 'Precio aplicable';

  @override
  String get nextPrice => 'Precio siguiente';

  @override
  String get noPendingPayments => 'No hay pagos pendientes';

  @override
  String get noPriceHistory => 'Aún no hay historial de precios';

  @override
  String get company => 'Empresa';

  @override
  String get amount => 'Importe';

  @override
  String get status => 'Estado';

  @override
  String get method => 'Método';

  @override
  String get reference => 'Referencia';

  @override
  String get date => 'Fecha';

  @override
  String get plan => 'Plan';

  @override
  String get openPlayStore => 'Abrir Play Store';

  @override
  String get navHome => 'Inicio';

  @override
  String get navHire => 'Contratar';

  @override
  String get navDrivers => 'Conductores';

  @override
  String get navFleet => 'Flota';

  @override
  String get navMap => 'Mapa';

  @override
  String get navSettings => 'Ajustes';

  @override
  String get navJobs => 'Empleos';

  @override
  String get selectTrip => 'Seleccionar viaje';

  @override
  String get startTracking => 'Iniciar seguimiento';

  @override
  String get stopTracking => 'Detener seguimiento';

  @override
  String get trackingOn => 'Seguimiento activo';

  @override
  String get trackingOff => 'Seguimiento desactivado';

  @override
  String get trackingHint =>
      'Elige un viaje asignado antes de iniciar el seguimiento.';

  @override
  String get paymentMethod => 'Método de pago';

  @override
  String get confirmPayment => 'Confirmar pago';

  @override
  String get recordPayment => 'Registrar pago';

  @override
  String get paymentReference => 'Referencia de pago';

  @override
  String get cancel => 'Cancelar';

  @override
  String get confirm => 'Confirmar';

  @override
  String fieldRequired(String label) {
    return '$label es obligatorio';
  }

  @override
  String get valueRequired => 'Obligatorio';

  @override
  String get invalidNumber => 'Introduce un número válido';

  @override
  String get cannotBeNegative => 'No puede ser negativo';

  @override
  String get mustBeGreaterThanZero => 'Debe ser mayor que cero';

  @override
  String get subscriptionRequired =>
      'Se requiere una suscripción activa de EasyFleet. Abre Suscripción para renovarla.';

  @override
  String get offlineQueued =>
      'Sin conexión a internet. Los cambios se guardarán y se sincronizarán al volver a estar en línea.';

  @override
  String get subscription => 'Suscripción';

  @override
  String get currentPlan => 'Plan actual';

  @override
  String get noSubscription => 'No se encontró un registro de suscripción.';

  @override
  String get price => 'Precio';

  @override
  String get billingHistory => 'Historial de facturación';

  @override
  String get freeTrial => 'Prueba gratuita';

  @override
  String get active => 'Activo';

  @override
  String get expiredOn => 'Vencido el';

  @override
  String get validUntil => 'Válido hasta';

  @override
  String get daysRemaining => 'día(s) restante(s)';

  @override
  String get unlimitedFeatures =>
      'Viajes ilimitados, publicaciones de trabajo, sincronización GPS y seguimiento de flota. Sin comisiones.';

  @override
  String get manualBankTransfer => 'Manual / transferencia bancaria';

  @override
  String get razorpay => 'Razorpay';

  @override
  String get processing => 'Procesando…';

  @override
  String get recordRequest => 'Registrar solicitud';

  @override
  String get confirmPaymentRequest => 'Confirmar solicitud de pago';

  @override
  String get checkingAuthorization => 'Verificando autorización…';

  @override
  String get noteOptional => 'Nota (opcional)';

  @override
  String get recentPayments => 'Pagos recientes';

  @override
  String get authoritativePriceUnavailable =>
      'El precio autoritativo no está disponible';

  @override
  String get chooseFutureEffectiveDate => 'Elija una fecha de vigencia futura';

  @override
  String get enterValidNewAmount => 'Ingrese un monto nuevo válido';

  @override
  String get renew => 'Renovar';
}
