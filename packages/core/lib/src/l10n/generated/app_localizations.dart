import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_es.dart';
import 'app_localizations_hi.dart';
import 'app_localizations_kn.dart';
import 'app_localizations_ml.dart';
import 'app_localizations_ta.dart';
import 'app_localizations_te.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('es'),
    Locale('hi'),
    Locale('kn'),
    Locale('ml'),
    Locale('ta'),
    Locale('te'),
  ];

  /// appTitle
  ///
  /// In en, this message translates to:
  /// **'EasyFleet'**
  String get appTitle;

  /// signIn
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get signIn;

  /// signOut
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get signOut;

  /// email
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get email;

  /// password
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get password;

  /// dashboard
  ///
  /// In en, this message translates to:
  /// **'Dashboard'**
  String get dashboard;

  /// trips
  ///
  /// In en, this message translates to:
  /// **'Trips'**
  String get trips;

  /// liveTracking
  ///
  /// In en, this message translates to:
  /// **'Live tracking'**
  String get liveTracking;

  /// inspections
  ///
  /// In en, this message translates to:
  /// **'Inspections'**
  String get inspections;

  /// alerts
  ///
  /// In en, this message translates to:
  /// **'Alerts'**
  String get alerts;

  /// settings
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// map
  ///
  /// In en, this message translates to:
  /// **'Map'**
  String get map;

  /// offline
  ///
  /// In en, this message translates to:
  /// **'You are offline'**
  String get offline;

  /// retry
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retry;

  /// noData
  ///
  /// In en, this message translates to:
  /// **'Nothing here yet'**
  String get noData;

  /// loading
  ///
  /// In en, this message translates to:
  /// **'Loading…'**
  String get loading;

  /// error
  ///
  /// In en, this message translates to:
  /// **'Something went wrong'**
  String get error;

  /// currentTrip
  ///
  /// In en, this message translates to:
  /// **'Current trip'**
  String get currentTrip;

  /// wallet
  ///
  /// In en, this message translates to:
  /// **'Wallet'**
  String get wallet;

  /// payouts
  ///
  /// In en, this message translates to:
  /// **'Payouts'**
  String get payouts;

  /// vehicles
  ///
  /// In en, this message translates to:
  /// **'Vehicles'**
  String get vehicles;

  /// dispatch
  ///
  /// In en, this message translates to:
  /// **'Dispatch'**
  String get dispatch;

  /// loadingReceipts
  ///
  /// In en, this message translates to:
  /// **'Loading receipts'**
  String get loadingReceipts;

  /// unloadTrips
  ///
  /// In en, this message translates to:
  /// **'Unload trips'**
  String get unloadTrips;

  /// signUp
  ///
  /// In en, this message translates to:
  /// **'Sign up'**
  String get signUp;

  /// fullName
  ///
  /// In en, this message translates to:
  /// **'Full name'**
  String get fullName;

  /// confirmPassword
  ///
  /// In en, this message translates to:
  /// **'Confirm password'**
  String get confirmPassword;

  /// alreadyHaveAccount
  ///
  /// In en, this message translates to:
  /// **'Already have an account? Sign in'**
  String get alreadyHaveAccount;

  /// dontHaveAccount
  ///
  /// In en, this message translates to:
  /// **'Don\'t have an account? Sign up'**
  String get dontHaveAccount;

  /// checkYourEmail
  ///
  /// In en, this message translates to:
  /// **'Account created. Open the confirmation link in this app to finish signing in.'**
  String get checkYourEmail;

  /// signUpSuccess
  ///
  /// In en, this message translates to:
  /// **'Account created.'**
  String get signUpSuccess;

  /// nameRequired
  ///
  /// In en, this message translates to:
  /// **'Enter your name'**
  String get nameRequired;

  /// passwordTooShort
  ///
  /// In en, this message translates to:
  /// **'Use at least 6 characters'**
  String get passwordTooShort;

  /// passwordMismatch
  ///
  /// In en, this message translates to:
  /// **'Passwords do not match'**
  String get passwordMismatch;

  /// adminPricing
  ///
  /// In en, this message translates to:
  /// **'Admin pricing'**
  String get adminPricing;

  /// currentPrice
  ///
  /// In en, this message translates to:
  /// **'Current price'**
  String get currentPrice;

  /// newAmount
  ///
  /// In en, this message translates to:
  /// **'New amount'**
  String get newAmount;

  /// effectiveDate
  ///
  /// In en, this message translates to:
  /// **'Effective date'**
  String get effectiveDate;

  /// currency
  ///
  /// In en, this message translates to:
  /// **'Currency'**
  String get currency;

  /// savePrice
  ///
  /// In en, this message translates to:
  /// **'Save price'**
  String get savePrice;

  /// priceHistory
  ///
  /// In en, this message translates to:
  /// **'Price history'**
  String get priceHistory;

  /// pendingPayments
  ///
  /// In en, this message translates to:
  /// **'Pending payments'**
  String get pendingPayments;

  /// approvePayment
  ///
  /// In en, this message translates to:
  /// **'Approve payment'**
  String get approvePayment;

  /// paymentApproved
  ///
  /// In en, this message translates to:
  /// **'Payment approved'**
  String get paymentApproved;

  /// priceUpdated
  ///
  /// In en, this message translates to:
  /// **'Price updated'**
  String get priceUpdated;

  /// requestRecorded
  ///
  /// In en, this message translates to:
  /// **'Request recorded'**
  String get requestRecorded;

  /// paymentPending
  ///
  /// In en, this message translates to:
  /// **'Payment pending'**
  String get paymentPending;

  /// authorizationRequired
  ///
  /// In en, this message translates to:
  /// **'Authorization required'**
  String get authorizationRequired;

  /// pricingAdminOnly
  ///
  /// In en, this message translates to:
  /// **'Pricing can only be changed by an admin.'**
  String get pricingAdminOnly;

  /// amountMismatch
  ///
  /// In en, this message translates to:
  /// **'The amount does not match the approved price.'**
  String get amountMismatch;

  /// confirmPriceChange
  ///
  /// In en, this message translates to:
  /// **'Change the price to {amount}?'**
  String confirmPriceChange(String amount);

  /// confirmPaymentApproval
  ///
  /// In en, this message translates to:
  /// **'Approve this payment?'**
  String get confirmPaymentApproval;

  /// updatedBy
  ///
  /// In en, this message translates to:
  /// **'Updated by'**
  String get updatedBy;

  /// previousAmount
  ///
  /// In en, this message translates to:
  /// **'Previous amount'**
  String get previousAmount;

  /// applicablePrice
  ///
  /// In en, this message translates to:
  /// **'Applicable price'**
  String get applicablePrice;

  /// nextPrice
  ///
  /// In en, this message translates to:
  /// **'Next price'**
  String get nextPrice;

  /// noPendingPayments
  ///
  /// In en, this message translates to:
  /// **'No pending payments'**
  String get noPendingPayments;

  /// noPriceHistory
  ///
  /// In en, this message translates to:
  /// **'No price history yet'**
  String get noPriceHistory;

  /// company
  ///
  /// In en, this message translates to:
  /// **'Company'**
  String get company;

  /// amount
  ///
  /// In en, this message translates to:
  /// **'Amount'**
  String get amount;

  /// status
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get status;

  /// method
  ///
  /// In en, this message translates to:
  /// **'Method'**
  String get method;

  /// reference
  ///
  /// In en, this message translates to:
  /// **'Reference'**
  String get reference;

  /// date
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get date;

  /// plan
  ///
  /// In en, this message translates to:
  /// **'Plan'**
  String get plan;

  /// openPlayStore
  ///
  /// In en, this message translates to:
  /// **'Open Play Store'**
  String get openPlayStore;

  /// navHome
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get navHome;

  /// navHire
  ///
  /// In en, this message translates to:
  /// **'Hire'**
  String get navHire;

  /// navDrivers
  ///
  /// In en, this message translates to:
  /// **'Drivers'**
  String get navDrivers;

  /// navFleet
  ///
  /// In en, this message translates to:
  /// **'Fleet'**
  String get navFleet;

  /// navMap
  ///
  /// In en, this message translates to:
  /// **'Map'**
  String get navMap;

  /// navSettings
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get navSettings;

  /// navJobs
  ///
  /// In en, this message translates to:
  /// **'Jobs'**
  String get navJobs;

  /// selectTrip
  ///
  /// In en, this message translates to:
  /// **'Select trip'**
  String get selectTrip;

  /// startTracking
  ///
  /// In en, this message translates to:
  /// **'Start tracking'**
  String get startTracking;

  /// stopTracking
  ///
  /// In en, this message translates to:
  /// **'Stop tracking'**
  String get stopTracking;

  /// trackingOn
  ///
  /// In en, this message translates to:
  /// **'Tracking on'**
  String get trackingOn;

  /// trackingOff
  ///
  /// In en, this message translates to:
  /// **'Tracking off'**
  String get trackingOff;

  /// trackingHint
  ///
  /// In en, this message translates to:
  /// **'Choose an assigned trip before starting tracking.'**
  String get trackingHint;

  /// paymentMethod
  ///
  /// In en, this message translates to:
  /// **'Payment method'**
  String get paymentMethod;

  /// confirmPayment
  ///
  /// In en, this message translates to:
  /// **'Confirm payment'**
  String get confirmPayment;

  /// recordPayment
  ///
  /// In en, this message translates to:
  /// **'Record payment'**
  String get recordPayment;

  /// paymentReference
  ///
  /// In en, this message translates to:
  /// **'Payment reference'**
  String get paymentReference;

  /// cancel
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// confirm
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get confirm;

  /// fieldRequired
  ///
  /// In en, this message translates to:
  /// **'{label} is required'**
  String fieldRequired(String label);

  /// valueRequired
  ///
  /// In en, this message translates to:
  /// **'Required'**
  String get valueRequired;

  /// invalidNumber
  ///
  /// In en, this message translates to:
  /// **'Enter a valid number'**
  String get invalidNumber;

  /// cannotBeNegative
  ///
  /// In en, this message translates to:
  /// **'Cannot be negative'**
  String get cannotBeNegative;

  /// mustBeGreaterThanZero
  ///
  /// In en, this message translates to:
  /// **'Must be greater than zero'**
  String get mustBeGreaterThanZero;

  /// subscriptionRequired
  ///
  /// In en, this message translates to:
  /// **'An active EasyFleet subscription is required. Open Subscription to renew.'**
  String get subscriptionRequired;

  /// offlineQueued
  ///
  /// In en, this message translates to:
  /// **'No internet connection. Changes are saved and will sync when you are back online.'**
  String get offlineQueued;

  /// No description provided for @subscription.
  ///
  /// In en, this message translates to:
  /// **'Subscription'**
  String get subscription;

  /// No description provided for @currentPlan.
  ///
  /// In en, this message translates to:
  /// **'Current plan'**
  String get currentPlan;

  /// No description provided for @noSubscription.
  ///
  /// In en, this message translates to:
  /// **'No subscription record found.'**
  String get noSubscription;

  /// No description provided for @price.
  ///
  /// In en, this message translates to:
  /// **'Price'**
  String get price;

  /// No description provided for @billingHistory.
  ///
  /// In en, this message translates to:
  /// **'Billing history'**
  String get billingHistory;

  /// No description provided for @freeTrial.
  ///
  /// In en, this message translates to:
  /// **'Free trial'**
  String get freeTrial;

  /// No description provided for @active.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get active;

  /// No description provided for @expiredOn.
  ///
  /// In en, this message translates to:
  /// **'Expired on'**
  String get expiredOn;

  /// No description provided for @validUntil.
  ///
  /// In en, this message translates to:
  /// **'Valid until'**
  String get validUntil;

  /// No description provided for @daysRemaining.
  ///
  /// In en, this message translates to:
  /// **'day(s) remaining'**
  String get daysRemaining;

  /// No description provided for @unlimitedFeatures.
  ///
  /// In en, this message translates to:
  /// **'Unlimited trips, job postings, GPS device sync and fleet tracking. No transaction fees.'**
  String get unlimitedFeatures;

  /// No description provided for @manualBankTransfer.
  ///
  /// In en, this message translates to:
  /// **'Manual / bank transfer'**
  String get manualBankTransfer;

  /// No description provided for @razorpay.
  ///
  /// In en, this message translates to:
  /// **'Razorpay'**
  String get razorpay;

  /// No description provided for @processing.
  ///
  /// In en, this message translates to:
  /// **'Processing…'**
  String get processing;

  /// No description provided for @recordRequest.
  ///
  /// In en, this message translates to:
  /// **'Record request'**
  String get recordRequest;

  /// No description provided for @confirmPaymentRequest.
  ///
  /// In en, this message translates to:
  /// **'Confirm payment request'**
  String get confirmPaymentRequest;

  /// No description provided for @checkingAuthorization.
  ///
  /// In en, this message translates to:
  /// **'Checking authorization…'**
  String get checkingAuthorization;

  /// No description provided for @noteOptional.
  ///
  /// In en, this message translates to:
  /// **'Note (optional)'**
  String get noteOptional;

  /// No description provided for @recentPayments.
  ///
  /// In en, this message translates to:
  /// **'Recent payments'**
  String get recentPayments;

  /// No description provided for @authoritativePriceUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Authoritative price is unavailable'**
  String get authoritativePriceUnavailable;

  /// No description provided for @chooseFutureEffectiveDate.
  ///
  /// In en, this message translates to:
  /// **'Choose a future effective date'**
  String get chooseFutureEffectiveDate;

  /// No description provided for @enterValidNewAmount.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid new amount'**
  String get enterValidNewAmount;

  /// No description provided for @renew.
  ///
  /// In en, this message translates to:
  /// **'Renew'**
  String get renew;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) => <String>[
    'en',
    'es',
    'hi',
    'kn',
    'ml',
    'ta',
    'te',
  ].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'es':
      return AppLocalizationsEs();
    case 'hi':
      return AppLocalizationsHi();
    case 'kn':
      return AppLocalizationsKn();
    case 'ml':
      return AppLocalizationsMl();
    case 'ta':
      return AppLocalizationsTa();
    case 'te':
      return AppLocalizationsTe();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
