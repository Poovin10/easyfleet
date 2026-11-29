// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Malayalam (`ml`).
class AppLocalizationsMl extends AppLocalizations {
  AppLocalizationsMl([String locale = 'ml']) : super(locale);

  @override
  String get appTitle => 'EasyFleet';

  @override
  String get signIn => 'സൈൻ ഇൻ';

  @override
  String get signOut => 'സൈൻ ഔട്ട്';

  @override
  String get email => 'ഇമെയിൽ';

  @override
  String get password => 'പാസ്‍വേഡ്';

  @override
  String get dashboard => 'ഡാഷ്‍ബോർഡ്';

  @override
  String get trips => 'യാത്രകൾ';

  @override
  String get liveTracking => 'ലൈവ് ട്രാക്കിംഗ്';

  @override
  String get inspections => 'പരിശോധനകൾ';

  @override
  String get alerts => 'അലർട്ടുകൾ';

  @override
  String get settings => 'ക്രമീകരണങ്ങൾ';

  @override
  String get map => 'മാപ്പ്';

  @override
  String get offline => 'നിങ്ങൾ ഓഫ്‍ലൈനിലാണ്';

  @override
  String get retry => 'വീണ്ടും ശ്രമിക്കുക';

  @override
  String get noData => 'ഇതുവരെ ഒന്നുമില്ല';

  @override
  String get loading => 'ലോഡ് ചെയ്യുന്നു…';

  @override
  String get error => 'എന്തോ തെറ്റായി';

  @override
  String get currentTrip => 'നിലവിലെ യാത്ര';

  @override
  String get wallet => 'വാലറ്റ്';

  @override
  String get payouts => 'പേയ്‍മെന്റുകൾ';

  @override
  String get vehicles => 'വാഹനങ്ങൾ';

  @override
  String get dispatch => 'ഡിസ്പാച്ച്';

  @override
  String get loadingReceipts => 'ലോഡിംഗ് രസീതുകൾ';

  @override
  String get unloadTrips => 'അൺലോഡ് യാത്രകൾ';

  @override
  String get signUp => 'സൈൻ അപ്പ്';

  @override
  String get fullName => 'പൂർണ്ണ പേര്';

  @override
  String get confirmPassword => 'പാസ്‍വേഡ് സ്ഥിരീകരിക്കുക';

  @override
  String get alreadyHaveAccount => 'ഇതിനകം അക്കൗണ്ട് ഉണ്ടോ? സൈൻ ഇൻ ചെയ്യുക';

  @override
  String get dontHaveAccount => 'അക്കൗണ്ട് ഇല്ലേ? സൈൻ അപ്പ് ചെയ്യുക';

  @override
  String get checkYourEmail =>
      'അക്കൗണ്ട് സൃഷ്ടിച്ചു. സ്ഥിരീകരണത്തിനായി നിങ്ങളുടെ ഇമെയിൽ പരിശോധിച്ച് ശേഷം സൈൻ ഇൻ ചെയ്യുക.';

  @override
  String get signUpSuccess => 'അക്കൗണ്ട് സൃഷ്ടിച്ചു.';

  @override
  String get nameRequired => 'നിങ്ങളുടെ പേര് നൽകുക';

  @override
  String get passwordTooShort => 'കുറഞ്ഞത് 6 പ്രതീകങ്ങൾ ഉപയോഗിക്കുക';

  @override
  String get passwordMismatch => 'പാസ്‍വേഡുകൾ പൊരുത്തപ്പെടുന്നില്ല';

  @override
  String get adminPricing => 'അഡ്മിൻ വില നിർണ്ണയം';

  @override
  String get currentPrice => 'നിലവിലെ വില';

  @override
  String get newAmount => 'പുതിയ തുക';

  @override
  String get effectiveDate => 'പ്രാബല്യത്തിലായ തീയതി';

  @override
  String get currency => 'കറൻസി';

  @override
  String get savePrice => 'വില സൂക്ഷിക്കുക';

  @override
  String get priceHistory => 'വില ചരിത്രം';

  @override
  String get pendingPayments => 'തീർപ്പാകാത്ത പേയ്‍മെന്റുകൾ';

  @override
  String get approvePayment => 'പേയ്‍മെന്റ് അംഗീകരിക്കുക';

  @override
  String get paymentApproved => 'പേയ്‍മെന്റ് അംഗീകരിച്ചു';

  @override
  String get priceUpdated => 'വില പുതുക്കി';

  @override
  String get requestRecorded => 'അഭ്യർത്ഥന രേഖപ്പെടുത്തി';

  @override
  String get paymentPending => 'പേയ്‍മെന്റ് തീർപ്പാകാത്തത്';

  @override
  String get authorizationRequired => 'അംഗീകാരം ആവശ്യമാണ്';

  @override
  String get pricingAdminOnly => 'വില മാറ്റാൻ അഡ്മിനിന് മാത്രമേ കഴിയൂ.';

  @override
  String get amountMismatch => 'തുക അംഗീകരിച്ച വിലയുമായി പൊരുത്തപ്പെടുന്നില്ല.';

  @override
  String confirmPriceChange(String amount) {
    return 'വില $amount ആയി മാറ്റണോ?';
  }

  @override
  String get confirmPaymentApproval => 'ഈ പേയ്‍മെന്റ് അംഗീകരിക്കണോ?';

  @override
  String get updatedBy => 'പുതുക്കിയത്';

  @override
  String get previousAmount => 'മുമ്പത്തെ തുക';

  @override
  String get applicablePrice => 'ബാധകമായ വില';

  @override
  String get nextPrice => 'അടുത്ത വില';

  @override
  String get noPendingPayments => 'തീർപ്പാകാത്ത പേയ്‍മെന്റുകളൊന്നുമില്ല';

  @override
  String get noPriceHistory => 'ഇതുവരെ വില ചരിത്രമില്ല';

  @override
  String get company => 'കമ്പനി';

  @override
  String get amount => 'തുക';

  @override
  String get status => 'സ്ഥിതി';

  @override
  String get method => 'രീതി';

  @override
  String get reference => 'റഫറൻസ്';

  @override
  String get date => 'തീയതി';

  @override
  String get plan => 'പദ്ധതി';

  @override
  String get openPlayStore => 'Play Store തുറക്കുക';

  @override
  String get navHome => 'ഹോം';

  @override
  String get navHire => 'നിയമനം';

  @override
  String get navDrivers => 'ഡ്രൈവർമാർ';

  @override
  String get navFleet => 'ഫ്ലീറ്റ്';

  @override
  String get navMap => 'മാപ്പ്';

  @override
  String get navSettings => 'ക്രമീകരണങ്ങൾ';

  @override
  String get navJobs => 'ജോലികൾ';

  @override
  String get selectTrip => 'യാത്ര തിരഞ്ഞെടുക്കുക';

  @override
  String get startTracking => 'ട്രാക്കിംഗ് ആരംഭിക്കുക';

  @override
  String get stopTracking => 'ട്രാക്കിംഗ് നിർത്തുക';

  @override
  String get trackingOn => 'ട്രാക്കിംഗ് ഓൺ';

  @override
  String get trackingOff => 'ട്രാക്കിംഗ് ഓഫ്';

  @override
  String get trackingHint =>
      'ട്രാക്കിംഗ് ആരംഭിക്കുന്നതിന് മുമ്പ് നിയോഗിക്കപ്പെട്ട യാത്ര തിരഞ്ഞെടുക്കുക.';

  @override
  String get paymentMethod => 'പേയ്‍മെന്റ് രീതി';

  @override
  String get confirmPayment => 'പേയ്‍മെന്റ് സ്ഥിരീകരിക്കുക';

  @override
  String get recordPayment => 'പേയ്‍മെന്റ് രേഖപ്പെടുത്തുക';

  @override
  String get paymentReference => 'പേയ്‍മെന്റ് റഫറൻസ്';

  @override
  String get cancel => 'റദ്ദാക്കുക';

  @override
  String get confirm => 'സ്ഥിരീകരിക്കുക';

  @override
  String fieldRequired(String label) {
    return '$label ആവശ്യമാണ്';
  }

  @override
  String get valueRequired => 'ആവശ്യമാണ്';

  @override
  String get invalidNumber => 'സാധുവായ സംഖ്യ നൽകുക';

  @override
  String get cannotBeNegative => 'ഋണമാകാൻ കഴിയില്ല';

  @override
  String get mustBeGreaterThanZero => 'പൂജ്യത്തേക്കാൾ വലുതായിരിക്കണം';

  @override
  String get subscriptionRequired =>
      'സജീവമായ EasyFleet സബ്സ്ക്രിപ്ഷൻ ആവശ്യമാണ്. പുതുക്കാൻ സബ്സ്ക്രിപ്ഷൻ തുറക്കുക.';

  @override
  String get offlineQueued =>
      'ഇന്റർനെറ്റ് കണക്ഷനില്ല. മാറ്റങ്ങൾ സൂക്ഷിക്കുകയും ഓൺലൈനായപ്പോൾ സിൻക്രണൈസ് ചെയ്യുകയും ചെയ്യും.';

  @override
  String get subscription => 'ചന്ത';

  @override
  String get currentPlan => 'നിലവിലെ പദ്ധതി';

  @override
  String get noSubscription => 'ചന്ത റിക്കാർഡ് ഇല്ല.';

  @override
  String get price => 'വില';

  @override
  String get billingHistory => 'ബില്ലിംഗ് ചരിത്രം';

  @override
  String get freeTrial => 'സൗജന്യ ട്രയൽ';

  @override
  String get active => 'സജീവം';

  @override
  String get expiredOn => 'കാലഹരണപ്പെട്ട തീയതി';

  @override
  String get validUntil => 'സാധുവാകുന്നതുവരെ';

  @override
  String get daysRemaining => 'ദിവസങ്ങൾ ബാക്കിയുണ്ട്';

  @override
  String get unlimitedFeatures =>
      'പരിധിയില്ലാത്ത യാത്രകൾ, ജോലി പോസ്റ്റുകൾ, GPS ഉപകരണ സമന്വയം, ഫ്ലീറ്റ് ട്രാക്കിംഗ്. ഇടപാട് ഫീസ് ഇല്ല.';

  @override
  String get manualBankTransfer => 'മാനുവൽ / ബാങ്ക് ട്രാൻസ്ഫർ';

  @override
  String get razorpay => 'രേജർപേ';

  @override
  String get processing => 'പ്രോസസ്സ് ചെയ്യുന്നു…';

  @override
  String get recordRequest => 'അഭ്യർത്ഥന രേഖപ്പെടുത്തുക';

  @override
  String get confirmPaymentRequest => 'പേയ്മെന്റ് അഭ്യർത്ഥന സ്ഥിരീകരിക്കുക';

  @override
  String get checkingAuthorization => 'അനുമതി പരിശോധിക്കുന്നു…';

  @override
  String get noteOptional => 'കുറിപ്പ് (ഓപ്ഷണൽ)';

  @override
  String get recentPayments => 'ഇട്ടീയ പേയ്മെന്റുകൾ';

  @override
  String get authoritativePriceUnavailable => 'വിശ്വസനീയമായ വില ലഭ്യമല്ല';

  @override
  String get chooseFutureEffectiveDate =>
      'ഭാവിയിലെ ഫലപ്രദമായ തീയതി തിരഞ്ഞെടുക്കുക';

  @override
  String get enterValidNewAmount => 'സാധുവായ പുതിയ തുക നൽകുക';

  @override
  String get renew => 'പുതുക്കുക';
}
