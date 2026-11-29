// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Tamil (`ta`).
class AppLocalizationsTa extends AppLocalizations {
  AppLocalizationsTa([String locale = 'ta']) : super(locale);

  @override
  String get appTitle => 'EasyFleet';

  @override
  String get signIn => 'உள்நுழை';

  @override
  String get signOut => 'வெளியேறு';

  @override
  String get email => 'மின்னஞ்சல்';

  @override
  String get password => 'கடவுச்சொல்';

  @override
  String get dashboard => 'டாஷ்‍போர்டு';

  @override
  String get trips => 'பயணங்கள்';

  @override
  String get liveTracking => 'நேரடி கண்காணிப்பு';

  @override
  String get inspections => 'பரிசோதனைகள்';

  @override
  String get alerts => 'எச்சரிக்கைகள்';

  @override
  String get settings => 'அமைப்புகள்';

  @override
  String get map => 'வரைபடம்';

  @override
  String get offline => 'நீங்கள் ஆஃப்‍லைனில் உள்ளீர்கள்';

  @override
  String get retry => 'மீண்டும் முயற்சிக்கவும்';

  @override
  String get noData => 'இதுவரை எதுவும் இல்லை';

  @override
  String get loading => 'ஏற்றப்படுகிறது…';

  @override
  String get error => 'ஏதோ தவறு நடந்தது';

  @override
  String get currentTrip => 'தற்போதைய பயணம்';

  @override
  String get wallet => 'வாலட்';

  @override
  String get payouts => 'கொடுப்பனவுகள்';

  @override
  String get vehicles => 'வாகனங்கள்';

  @override
  String get dispatch => 'அனுப்புதல்';

  @override
  String get loadingReceipts => 'ஏற்றும் ரசீதுகள்';

  @override
  String get unloadTrips => 'இறக்கும் பயணங்கள்';

  @override
  String get signUp => 'பதிவு செய்';

  @override
  String get fullName => 'முழு பெயர்';

  @override
  String get confirmPassword => 'கடவுச்சொல்லை உறுதிப்படுத்தவும்';

  @override
  String get alreadyHaveAccount => 'ஏற்கனவே கணக்கு உள்ளதா? உள்நுழைய';

  @override
  String get dontHaveAccount => 'கணக்கு இல்லையா? பதிவு செய்';

  @override
  String get checkYourEmail =>
      'கணக்கு உருவானது. உறுதிப்படுத்த உங்கள் மின்னஞ்சலைப் பார்க்கவும், பிறகு உள்நுழையவும்.';

  @override
  String get signUpSuccess => 'கணக்கு உருவானது.';

  @override
  String get nameRequired => 'உங்கள் பெயரை உள்ளிடவும்';

  @override
  String get passwordTooShort => 'குறைந்தது 6 எழுத்துகள் பயன்படுத்தவும்';

  @override
  String get passwordMismatch => 'கடவுச்சொற்கள் பொருந்தவில்லை';

  @override
  String get adminPricing => 'நிர்வாக விலை நிர்ணயம்';

  @override
  String get currentPrice => 'தற்போதைய விலை';

  @override
  String get newAmount => 'புதிய தொகை';

  @override
  String get effectiveDate => 'நடைமுறை தேதி';

  @override
  String get currency => 'நாணயம்';

  @override
  String get savePrice => 'விலையைச் சேமி';

  @override
  String get priceHistory => 'விலை வரலாறு';

  @override
  String get pendingPayments => 'நிலுவையிலுள்ள கொடுப்பனவுகள்';

  @override
  String get approvePayment => 'கொடுப்பனவை அங்கீகரி';

  @override
  String get paymentApproved => 'கொடுப்பனவு அங்கீகரிக்கப்பட்டது';

  @override
  String get priceUpdated => 'விலை புதுப்பிக்கப்பட்டது';

  @override
  String get requestRecorded => 'கோரிக்கை பதிவு செய்யப்பட்டது';

  @override
  String get paymentPending => 'கொடுப்பனவு நிலுவையில் உள்ளது';

  @override
  String get authorizationRequired => 'அங்கீகாரம் தேவை';

  @override
  String get pricingAdminOnly => 'விலையை நிர்வாகி மட்டுமே மாற்ற முடியும்.';

  @override
  String get amountMismatch =>
      'தொகை அங்கீகரிக்கப்பட்ட விலையுடன் பொருந்தவில்லை.';

  @override
  String confirmPriceChange(String amount) {
    return 'விலையை $amount ஆக மாற்றவா?';
  }

  @override
  String get confirmPaymentApproval => 'இந்தக் கொடுப்பனவை அங்கீகரிக்கவா?';

  @override
  String get updatedBy => 'புதுப்பித்தவர்';

  @override
  String get previousAmount => 'முந்தைய தொகை';

  @override
  String get applicablePrice => 'பொருந்தும் விலை';

  @override
  String get nextPrice => 'அடுத்த விலை';

  @override
  String get noPendingPayments => 'நிலுவையிலுள்ள கொடுப்பனவுகள் இல்லை';

  @override
  String get noPriceHistory => 'இதுவரை விலை வரலாறு இல்லை';

  @override
  String get company => 'நிறுவனம்';

  @override
  String get amount => 'தொகை';

  @override
  String get status => 'நிலை';

  @override
  String get method => 'முறை';

  @override
  String get reference => 'குறிப்பு';

  @override
  String get date => 'தேதி';

  @override
  String get plan => 'திட்டம்';

  @override
  String get openPlayStore => 'Play Store ஐத் திற';

  @override
  String get navHome => 'முகப்பு';

  @override
  String get navHire => 'பணியமர்த்தல்';

  @override
  String get navDrivers => 'ஓட்டுநர்கள்';

  @override
  String get navFleet => 'ஃப்ளீட்';

  @override
  String get navMap => 'வரைபடம்';

  @override
  String get navSettings => 'அமைப்புகள்';

  @override
  String get navJobs => 'வேலைகள்';

  @override
  String get selectTrip => 'பயணத்தைத் தேர்ந்தெடு';

  @override
  String get startTracking => 'கண்காணிப்பைத் தொடங்கு';

  @override
  String get stopTracking => 'கண்காணிப்பை நிறுத்து';

  @override
  String get trackingOn => 'கண்காணிப்பு இயக்கத்தில்';

  @override
  String get trackingOff => 'கண்காணிப்பு நிறுத்தப்பட்டது';

  @override
  String get trackingHint =>
      'கண்காணிப்பைத் தொடங்குவதற்கு முன் ஒதுக்கப்பட்ட பயணத்தைத் தேர்ந்தெடுக்கவும்.';

  @override
  String get paymentMethod => 'கொடுப்பனவு முறை';

  @override
  String get confirmPayment => 'கொடுப்பனவை உறுதிப்படுத்து';

  @override
  String get recordPayment => 'கொடுப்பனவைப் பதிவு செய்';

  @override
  String get paymentReference => 'கொடுப்பனவு குறிப்பு';

  @override
  String get cancel => 'ரத்து செய்';

  @override
  String get confirm => 'உறுதிப்படுத்து';

  @override
  String fieldRequired(String label) {
    return '$label தேவை';
  }

  @override
  String get valueRequired => 'தேவை';

  @override
  String get invalidNumber => 'செல்லுந் எண்ணை உள்ளிடவும்';

  @override
  String get cannotBeNegative => 'எதிர்மறை ஆக முடியாது';

  @override
  String get mustBeGreaterThanZero => 'பூஜ்யத்தை விட அதிகமாக இருக்க வேண்டும்';

  @override
  String get subscriptionRequired =>
      'செயலில் உள்ள EasyFleet சந்தா தேவை. புதுப்பிக்க சந்தாவைத் திறக்கவும்.';

  @override
  String get offlineQueued =>
      'இணைய இணைப்பு இல்லை. மாற்றங்கள் சேமிக்கப்பட்டு, மீண்டும் இணையம் வந்தபோது ஒத்திசைக்கப்படும்.';

  @override
  String get subscription => 'சந்தா';

  @override
  String get currentPlan => 'தற்போதைய திட்டம்';

  @override
  String get noSubscription => 'சந்தா பதிவு இல்லை.';

  @override
  String get price => 'விலை';

  @override
  String get billingHistory => 'பில்லிங் வரலாறு';

  @override
  String get freeTrial => 'இலவச சோதனை';

  @override
  String get active => 'செயலில்';

  @override
  String get expiredOn => 'காலாவதியானது';

  @override
  String get validUntil => 'செல்லுபடியாகும் வரை';

  @override
  String get daysRemaining => 'நாட்கள் எஞ்சியுள்ளது';

  @override
  String get unlimitedFeatures =>
      'வரம்பற்ற பயணங்கள், வேலை பதிவுகள், GPS ஒத்திசைவு மற்றும் கப்பல் கண்காணிப்பு. பரிவர்த்தனை கட்டணம் இல்லை.';

  @override
  String get manualBankTransfer => 'கைமுறை / வங்கி பரிமாற்றம்';

  @override
  String get razorpay => 'ரேசர்பே';

  @override
  String get processing => 'செயலாக்கம்…';

  @override
  String get recordRequest => 'கோரிக்கையை பதிவு செய்';

  @override
  String get confirmPaymentRequest => 'கொடுப்பனவு கோரிக்கையை உறுதிப்படு';

  @override
  String get checkingAuthorization => 'அங்கீகாரம் சரிபார்க்கப்படுகிறது…';

  @override
  String get noteOptional => 'குறிப்பு (விரும்பினால்)';

  @override
  String get recentPayments => 'சமீபத்திய கொடுப்பனவுகள்';

  @override
  String get authoritativePriceUnavailable => 'நம்பகமான விலை கிடைக்கவில்லை';

  @override
  String get chooseFutureEffectiveDate =>
      'எதிர்கால செயல்பாட்டு தேதியைத் தேர்வு செய்';

  @override
  String get enterValidNewAmount => 'செல்லுபடியாகும் புதிய தொகையை உள்ளிடவும்';

  @override
  String get renew => 'புதுப்பி';
}
