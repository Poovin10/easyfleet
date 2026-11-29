// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'EasyFleet';

  @override
  String get signIn => 'Sign in';

  @override
  String get signOut => 'Sign out';

  @override
  String get email => 'Email';

  @override
  String get password => 'Password';

  @override
  String get dashboard => 'Dashboard';

  @override
  String get trips => 'Trips';

  @override
  String get liveTracking => 'Live tracking';

  @override
  String get inspections => 'Inspections';

  @override
  String get alerts => 'Alerts';

  @override
  String get settings => 'Settings';

  @override
  String get map => 'Map';

  @override
  String get offline => 'You are offline';

  @override
  String get retry => 'Retry';

  @override
  String get noData => 'Nothing here yet';

  @override
  String get loading => 'Loading…';

  @override
  String get error => 'Something went wrong';

  @override
  String get currentTrip => 'Current trip';

  @override
  String get wallet => 'Wallet';

  @override
  String get payouts => 'Payouts';

  @override
  String get vehicles => 'Vehicles';

  @override
  String get dispatch => 'Dispatch';

  @override
  String get loadingReceipts => 'Loading receipts';

  @override
  String get unloadTrips => 'Unload trips';

  @override
  String get signUp => 'Sign up';

  @override
  String get fullName => 'Full name';

  @override
  String get confirmPassword => 'Confirm password';

  @override
  String get alreadyHaveAccount => 'Already have an account? Sign in';

  @override
  String get dontHaveAccount => 'Don\'t have an account? Sign up';

  @override
  String get checkYourEmail =>
      'Account created. Open the confirmation link in this app to finish signing in.';

  @override
  String get signUpSuccess => 'Account created.';

  @override
  String get nameRequired => 'Enter your name';

  @override
  String get passwordTooShort => 'Use at least 6 characters';

  @override
  String get passwordMismatch => 'Passwords do not match';

  @override
  String get adminPricing => 'Admin pricing';

  @override
  String get currentPrice => 'Current price';

  @override
  String get newAmount => 'New amount';

  @override
  String get effectiveDate => 'Effective date';

  @override
  String get currency => 'Currency';

  @override
  String get savePrice => 'Save price';

  @override
  String get priceHistory => 'Price history';

  @override
  String get pendingPayments => 'Pending payments';

  @override
  String get approvePayment => 'Approve payment';

  @override
  String get paymentApproved => 'Payment approved';

  @override
  String get priceUpdated => 'Price updated';

  @override
  String get requestRecorded => 'Request recorded';

  @override
  String get paymentPending => 'Payment pending';

  @override
  String get authorizationRequired => 'Authorization required';

  @override
  String get pricingAdminOnly => 'Pricing can only be changed by an admin.';

  @override
  String get amountMismatch => 'The amount does not match the approved price.';

  @override
  String confirmPriceChange(String amount) {
    return 'Change the price to $amount?';
  }

  @override
  String get confirmPaymentApproval => 'Approve this payment?';

  @override
  String get updatedBy => 'Updated by';

  @override
  String get previousAmount => 'Previous amount';

  @override
  String get applicablePrice => 'Applicable price';

  @override
  String get nextPrice => 'Next price';

  @override
  String get noPendingPayments => 'No pending payments';

  @override
  String get noPriceHistory => 'No price history yet';

  @override
  String get company => 'Company';

  @override
  String get amount => 'Amount';

  @override
  String get status => 'Status';

  @override
  String get method => 'Method';

  @override
  String get reference => 'Reference';

  @override
  String get date => 'Date';

  @override
  String get plan => 'Plan';

  @override
  String get openPlayStore => 'Open Play Store';

  @override
  String get navHome => 'Home';

  @override
  String get navHire => 'Hire';

  @override
  String get navDrivers => 'Drivers';

  @override
  String get navFleet => 'Fleet';

  @override
  String get navMap => 'Map';

  @override
  String get navSettings => 'Settings';

  @override
  String get navJobs => 'Jobs';

  @override
  String get selectTrip => 'Select trip';

  @override
  String get startTracking => 'Start tracking';

  @override
  String get stopTracking => 'Stop tracking';

  @override
  String get trackingOn => 'Tracking on';

  @override
  String get trackingOff => 'Tracking off';

  @override
  String get trackingHint =>
      'Choose an assigned trip before starting tracking.';

  @override
  String get paymentMethod => 'Payment method';

  @override
  String get confirmPayment => 'Confirm payment';

  @override
  String get recordPayment => 'Record payment';

  @override
  String get paymentReference => 'Payment reference';

  @override
  String get cancel => 'Cancel';

  @override
  String get confirm => 'Confirm';

  @override
  String fieldRequired(String label) {
    return '$label is required';
  }

  @override
  String get valueRequired => 'Required';

  @override
  String get invalidNumber => 'Enter a valid number';

  @override
  String get cannotBeNegative => 'Cannot be negative';

  @override
  String get mustBeGreaterThanZero => 'Must be greater than zero';

  @override
  String get subscriptionRequired =>
      'An active EasyFleet subscription is required. Open Subscription to renew.';

  @override
  String get offlineQueued =>
      'No internet connection. Changes are saved and will sync when you are back online.';

  @override
  String get subscription => 'Subscription';

  @override
  String get currentPlan => 'Current plan';

  @override
  String get noSubscription => 'No subscription record found.';

  @override
  String get price => 'Price';

  @override
  String get billingHistory => 'Billing history';

  @override
  String get freeTrial => 'Free trial';

  @override
  String get active => 'Active';

  @override
  String get expiredOn => 'Expired on';

  @override
  String get validUntil => 'Valid until';

  @override
  String get daysRemaining => 'day(s) remaining';

  @override
  String get unlimitedFeatures =>
      'Unlimited trips, job postings, GPS device sync and fleet tracking. No transaction fees.';

  @override
  String get manualBankTransfer => 'Manual / bank transfer';

  @override
  String get razorpay => 'Razorpay';

  @override
  String get processing => 'Processing…';

  @override
  String get recordRequest => 'Record request';

  @override
  String get confirmPaymentRequest => 'Confirm payment request';

  @override
  String get checkingAuthorization => 'Checking authorization…';

  @override
  String get noteOptional => 'Note (optional)';

  @override
  String get recentPayments => 'Recent payments';

  @override
  String get authoritativePriceUnavailable =>
      'Authoritative price is unavailable';

  @override
  String get chooseFutureEffectiveDate => 'Choose a future effective date';

  @override
  String get enterValidNewAmount => 'Enter a valid new amount';

  @override
  String get renew => 'Renew';
}
