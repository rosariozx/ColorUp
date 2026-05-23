// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'ColorUp';

  @override
  String get landingSubtitle => 'Settle a poker session in seconds.';

  @override
  String get createRoomHeader => 'Create a room';

  @override
  String get fieldChipsPerBuyIn => 'Chips per buy-in';

  @override
  String get fieldChipsPerUnit => 'Chips per 1 unit of money';

  @override
  String get fieldCurrency => 'Currency';

  @override
  String get buttonCreateRoom => 'Create room';

  @override
  String get buttonCreating => 'Creating…';

  @override
  String get toggleEnforceHostLocale => 'Players see my language';

  @override
  String get toggleEnforceHostLocaleSubtitle =>
      'When off, each player\'s browser decides.';

  @override
  String get labelRoomCode => 'ROOM CODE';

  @override
  String get buttonCopyJoinLink => 'Copy join link';

  @override
  String get labelConfig => 'CONFIG';

  @override
  String rosterTitle(int count) {
    return 'Roster ($count)';
  }

  @override
  String get buttonRefresh => 'Refresh';

  @override
  String get rosterEmpty => 'No players yet. Share the code.';

  @override
  String get playerStatusWaiting => 'waiting on submission';

  @override
  String get playerStatusAbsent => 'marked absent';

  @override
  String playerStatusSubmitted(int buyIns, int chips) {
    return '$buyIns buy-ins · $chips chips';
  }

  @override
  String get buttonAbsent => 'Absent';

  @override
  String get buttonSettle => 'Settle';

  @override
  String get hostCardTitle => 'Your numbers';

  @override
  String get hostCardName => 'Your name';

  @override
  String get hostCardBuyIns => 'Number of buy-ins';

  @override
  String get hostCardChips => 'Remaining chips';

  @override
  String get buttonSubmit => 'Submit';

  @override
  String get buttonEdit => 'Edit';

  @override
  String get settleHelpReady =>
      'Verifies chip totals, then computes who pays whom.';

  @override
  String get settleHelpWaiting => 'Waiting for ≥2 submissions.';

  @override
  String get errorNoActiveRoom => 'No active room';

  @override
  String get errorNoWifi => 'Connect to WiFi to host a room.';

  @override
  String get dialogOverrideBody =>
      'Usually means a small recount error. Override and proceed? (Only works if off by <5 chips.)';

  @override
  String get buttonCancel => 'Cancel';

  @override
  String get buttonOverride => 'Override';

  @override
  String get dialogDiscardTitle => 'Discard this room?';

  @override
  String get dialogDiscardBody => 'Players will lose access.';

  @override
  String get buttonDiscard => 'Discard';

  @override
  String configSummary(int chips, int ratio, String symbol) {
    return '$chips chips per buy-in · $ratio chips = 1$symbol';
  }

  @override
  String get resultAppBar => 'Settlement';

  @override
  String resultRoomLabel(String code) {
    return 'Room $code';
  }

  @override
  String adjustmentNote(int chips) {
    return 'Settled with a $chips-chip recount adjustment';
  }

  @override
  String get labelReceives => 'RECEIVES';

  @override
  String get labelPays => 'PAYS';

  @override
  String get labelEven => 'Even.';

  @override
  String get buttonCopyAsText => 'Copy as text';

  @override
  String get buttonShareResult => 'Share result';

  @override
  String get shareCardFooter => 'Settled with ColorUp';

  @override
  String shareCardCaption(String code) {
    return 'ColorUp settlement · room $code';
  }

  @override
  String get shareFailed => 'Couldn\'t create the image. Try again.';

  @override
  String clipboardHeader(String code) {
    return 'ColorUp · room $code';
  }

  @override
  String clipboardReceivesLine(String amount, String from) {
    return '  receives $amount from $from';
  }

  @override
  String clipboardPaysLine(String amount, String to) {
    return '  pays $amount to $to';
  }

  @override
  String get languagePickerTitle => 'Language';

  @override
  String get languageSystem => 'System';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageChinese => '中文';

  @override
  String get roomErrorRoomNotFound => 'Room not found';

  @override
  String get roomErrorRoomClosed => 'Room is closed';

  @override
  String get roomErrorRoomAlreadySettled => 'Room already settled';

  @override
  String get roomErrorNameInvalid => 'Name must be 1–24 characters';

  @override
  String get roomErrorNameTaken => 'Name taken';

  @override
  String get roomErrorPlayerNotInRoom => 'Player not in room';

  @override
  String get roomErrorBuyInCountInvalid => 'Buy-in count must be at least 1';

  @override
  String get roomErrorRemainingChipsInvalid =>
      'Remaining chips can\'t be negative';

  @override
  String get roomErrorCodeGenerationFailed =>
      'Could not generate a room code, please try again';

  @override
  String get roomErrorNotEnoughActivePlayers =>
      'Need at least 2 active players';

  @override
  String roomErrorConservationFailed(int delta) {
    return 'Off by $delta chips';
  }
}
