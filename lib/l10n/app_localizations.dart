import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_zh.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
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
    Locale('zh')
  ];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'ColorUp'**
  String get appTitle;

  /// No description provided for @landingSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Settle a poker session in seconds.'**
  String get landingSubtitle;

  /// No description provided for @createRoomHeader.
  ///
  /// In en, this message translates to:
  /// **'Create a room'**
  String get createRoomHeader;

  /// No description provided for @fieldChipsPerBuyIn.
  ///
  /// In en, this message translates to:
  /// **'Chips per buy-in'**
  String get fieldChipsPerBuyIn;

  /// No description provided for @fieldChipsPerUnit.
  ///
  /// In en, this message translates to:
  /// **'Chips per 1 unit of money'**
  String get fieldChipsPerUnit;

  /// No description provided for @fieldCurrency.
  ///
  /// In en, this message translates to:
  /// **'Currency'**
  String get fieldCurrency;

  /// No description provided for @buttonCreateRoom.
  ///
  /// In en, this message translates to:
  /// **'Create room'**
  String get buttonCreateRoom;

  /// No description provided for @buttonCreating.
  ///
  /// In en, this message translates to:
  /// **'Creating…'**
  String get buttonCreating;

  /// No description provided for @toggleEnforceHostLocale.
  ///
  /// In en, this message translates to:
  /// **'Players see my language'**
  String get toggleEnforceHostLocale;

  /// No description provided for @toggleEnforceHostLocaleSubtitle.
  ///
  /// In en, this message translates to:
  /// **'When off, each player\'s browser decides.'**
  String get toggleEnforceHostLocaleSubtitle;

  /// No description provided for @labelRoomCode.
  ///
  /// In en, this message translates to:
  /// **'ROOM CODE'**
  String get labelRoomCode;

  /// No description provided for @buttonCopyJoinLink.
  ///
  /// In en, this message translates to:
  /// **'Copy join link'**
  String get buttonCopyJoinLink;

  /// No description provided for @labelConfig.
  ///
  /// In en, this message translates to:
  /// **'CONFIG'**
  String get labelConfig;

  /// No description provided for @rosterTitle.
  ///
  /// In en, this message translates to:
  /// **'Roster ({count})'**
  String rosterTitle(int count);

  /// No description provided for @buttonRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get buttonRefresh;

  /// No description provided for @rosterEmpty.
  ///
  /// In en, this message translates to:
  /// **'No players yet. Share the code.'**
  String get rosterEmpty;

  /// No description provided for @playerStatusWaiting.
  ///
  /// In en, this message translates to:
  /// **'waiting on submission'**
  String get playerStatusWaiting;

  /// No description provided for @playerStatusAbsent.
  ///
  /// In en, this message translates to:
  /// **'marked absent'**
  String get playerStatusAbsent;

  /// No description provided for @playerStatusSubmitted.
  ///
  /// In en, this message translates to:
  /// **'{buyIns} buy-ins · {chips} chips'**
  String playerStatusSubmitted(int buyIns, int chips);

  /// No description provided for @buttonAbsent.
  ///
  /// In en, this message translates to:
  /// **'Absent'**
  String get buttonAbsent;

  /// No description provided for @buttonSettle.
  ///
  /// In en, this message translates to:
  /// **'Settle'**
  String get buttonSettle;

  /// No description provided for @hostCardTitle.
  ///
  /// In en, this message translates to:
  /// **'Your numbers'**
  String get hostCardTitle;

  /// No description provided for @hostCardName.
  ///
  /// In en, this message translates to:
  /// **'Your name'**
  String get hostCardName;

  /// No description provided for @hostCardBuyIns.
  ///
  /// In en, this message translates to:
  /// **'Number of buy-ins'**
  String get hostCardBuyIns;

  /// No description provided for @hostCardChips.
  ///
  /// In en, this message translates to:
  /// **'Remaining chips'**
  String get hostCardChips;

  /// No description provided for @buttonSubmit.
  ///
  /// In en, this message translates to:
  /// **'Submit'**
  String get buttonSubmit;

  /// No description provided for @buttonEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get buttonEdit;

  /// No description provided for @settleHelpReady.
  ///
  /// In en, this message translates to:
  /// **'Verifies chip totals, then computes who pays whom.'**
  String get settleHelpReady;

  /// No description provided for @settleHelpWaiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting for ≥2 submissions.'**
  String get settleHelpWaiting;

  /// No description provided for @errorNoActiveRoom.
  ///
  /// In en, this message translates to:
  /// **'No active room'**
  String get errorNoActiveRoom;

  /// No description provided for @errorNoWifi.
  ///
  /// In en, this message translates to:
  /// **'Connect to WiFi to host a room.'**
  String get errorNoWifi;

  /// No description provided for @dialogOverrideBody.
  ///
  /// In en, this message translates to:
  /// **'Usually means a small recount error. Override and proceed? (Only works if off by <5 chips.)'**
  String get dialogOverrideBody;

  /// No description provided for @buttonCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get buttonCancel;

  /// No description provided for @buttonOverride.
  ///
  /// In en, this message translates to:
  /// **'Override'**
  String get buttonOverride;

  /// No description provided for @dialogDiscardTitle.
  ///
  /// In en, this message translates to:
  /// **'Discard this room?'**
  String get dialogDiscardTitle;

  /// No description provided for @dialogDiscardBody.
  ///
  /// In en, this message translates to:
  /// **'Players will lose access.'**
  String get dialogDiscardBody;

  /// No description provided for @buttonDiscard.
  ///
  /// In en, this message translates to:
  /// **'Discard'**
  String get buttonDiscard;

  /// No description provided for @configSummary.
  ///
  /// In en, this message translates to:
  /// **'{chips} chips per buy-in · {ratio} chips = 1{symbol}'**
  String configSummary(int chips, int ratio, String symbol);

  /// No description provided for @resultAppBar.
  ///
  /// In en, this message translates to:
  /// **'Settlement'**
  String get resultAppBar;

  /// No description provided for @resultRoomLabel.
  ///
  /// In en, this message translates to:
  /// **'Room {code}'**
  String resultRoomLabel(String code);

  /// No description provided for @adjustmentNote.
  ///
  /// In en, this message translates to:
  /// **'Settled with a {chips}-chip recount adjustment'**
  String adjustmentNote(int chips);

  /// No description provided for @labelReceives.
  ///
  /// In en, this message translates to:
  /// **'RECEIVES'**
  String get labelReceives;

  /// No description provided for @labelPays.
  ///
  /// In en, this message translates to:
  /// **'PAYS'**
  String get labelPays;

  /// No description provided for @labelEven.
  ///
  /// In en, this message translates to:
  /// **'Even.'**
  String get labelEven;

  /// No description provided for @buttonCopyAsText.
  ///
  /// In en, this message translates to:
  /// **'Copy as text'**
  String get buttonCopyAsText;

  /// No description provided for @buttonShareImage.
  ///
  /// In en, this message translates to:
  /// **'Share image'**
  String get buttonShareImage;

  /// No description provided for @copiedToClipboard.
  ///
  /// In en, this message translates to:
  /// **'Copied to clipboard'**
  String get copiedToClipboard;

  /// No description provided for @shareCardFooter.
  ///
  /// In en, this message translates to:
  /// **'Settled with ColorUp'**
  String get shareCardFooter;

  /// No description provided for @shareFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t create the image. Try again.'**
  String get shareFailed;

  /// No description provided for @clipboardHeader.
  ///
  /// In en, this message translates to:
  /// **'ColorUp · room {code}'**
  String clipboardHeader(String code);

  /// No description provided for @clipboardReceivesLine.
  ///
  /// In en, this message translates to:
  /// **'  receives {amount} from {from}'**
  String clipboardReceivesLine(String amount, String from);

  /// No description provided for @clipboardPaysLine.
  ///
  /// In en, this message translates to:
  /// **'  pays {amount} to {to}'**
  String clipboardPaysLine(String amount, String to);

  /// No description provided for @languagePickerTitle.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get languagePickerTitle;

  /// No description provided for @languageSystem.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get languageSystem;

  /// No description provided for @languageEnglish.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get languageEnglish;

  /// No description provided for @languageChinese.
  ///
  /// In en, this message translates to:
  /// **'中文'**
  String get languageChinese;

  /// No description provided for @roomErrorRoomNotFound.
  ///
  /// In en, this message translates to:
  /// **'Room not found'**
  String get roomErrorRoomNotFound;

  /// No description provided for @roomErrorRoomClosed.
  ///
  /// In en, this message translates to:
  /// **'Room is closed'**
  String get roomErrorRoomClosed;

  /// No description provided for @roomErrorRoomAlreadySettled.
  ///
  /// In en, this message translates to:
  /// **'Room already settled'**
  String get roomErrorRoomAlreadySettled;

  /// No description provided for @roomErrorNameInvalid.
  ///
  /// In en, this message translates to:
  /// **'Name must be 1–24 characters'**
  String get roomErrorNameInvalid;

  /// No description provided for @roomErrorNameTaken.
  ///
  /// In en, this message translates to:
  /// **'Name taken'**
  String get roomErrorNameTaken;

  /// No description provided for @roomErrorPlayerNotInRoom.
  ///
  /// In en, this message translates to:
  /// **'Player not in room'**
  String get roomErrorPlayerNotInRoom;

  /// No description provided for @roomErrorBuyInCountInvalid.
  ///
  /// In en, this message translates to:
  /// **'Buy-in count must be at least 1'**
  String get roomErrorBuyInCountInvalid;

  /// No description provided for @roomErrorRemainingChipsInvalid.
  ///
  /// In en, this message translates to:
  /// **'Remaining chips can\'t be negative'**
  String get roomErrorRemainingChipsInvalid;

  /// No description provided for @roomErrorCodeGenerationFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not generate a room code, please try again'**
  String get roomErrorCodeGenerationFailed;

  /// No description provided for @roomErrorNotEnoughActivePlayers.
  ///
  /// In en, this message translates to:
  /// **'Need at least 2 active players'**
  String get roomErrorNotEnoughActivePlayers;

  /// No description provided for @roomErrorConservationFailed.
  ///
  /// In en, this message translates to:
  /// **'Off by {delta} chips'**
  String roomErrorConservationFailed(int delta);

  /// No description provided for @yourNumbersTitle.
  ///
  /// In en, this message translates to:
  /// **'YOUR NUMBERS'**
  String get yourNumbersTitle;

  /// No description provided for @playersAppearAutomatically.
  ///
  /// In en, this message translates to:
  /// **'Add players by hand, or share the code so they can join.'**
  String get playersAppearAutomatically;

  /// No description provided for @buttonSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get buttonSave;

  /// No description provided for @enterRemainingChips.
  ///
  /// In en, this message translates to:
  /// **'Enter remaining chips to save buy-ins'**
  String get enterRemainingChips;

  /// No description provided for @buttonUpdate.
  ///
  /// In en, this message translates to:
  /// **'Update'**
  String get buttonUpdate;

  /// No description provided for @chipsSuffix.
  ///
  /// In en, this message translates to:
  /// **'chips'**
  String get chipsSuffix;

  /// No description provided for @yourName.
  ///
  /// In en, this message translates to:
  /// **'Your name'**
  String get yourName;

  /// No description provided for @buyInsLabel.
  ///
  /// In en, this message translates to:
  /// **'Buy-ins'**
  String get buyInsLabel;

  /// No description provided for @remainingChipsLabel.
  ///
  /// In en, this message translates to:
  /// **'Remaining chips'**
  String get remainingChipsLabel;

  /// No description provided for @lostItAllZero.
  ///
  /// In en, this message translates to:
  /// **'Lost it all (0)'**
  String get lostItAllZero;

  /// No description provided for @yourNet.
  ///
  /// In en, this message translates to:
  /// **'Your net'**
  String get yourNet;

  /// No description provided for @tooManyChipsWarn.
  ///
  /// In en, this message translates to:
  /// **'More chips than are in the game. Double-check.'**
  String get tooManyChipsWarn;

  /// No description provided for @scanToJoinRoom.
  ///
  /// In en, this message translates to:
  /// **'SCAN TO JOIN · ROOM'**
  String get scanToJoinRoom;

  /// No description provided for @copyLink.
  ///
  /// In en, this message translates to:
  /// **'Copy link'**
  String get copyLink;

  /// No description provided for @shareLabel.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get shareLabel;

  /// No description provided for @readyToScan.
  ///
  /// In en, this message translates to:
  /// **'Ready to scan'**
  String get readyToScan;

  /// No description provided for @statusWaiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting'**
  String get statusWaiting;

  /// No description provided for @statusAbsent.
  ///
  /// In en, this message translates to:
  /// **'Absent'**
  String get statusAbsent;

  /// No description provided for @menuMarkAbsent.
  ///
  /// In en, this message translates to:
  /// **'Mark absent'**
  String get menuMarkAbsent;

  /// No description provided for @rosterRowChips.
  ///
  /// In en, this message translates to:
  /// **'{chips} chips'**
  String rosterRowChips(int chips);

  /// No description provided for @editPlayerSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit {name}\'s numbers'**
  String editPlayerSheetTitle(String name);

  /// No description provided for @loaderStartingRoom.
  ///
  /// In en, this message translates to:
  /// **'Starting your room…'**
  String get loaderStartingRoom;

  /// No description provided for @loaderFindingWifi.
  ///
  /// In en, this message translates to:
  /// **'Finding your Wi-Fi address…'**
  String get loaderFindingWifi;

  /// No description provided for @buttonRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get buttonRetry;

  /// No description provided for @couldntCreateRoom.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t create the room: {error}'**
  String couldntCreateRoom(String error);

  /// No description provided for @validationEnterPositive.
  ///
  /// In en, this message translates to:
  /// **'Enter a value greater than 0.'**
  String get validationEnterPositive;

  /// No description provided for @enterChipsAndPriceToSeeRate.
  ///
  /// In en, this message translates to:
  /// **'Enter chips and price to see the rate.'**
  String get enterChipsAndPriceToSeeRate;

  /// No description provided for @rateLinePrefix.
  ///
  /// In en, this message translates to:
  /// **'Rate · '**
  String get rateLinePrefix;

  /// No description provided for @fieldBuyInPrice.
  ///
  /// In en, this message translates to:
  /// **'Buy-in price'**
  String get fieldBuyInPrice;

  /// No description provided for @fieldBuyInPriceHint.
  ///
  /// In en, this message translates to:
  /// **'What one buy-in costs.'**
  String get fieldBuyInPriceHint;

  /// No description provided for @fieldChipsPerBuyInHint.
  ///
  /// In en, this message translates to:
  /// **'What each player starts with.'**
  String get fieldChipsPerBuyInHint;

  /// No description provided for @headerAllSettled.
  ///
  /// In en, this message translates to:
  /// **'All settled'**
  String get headerAllSettled;

  /// No description provided for @headerAllSquare.
  ///
  /// In en, this message translates to:
  /// **'All square'**
  String get headerAllSquare;

  /// No description provided for @allSquareSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Everyone broke even — nothing to settle.'**
  String get allSquareSubtitle;

  /// No description provided for @labelBiggestWinner.
  ///
  /// In en, this message translates to:
  /// **'Biggest winner'**
  String get labelBiggestWinner;

  /// No description provided for @labelRoughNight.
  ///
  /// In en, this message translates to:
  /// **'Rough night'**
  String get labelRoughNight;

  /// No description provided for @labelMostBuyIns.
  ///
  /// In en, this message translates to:
  /// **'Most buy-ins'**
  String get labelMostBuyIns;

  /// No description provided for @statPot.
  ///
  /// In en, this message translates to:
  /// **'Pot'**
  String get statPot;

  /// No description provided for @statPlayers.
  ///
  /// In en, this message translates to:
  /// **'Players'**
  String get statPlayers;

  /// No description provided for @statTransfers.
  ///
  /// In en, this message translates to:
  /// **'Transfers'**
  String get statTransfers;

  /// No description provided for @buyInsLegend.
  ///
  /// In en, this message translates to:
  /// **'buy-ins'**
  String get buyInsLegend;

  /// No description provided for @buyInCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 buy-in} other{{count} buy-ins}}'**
  String buyInCount(int count);

  /// No description provided for @sectionStandings.
  ///
  /// In en, this message translates to:
  /// **'Standings'**
  String get sectionStandings;

  /// No description provided for @sectionSettleUp.
  ///
  /// In en, this message translates to:
  /// **'Settle up'**
  String get sectionSettleUp;

  /// No description provided for @transferFrom.
  ///
  /// In en, this message translates to:
  /// **'from {name}'**
  String transferFrom(String name);

  /// No description provided for @transferTo.
  ///
  /// In en, this message translates to:
  /// **'to {name}'**
  String transferTo(String name);

  /// No description provided for @buttonDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get buttonDone;

  /// No description provided for @chipsOnTable.
  ///
  /// In en, this message translates to:
  /// **'Chips on table'**
  String get chipsOnTable;

  /// No description provided for @offByN.
  ///
  /// In en, this message translates to:
  /// **'off by {n}'**
  String offByN(int n);

  /// No description provided for @progressNOfM.
  ///
  /// In en, this message translates to:
  /// **'{entered} of {active} in'**
  String progressNOfM(int entered, int active);

  /// No description provided for @configPillLabel.
  ///
  /// In en, this message translates to:
  /// **'{chips} chips · {price} buy-in'**
  String configPillLabel(int chips, String price);

  /// No description provided for @currencySheetTitle.
  ///
  /// In en, this message translates to:
  /// **'Currency'**
  String get currencySheetTitle;

  /// No description provided for @currencyAuto.
  ///
  /// In en, this message translates to:
  /// **'Auto'**
  String get currencyAuto;

  /// No description provided for @currencyAutoSubtitle.
  ///
  /// In en, this message translates to:
  /// **'From your device region.'**
  String get currencyAutoSubtitle;

  /// No description provided for @currencyYuan.
  ///
  /// In en, this message translates to:
  /// **'Yuan'**
  String get currencyYuan;

  /// No description provided for @currencyDollar.
  ///
  /// In en, this message translates to:
  /// **'Dollar'**
  String get currencyDollar;

  /// No description provided for @currencyEuro.
  ///
  /// In en, this message translates to:
  /// **'Euro'**
  String get currencyEuro;

  /// No description provided for @currencyPound.
  ///
  /// In en, this message translates to:
  /// **'Pound'**
  String get currencyPound;

  /// No description provided for @historyTitle.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get historyTitle;

  /// No description provided for @historyEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No past sessions yet'**
  String get historyEmptyTitle;

  /// No description provided for @historyEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Settled rooms appear here. Tap one to revisit the results.'**
  String get historyEmptyBody;

  /// No description provided for @historyDeleted.
  ///
  /// In en, this message translates to:
  /// **'Deleted'**
  String get historyDeleted;

  /// No description provided for @historyUndo.
  ///
  /// In en, this message translates to:
  /// **'UNDO'**
  String get historyUndo;

  /// No description provided for @resumeLabel.
  ///
  /// In en, this message translates to:
  /// **'RESUME'**
  String get resumeLabel;

  /// No description provided for @resumeTitle.
  ///
  /// In en, this message translates to:
  /// **'Room #{code}'**
  String resumeTitle(String code);

  /// No description provided for @resumeMeta.
  ///
  /// In en, this message translates to:
  /// **'{count} players · ongoing'**
  String resumeMeta(int count);

  /// No description provided for @hubMenuCreate.
  ///
  /// In en, this message translates to:
  /// **'Create room'**
  String get hubMenuCreate;

  /// No description provided for @hubMenuJoin.
  ///
  /// In en, this message translates to:
  /// **'Join'**
  String get hubMenuJoin;

  /// No description provided for @hubMenuHistory.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get hubMenuHistory;

  /// No description provided for @discardActiveTitle.
  ///
  /// In en, this message translates to:
  /// **'Start a new room?'**
  String get discardActiveTitle;

  /// No description provided for @discardActiveBody.
  ///
  /// In en, this message translates to:
  /// **'A room is already running. Discarding will end it for any connected players.'**
  String get discardActiveBody;

  /// No description provided for @discardActiveCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get discardActiveCancel;

  /// No description provided for @discardActiveConfirm.
  ///
  /// In en, this message translates to:
  /// **'Discard & create'**
  String get discardActiveConfirm;

  /// No description provided for @addPlayerTitle.
  ///
  /// In en, this message translates to:
  /// **'Add player'**
  String get addPlayerTitle;

  /// No description provided for @buttonAddToRoster.
  ///
  /// In en, this message translates to:
  /// **'Add to roster'**
  String get buttonAddToRoster;

  /// No description provided for @menuRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get menuRemove;

  /// No description provided for @badgeHost.
  ///
  /// In en, this message translates to:
  /// **'Host'**
  String get badgeHost;

  /// No description provided for @labelNet.
  ///
  /// In en, this message translates to:
  /// **'Net'**
  String get labelNet;

  /// No description provided for @buttonEditResult.
  ///
  /// In en, this message translates to:
  /// **'Edit results'**
  String get buttonEditResult;

  /// No description provided for @buttonRecalculate.
  ///
  /// In en, this message translates to:
  /// **'Recalculate'**
  String get buttonRecalculate;

  /// No description provided for @editResultTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit results'**
  String get editResultTitle;

  /// No description provided for @dialogDiscardEditsTitle.
  ///
  /// In en, this message translates to:
  /// **'Discard changes?'**
  String get dialogDiscardEditsTitle;

  /// No description provided for @dialogDiscardEditsBody.
  ///
  /// In en, this message translates to:
  /// **'The original result stays as it was.'**
  String get dialogDiscardEditsBody;

  /// No description provided for @roomLabel.
  ///
  /// In en, this message translates to:
  /// **'ROOM'**
  String get roomLabel;

  /// No description provided for @buttonShowQr.
  ///
  /// In en, this message translates to:
  /// **'Show QR'**
  String get buttonShowQr;

  /// No description provided for @buttonHideQr.
  ///
  /// In en, this message translates to:
  /// **'Hide QR'**
  String get buttonHideQr;

  /// No description provided for @playerNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get playerNameLabel;

  /// No description provided for @addedToRoster.
  ///
  /// In en, this message translates to:
  /// **'Added {name}'**
  String addedToRoster(String name);

  /// No description provided for @hubMenuGroup.
  ///
  /// In en, this message translates to:
  /// **'Group'**
  String get hubMenuGroup;

  /// No description provided for @groupFallbackName.
  ///
  /// In en, this message translates to:
  /// **'the group'**
  String get groupFallbackName;

  /// No description provided for @groupAddSwitch.
  ///
  /// In en, this message translates to:
  /// **'Add to {name}'**
  String groupAddSwitch(String name);

  /// No description provided for @groupStaysNote.
  ///
  /// In en, this message translates to:
  /// **'It stays on the scoreboard until the owner removes it.'**
  String get groupStaysNote;

  /// No description provided for @historyDeletedStays.
  ///
  /// In en, this message translates to:
  /// **'Deleted. It stays on the {name} scoreboard.'**
  String historyDeletedStays(String name);

  /// No description provided for @groupMarkPending.
  ///
  /// In en, this message translates to:
  /// **'Waiting to upload to the scoreboard'**
  String get groupMarkPending;

  /// No description provided for @groupMarkHostedElsewhere.
  ///
  /// In en, this message translates to:
  /// **'Hosted on another phone'**
  String get groupMarkHostedElsewhere;

  /// No description provided for @groupMarkInvalid.
  ///
  /// In en, this message translates to:
  /// **'Can\'t be added to the scoreboard'**
  String get groupMarkInvalid;

  /// No description provided for @groupJoinTitle.
  ///
  /// In en, this message translates to:
  /// **'Join a group'**
  String get groupJoinTitle;

  /// No description provided for @groupJoinHint.
  ///
  /// In en, this message translates to:
  /// **'Paste the invite link'**
  String get groupJoinHint;

  /// No description provided for @groupJoinButton.
  ///
  /// In en, this message translates to:
  /// **'Join'**
  String get groupJoinButton;

  /// No description provided for @groupErrorInvalidLink.
  ///
  /// In en, this message translates to:
  /// **'That is not a valid group link.'**
  String get groupErrorInvalidLink;

  /// No description provided for @groupErrorRejected.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t join. Check the link and the key.'**
  String get groupErrorRejected;

  /// No description provided for @groupErrorOffline.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t reach the group. Check your connection.'**
  String get groupErrorOffline;

  /// No description provided for @groupPickerTitle.
  ///
  /// In en, this message translates to:
  /// **'Add past games'**
  String get groupPickerTitle;

  /// No description provided for @groupPickerBody.
  ///
  /// In en, this message translates to:
  /// **'Choose which settled games go on the scoreboard. New games are added automatically.'**
  String get groupPickerBody;

  /// No description provided for @groupPickerEmpty.
  ///
  /// In en, this message translates to:
  /// **'No settled games yet.'**
  String get groupPickerEmpty;

  /// No description provided for @groupSelectAll.
  ///
  /// In en, this message translates to:
  /// **'Select all'**
  String get groupSelectAll;

  /// No description provided for @groupContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get groupContinue;

  /// No description provided for @groupScreenTitle.
  ///
  /// In en, this message translates to:
  /// **'Group'**
  String get groupScreenTitle;

  /// No description provided for @groupLeave.
  ///
  /// In en, this message translates to:
  /// **'Leave group'**
  String get groupLeave;

  /// No description provided for @groupStatusAllSent.
  ///
  /// In en, this message translates to:
  /// **'All games sent'**
  String get groupStatusAllSent;

  /// No description provided for @groupStatusWaiting.
  ///
  /// In en, this message translates to:
  /// **'{n} waiting to send'**
  String groupStatusWaiting(int n);

  /// No description provided for @groupStatusRejected.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t upload: check the group link'**
  String get groupStatusRejected;

  /// No description provided for @groupStatusHostedElsewhere.
  ///
  /// In en, this message translates to:
  /// **'{n} hosted on another phone'**
  String groupStatusHostedElsewhere(int n);

  /// No description provided for @groupStatusInvalid.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{1 game couldn\'t be added} other{{n} games couldn\'t be added}}'**
  String groupStatusInvalid(int n);

  /// No description provided for @groupViewScoreboard.
  ///
  /// In en, this message translates to:
  /// **'View scoreboard'**
  String get groupViewScoreboard;

  /// No description provided for @groupShareScoreboard.
  ///
  /// In en, this message translates to:
  /// **'Share scoreboard'**
  String get groupShareScoreboard;

  /// No description provided for @groupAllTime.
  ///
  /// In en, this message translates to:
  /// **'All-time'**
  String get groupAllTime;

  /// No description provided for @groupOwnerTools.
  ///
  /// In en, this message translates to:
  /// **'Owner tools'**
  String get groupOwnerTools;

  /// No description provided for @groupLeaveConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Leave this group?'**
  String get groupLeaveConfirmTitle;

  /// No description provided for @groupLeaveConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'Games already on the scoreboard stay there. You can rejoin with the link.'**
  String get groupLeaveConfirmBody;

  /// No description provided for @groupCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get groupCancel;

  /// No description provided for @groupActionFailed.
  ///
  /// In en, this message translates to:
  /// **'That didn\'t work. Check your connection and try again.'**
  String get groupActionFailed;

  /// No description provided for @groupOwnerToolsTitle.
  ///
  /// In en, this message translates to:
  /// **'Owner tools'**
  String get groupOwnerToolsTitle;

  /// No description provided for @groupSeasonName.
  ///
  /// In en, this message translates to:
  /// **'Season name'**
  String get groupSeasonName;

  /// No description provided for @groupSeasonStarts.
  ///
  /// In en, this message translates to:
  /// **'Starts on {date}'**
  String groupSeasonStarts(String date);

  /// No description provided for @groupSeasonPreview.
  ///
  /// In en, this message translates to:
  /// **'Preview'**
  String get groupSeasonPreview;

  /// No description provided for @groupSeasonPreviewTitle.
  ///
  /// In en, this message translates to:
  /// **'Games that move to this season'**
  String get groupSeasonPreviewTitle;

  /// No description provided for @groupSeasonNoMoves.
  ///
  /// In en, this message translates to:
  /// **'No games will move.'**
  String get groupSeasonNoMoves;

  /// No description provided for @groupSeasonStart.
  ///
  /// In en, this message translates to:
  /// **'Start season'**
  String get groupSeasonStart;

  /// No description provided for @groupSeasonDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete season'**
  String get groupSeasonDelete;

  /// No description provided for @groupSeasonDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete season {name}?'**
  String groupSeasonDeleteTitle(String name);

  /// No description provided for @groupSeasonDeleteBody.
  ///
  /// In en, this message translates to:
  /// **'Its games return to the calendar-year season.'**
  String get groupSeasonDeleteBody;

  /// No description provided for @groupMergeButton.
  ///
  /// In en, this message translates to:
  /// **'Merge'**
  String get groupMergeButton;

  /// No description provided for @groupMergeUndo.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get groupMergeUndo;

  /// No description provided for @groupMergeHiddenNote.
  ///
  /// In en, this message translates to:
  /// **'Hidden players stay hidden after merges are undone.'**
  String get groupMergeHiddenNote;

  /// No description provided for @groupPlayerRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get groupPlayerRemove;

  /// No description provided for @groupPlayerAnonymise.
  ///
  /// In en, this message translates to:
  /// **'Anonymise'**
  String get groupPlayerAnonymise;

  /// No description provided for @groupPlayerRemoveTitle.
  ///
  /// In en, this message translates to:
  /// **'Remove {name}?'**
  String groupPlayerRemoveTitle(String name);

  /// No description provided for @groupPlayerRemoveBody.
  ///
  /// In en, this message translates to:
  /// **'Their results disappear from the scoreboard.'**
  String get groupPlayerRemoveBody;

  /// No description provided for @groupPlayerAnonymiseTitle.
  ///
  /// In en, this message translates to:
  /// **'Anonymise {name}?'**
  String groupPlayerAnonymiseTitle(String name);

  /// No description provided for @groupPlayerAnonymiseBody.
  ///
  /// In en, this message translates to:
  /// **'Their name is hidden but their results stay.'**
  String get groupPlayerAnonymiseBody;

  /// No description provided for @groupRemovedGamesSection.
  ///
  /// In en, this message translates to:
  /// **'Removed games'**
  String get groupRemovedGamesSection;

  /// No description provided for @groupRemovedNone.
  ///
  /// In en, this message translates to:
  /// **'No removed games.'**
  String get groupRemovedNone;

  /// No description provided for @groupRestore.
  ///
  /// In en, this message translates to:
  /// **'Restore'**
  String get groupRestore;

  /// No description provided for @groupRestoreNote.
  ///
  /// In en, this message translates to:
  /// **'Restores the last version uploaded before removal.'**
  String get groupRestoreNote;

  /// No description provided for @groupRemoveGameTitle.
  ///
  /// In en, this message translates to:
  /// **'Remove this game?'**
  String get groupRemoveGameTitle;

  /// No description provided for @groupRemoveGameBody.
  ///
  /// In en, this message translates to:
  /// **'It disappears from the scoreboard. You can restore it from Removed games.'**
  String get groupRemoveGameBody;

  /// No description provided for @groupRemoveGameNone.
  ///
  /// In en, this message translates to:
  /// **'No games in this season.'**
  String get groupRemoveGameNone;

  /// No description provided for @groupRebindSection.
  ///
  /// In en, this message translates to:
  /// **'Rebind a game to this phone'**
  String get groupRebindSection;

  /// No description provided for @groupRebindNone.
  ///
  /// In en, this message translates to:
  /// **'No games are hosted on another phone.'**
  String get groupRebindNone;

  /// No description provided for @groupRebindButton.
  ///
  /// In en, this message translates to:
  /// **'Rebind'**
  String get groupRebindButton;

  /// No description provided for @groupResetKeyBody.
  ///
  /// In en, this message translates to:
  /// **'The old join link stops working. Members must join again with the new one.'**
  String get groupResetKeyBody;

  /// No description provided for @groupNewJoinLink.
  ///
  /// In en, this message translates to:
  /// **'New join link'**
  String get groupNewJoinLink;

  /// No description provided for @groupNewJoinNote.
  ///
  /// In en, this message translates to:
  /// **'The old join link no longer works. Share this one with members.'**
  String get groupNewJoinNote;

  /// No description provided for @groupCopy.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get groupCopy;

  /// No description provided for @groupCopied.
  ///
  /// In en, this message translates to:
  /// **'Copied'**
  String get groupCopied;

  /// No description provided for @groupShare.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get groupShare;

  /// No description provided for @groupRemoveConfirm.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get groupRemoveConfirm;

  /// No description provided for @groupLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load some group data. Check your connection.'**
  String get groupLoadFailed;

  /// No description provided for @groupRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get groupRetry;

  /// No description provided for @groupHiddenSection.
  ///
  /// In en, this message translates to:
  /// **'Hidden players'**
  String get groupHiddenSection;

  /// No description provided for @groupHiddenNone.
  ///
  /// In en, this message translates to:
  /// **'No hidden players.'**
  String get groupHiddenNone;

  /// No description provided for @groupShowAgain.
  ///
  /// In en, this message translates to:
  /// **'Show again'**
  String get groupShowAgain;

  /// No description provided for @groupHiddenRemoved.
  ///
  /// In en, this message translates to:
  /// **'Removed'**
  String get groupHiddenRemoved;

  /// No description provided for @groupHiddenAnonymised.
  ///
  /// In en, this message translates to:
  /// **'Anonymised'**
  String get groupHiddenAnonymised;

  /// No description provided for @groupViewerErrorTitle.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load the scoreboard'**
  String get groupViewerErrorTitle;

  /// No description provided for @groupViewerErrorBody.
  ///
  /// In en, this message translates to:
  /// **'Check your internet connection.'**
  String get groupViewerErrorBody;

  /// No description provided for @groupViewerRetry.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get groupViewerRetry;

  /// No description provided for @groupViewerRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get groupViewerRefresh;

  /// No description provided for @groupViewerCopyLink.
  ///
  /// In en, this message translates to:
  /// **'Copy scoreboard link'**
  String get groupViewerCopyLink;

  /// No description provided for @groupViewerOpenInBrowser.
  ///
  /// In en, this message translates to:
  /// **'Open in browser'**
  String get groupViewerOpenInBrowser;

  /// No description provided for @groupScoreboardLabel.
  ///
  /// In en, this message translates to:
  /// **'Scoreboard'**
  String get groupScoreboardLabel;

  /// No description provided for @groupManageLabel.
  ///
  /// In en, this message translates to:
  /// **'Manage'**
  String get groupManageLabel;

  /// No description provided for @groupJoinLinkLabel.
  ///
  /// In en, this message translates to:
  /// **'Join link'**
  String get groupJoinLinkLabel;

  /// No description provided for @groupPublicPage.
  ///
  /// In en, this message translates to:
  /// **'Public page'**
  String get groupPublicPage;

  /// No description provided for @groupPublicPageHint.
  ///
  /// In en, this message translates to:
  /// **'Anyone with the address can view'**
  String get groupPublicPageHint;

  /// No description provided for @groupSeasons.
  ///
  /// In en, this message translates to:
  /// **'Seasons'**
  String get groupSeasons;

  /// No description provided for @groupPlayers.
  ///
  /// In en, this message translates to:
  /// **'Players'**
  String get groupPlayers;

  /// No description provided for @groupGames.
  ///
  /// In en, this message translates to:
  /// **'Games'**
  String get groupGames;

  /// No description provided for @groupGamesStatGames.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{game} other{games}}'**
  String groupGamesStatGames(int n);

  /// No description provided for @groupGamesStatMoved.
  ///
  /// In en, this message translates to:
  /// **'changed hands'**
  String get groupGamesStatMoved;

  /// No description provided for @groupGamesStatAvgPlayers.
  ///
  /// In en, this message translates to:
  /// **'players a night'**
  String get groupGamesStatAvgPlayers;

  /// No description provided for @groupGamePlayerCount.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{1 player} other{{n} players}}'**
  String groupGamePlayerCount(int n);

  /// No description provided for @groupGameBuyInCount.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{1 buy-in} other{{n} buy-ins}}'**
  String groupGameBuyInCount(int n);

  /// No description provided for @groupGameChangedHands.
  ///
  /// In en, this message translates to:
  /// **'{money} changed hands'**
  String groupGameChangedHands(String money);

  /// No description provided for @groupGameRemoveFromScoreboard.
  ///
  /// In en, this message translates to:
  /// **'Remove from scoreboard'**
  String get groupGameRemoveFromScoreboard;

  /// No description provided for @groupRemovedLabel.
  ///
  /// In en, this message translates to:
  /// **'Removed'**
  String get groupRemovedLabel;

  /// No description provided for @groupRemovedGamesHint.
  ///
  /// In en, this message translates to:
  /// **'Hidden from the scoreboard; you can restore them'**
  String get groupRemovedGamesHint;

  /// No description provided for @groupGamesElsewhere.
  ///
  /// In en, this message translates to:
  /// **'Games from another phone'**
  String get groupGamesElsewhere;

  /// No description provided for @groupResetJoinLink.
  ///
  /// In en, this message translates to:
  /// **'Reset join link'**
  String get groupResetJoinLink;

  /// No description provided for @groupResetJoinLinkHint.
  ///
  /// In en, this message translates to:
  /// **'Hosts must paste the new link'**
  String get groupResetJoinLinkHint;

  /// No description provided for @groupResetPill.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get groupResetPill;

  /// No description provided for @groupNewSeason.
  ///
  /// In en, this message translates to:
  /// **'New season'**
  String get groupNewSeason;

  /// No description provided for @groupSeasonsNone.
  ///
  /// In en, this message translates to:
  /// **'No seasons yet. Games are grouped by calendar year.'**
  String get groupSeasonsNone;

  /// No description provided for @groupResetJoinLinkTitle.
  ///
  /// In en, this message translates to:
  /// **'Reset the join link?'**
  String get groupResetJoinLinkTitle;

  /// No description provided for @groupResetJoinLinkButton.
  ///
  /// In en, this message translates to:
  /// **'Reset link'**
  String get groupResetJoinLinkButton;

  /// No description provided for @groupPlayersSearch.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Search 1 player} other{Search {count} players}}'**
  String groupPlayersSearch(int count);

  /// No description provided for @groupPlayersMostGames.
  ///
  /// In en, this message translates to:
  /// **'Most games first'**
  String get groupPlayersMostGames;

  /// No description provided for @groupPlayersNoMatch.
  ///
  /// In en, this message translates to:
  /// **'No players match'**
  String get groupPlayersNoMatch;

  /// No description provided for @groupPlayersNone.
  ///
  /// In en, this message translates to:
  /// **'No players on the scoreboard yet.'**
  String get groupPlayersNone;

  /// No description provided for @groupPlayerGames.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 game} other{{count} games}}'**
  String groupPlayerGames(int count);

  /// No description provided for @groupPlayerMergeInto.
  ///
  /// In en, this message translates to:
  /// **'Merge into another name…'**
  String get groupPlayerMergeInto;

  /// No description provided for @groupPlayerRemoveFromScoreboard.
  ///
  /// In en, this message translates to:
  /// **'Remove from scoreboard'**
  String get groupPlayerRemoveFromScoreboard;

  /// No description provided for @groupMergePickTitle.
  ///
  /// In en, this message translates to:
  /// **'Merge {name} into…'**
  String groupMergePickTitle(String name);

  /// No description provided for @groupMergeNoOthers.
  ///
  /// In en, this message translates to:
  /// **'No other players to merge into.'**
  String get groupMergeNoOthers;

  /// No description provided for @groupMergeConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Merge {from} into {to}?'**
  String groupMergeConfirmTitle(String from, String to);

  /// No description provided for @groupMergeConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'Their games count under {to}. You can undo this under Merged names.'**
  String groupMergeConfirmBody(String to);

  /// No description provided for @groupMergedNames.
  ///
  /// In en, this message translates to:
  /// **'Merged names'**
  String get groupMergedNames;

  /// No description provided for @groupAllTimeUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t open the all-time view. Try again later.'**
  String get groupAllTimeUnavailable;

  /// An anonymised player, as on the scoreboard.
  ///
  /// In en, this message translates to:
  /// **'Player {n}'**
  String groupAnonPlayer(String n);

  /// No description provided for @groupViewerExpired.
  ///
  /// In en, this message translates to:
  /// **'This link has expired. Tap Try again for a fresh one.'**
  String get groupViewerExpired;

  /// Under Games in owner tools: the season its count covers.
  ///
  /// In en, this message translates to:
  /// **'{season} season'**
  String groupGamesSeasonCount(String season);
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'zh'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'zh':
      return AppLocalizationsZh();
  }

  throw FlutterError(
      'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
      'an issue with the localizations generation tool. Please file an issue '
      'on GitHub with a reproducible sample app and the gen-l10n configuration '
      'that was used.');
}
