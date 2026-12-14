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
  String get buttonCreateRoom => 'Create room';

  @override
  String get buttonCreating => 'Creating…';

  @override
  String get toggleEnforceHostLocale => 'Players see my language';

  @override
  String get toggleEnforceHostLocaleSubtitle =>
      'When off, each player\'s browser decides.';

  @override
  String rosterTitle(int count) {
    return 'Roster ($count)';
  }

  @override
  String get buttonRefresh => 'Refresh';

  @override
  String get rosterEmpty => 'No players yet. Share the code.';

  @override
  String get buttonSettle => 'Settle';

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
  String get buttonShareImage => 'Share image';

  @override
  String get copiedToClipboard => 'Copied to clipboard';

  @override
  String get shareCardFooter => 'Settled with ColorUp';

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

  @override
  String get playersAppearAutomatically =>
      'Add players by hand, or share the code so they can join.';

  @override
  String get enterRemainingChips => 'Enter remaining chips to save buy-ins';

  @override
  String get buttonUpdate => 'Update';

  @override
  String get chipsSuffix => 'chips';

  @override
  String get yourName => 'Your name';

  @override
  String get buyInsLabel => 'Buy-ins';

  @override
  String get remainingChipsLabel => 'Remaining chips';

  @override
  String get lostItAllZero => 'Lost it all (0)';

  @override
  String get yourNet => 'Your net';

  @override
  String get tooManyChipsWarn =>
      'More chips than are in the game. Double-check.';

  @override
  String get scanToJoinRoom => 'SCAN TO JOIN · ROOM';

  @override
  String get copyLink => 'Copy link';

  @override
  String get shareLabel => 'Share';

  @override
  String get readyToScan => 'Ready to scan';

  @override
  String get statusWaiting => 'Waiting';

  @override
  String get statusAbsent => 'Absent';

  @override
  String rosterRowChips(int chips) {
    return '$chips chips';
  }

  @override
  String editPlayerSheetTitle(String name) {
    return 'Edit $name\'s numbers';
  }

  @override
  String get loaderStartingRoom => 'Starting your room…';

  @override
  String get loaderFindingWifi => 'Finding your Wi-Fi address…';

  @override
  String get buttonRetry => 'Retry';

  @override
  String couldntCreateRoom(String error) {
    return 'Couldn\'t create the room: $error';
  }

  @override
  String get validationEnterPositive => 'Enter a value greater than 0.';

  @override
  String get enterChipsAndPriceToSeeRate =>
      'Enter chips and price to see the rate.';

  @override
  String get rateLinePrefix => 'Rate · ';

  @override
  String get fieldBuyInPrice => 'Buy-in price';

  @override
  String get fieldBuyInPriceHint => 'What one buy-in costs.';

  @override
  String get fieldChipsPerBuyInHint => 'What each player starts with.';

  @override
  String get headerAllSettled => 'All settled';

  @override
  String get headerAllSquare => 'All square';

  @override
  String get allSquareSubtitle => 'Everyone broke even — nothing to settle.';

  @override
  String get labelBiggestWinner => 'Biggest winner';

  @override
  String get labelRoughNight => 'Rough night';

  @override
  String get labelMostBuyIns => 'Most buy-ins';

  @override
  String get statPot => 'Pot';

  @override
  String get statPlayers => 'Players';

  @override
  String get statTransfers => 'Transfers';

  @override
  String get buyInsLegend => 'buy-ins';

  @override
  String buyInCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count buy-ins',
      one: '1 buy-in',
    );
    return '$_temp0';
  }

  @override
  String get sectionStandings => 'Standings';

  @override
  String get sectionSettleUp => 'Settle up';

  @override
  String transferFrom(String name) {
    return 'from $name';
  }

  @override
  String transferTo(String name) {
    return 'to $name';
  }

  @override
  String get buttonDone => 'Done';

  @override
  String get chipsOnTable => 'Chips on table';

  @override
  String offByN(int n) {
    return 'off by $n';
  }

  @override
  String progressNOfM(int entered, int active) {
    return '$entered of $active in';
  }

  @override
  String configPillLabel(int chips, String price) {
    return '$chips chips · $price buy-in';
  }

  @override
  String get currencySheetTitle => 'Currency';

  @override
  String get currencyAuto => 'Auto';

  @override
  String get currencyAutoSubtitle => 'From your device region.';

  @override
  String get currencyYuan => 'Yuan';

  @override
  String get currencyDollar => 'Dollar';

  @override
  String get currencyEuro => 'Euro';

  @override
  String get currencyPound => 'Pound';

  @override
  String get historyTitle => 'History';

  @override
  String get historyEmptyTitle => 'No past sessions yet';

  @override
  String get historyEmptyBody =>
      'Settled rooms appear here. Tap one to revisit the results.';

  @override
  String get historyDeleted => 'Deleted';

  @override
  String get historyUndo => 'UNDO';

  @override
  String get resumeLabel => 'RESUME';

  @override
  String resumeTitle(String code) {
    return 'Room #$code';
  }

  @override
  String resumeMeta(int count) {
    return '$count players · ongoing';
  }

  @override
  String get hubMenuCreate => 'Create room';

  @override
  String get hubMenuJoin => 'Join';

  @override
  String get hubMenuHistory => 'History';

  @override
  String get discardActiveTitle => 'Start a new room?';

  @override
  String get discardActiveBody =>
      'A room is already running. Discarding will end it for any connected players.';

  @override
  String get discardActiveCancel => 'Cancel';

  @override
  String get discardActiveConfirm => 'Discard & create';

  @override
  String get addPlayerTitle => 'Add player';

  @override
  String get buttonAddToRoster => 'Add to roster';

  @override
  String get menuRemove => 'Remove';

  @override
  String get badgeHost => 'Host';

  @override
  String get labelNet => 'Net';

  @override
  String get buttonEditResult => 'Edit results';

  @override
  String get buttonRecalculate => 'Recalculate';

  @override
  String get editResultTitle => 'Edit results';

  @override
  String get dialogDiscardEditsTitle => 'Discard changes?';

  @override
  String get dialogDiscardEditsBody => 'The original result stays as it was.';

  @override
  String get roomLabel => 'ROOM';

  @override
  String get buttonShowQr => 'Show QR';

  @override
  String get buttonHideQr => 'Hide QR';

  @override
  String get playerNameLabel => 'Name';

  @override
  String addedToRoster(String name) {
    return 'Added $name';
  }

  @override
  String get hubMenuGroup => 'Group';

  @override
  String get groupFallbackName => 'the group';

  @override
  String groupAddSwitch(String name) {
    return 'Add to $name';
  }

  @override
  String get groupStaysNote =>
      'It stays on the scoreboard until the owner removes it.';

  @override
  String historyDeletedStays(String name) {
    return 'Deleted. It stays on the $name scoreboard.';
  }

  @override
  String get groupMarkPending => 'Waiting to upload to the scoreboard';

  @override
  String get groupMarkHostedElsewhere => 'Hosted on another phone';

  @override
  String get groupMarkInvalid => 'Can\'t be added to the scoreboard';

  @override
  String get groupJoinTitle => 'Join a group';

  @override
  String get groupJoinHint => 'Paste the invite link';

  @override
  String get groupJoinButton => 'Join';

  @override
  String get groupErrorInvalidLink => 'That is not a valid group link.';

  @override
  String get groupErrorRejected =>
      'Couldn\'t join. Check the link and the key.';

  @override
  String get groupErrorOffline =>
      'Couldn\'t reach the group. Check your connection.';

  @override
  String get groupPickerTitle => 'Add past games';

  @override
  String get groupPickerBody =>
      'Choose which settled games go on the scoreboard. New games are added automatically.';

  @override
  String get groupPickerEmpty => 'No settled games yet.';

  @override
  String get groupSelectAll => 'Select all';

  @override
  String get groupContinue => 'Continue';

  @override
  String get groupScreenTitle => 'Group';

  @override
  String get groupLeave => 'Leave group';

  @override
  String get groupStatusAllSent => 'All games sent';

  @override
  String groupStatusWaiting(int n) {
    return '$n waiting to send';
  }

  @override
  String get groupStatusRejected => 'Couldn\'t upload: check the group link';

  @override
  String groupStatusHostedElsewhere(int n) {
    return '$n hosted on another phone';
  }

  @override
  String groupStatusInvalid(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n games couldn\'t be added',
      one: '1 game couldn\'t be added',
    );
    return '$_temp0';
  }

  @override
  String get groupViewScoreboard => 'View scoreboard';

  @override
  String get groupShareScoreboard => 'Share scoreboard';

  @override
  String get groupAllTime => 'All-time';

  @override
  String get groupOwnerTools => 'Owner tools';

  @override
  String get groupLeaveConfirmTitle => 'Leave this group?';

  @override
  String get groupLeaveConfirmBody =>
      'Games already on the scoreboard stay there. You can rejoin with the link.';

  @override
  String get groupCancel => 'Cancel';

  @override
  String get groupActionFailed =>
      'That didn\'t work. Check your connection and try again.';

  @override
  String get groupOwnerToolsTitle => 'Owner tools';

  @override
  String get groupSeasonName => 'Season name';

  @override
  String groupSeasonStarts(String date) {
    return 'Starts on $date';
  }

  @override
  String get groupSeasonPreview => 'Preview';

  @override
  String get groupSeasonPreviewTitle => 'Games that move to this season';

  @override
  String get groupSeasonNoMoves => 'No games will move.';

  @override
  String get groupSeasonStart => 'Start season';

  @override
  String get groupSeasonDelete => 'Delete season';

  @override
  String groupSeasonDeleteTitle(String name) {
    return 'Delete season $name?';
  }

  @override
  String get groupSeasonDeleteBody =>
      'Its games return to the calendar-year season.';

  @override
  String get groupMergeButton => 'Merge';

  @override
  String get groupMergeUndo => 'Undo';

  @override
  String get groupMergeHiddenNote =>
      'Hidden players stay hidden after merges are undone.';

  @override
  String get groupPlayerRemove => 'Remove';

  @override
  String get groupPlayerAnonymise => 'Anonymise';

  @override
  String groupPlayerRemoveTitle(String name) {
    return 'Remove $name?';
  }

  @override
  String get groupPlayerRemoveBody =>
      'Their results disappear from the scoreboard.';

  @override
  String groupPlayerAnonymiseTitle(String name) {
    return 'Anonymise $name?';
  }

  @override
  String get groupPlayerAnonymiseBody =>
      'Their name is hidden but their results stay.';

  @override
  String get groupRemovedGamesSection => 'Removed games';

  @override
  String get groupRemovedNone => 'No removed games.';

  @override
  String get groupRestore => 'Restore';

  @override
  String get groupRestoreNote =>
      'Restores the last version uploaded before removal.';

  @override
  String get groupRemoveGameTitle => 'Remove this game?';

  @override
  String get groupRemoveGameBody =>
      'It disappears from the scoreboard. You can restore it from Removed games.';

  @override
  String get groupRemoveGameNone => 'No games in this season.';

  @override
  String get groupRebindSection => 'Rebind a game to this phone';

  @override
  String get groupRebindNone => 'No games are hosted on another phone.';

  @override
  String get groupRebindButton => 'Rebind';

  @override
  String get groupResetKeyBody =>
      'The old join link stops working. Members must join again with the new one.';

  @override
  String get groupNewJoinLink => 'New join link';

  @override
  String get groupNewJoinNote =>
      'The old join link no longer works. Share this one with members.';

  @override
  String get groupCopy => 'Copy';

  @override
  String get groupCopied => 'Copied';

  @override
  String get groupShare => 'Share';

  @override
  String get groupRemoveConfirm => 'Remove';

  @override
  String get groupLoadFailed =>
      'Couldn\'t load some group data. Check your connection.';

  @override
  String get groupRetry => 'Retry';

  @override
  String get groupHiddenSection => 'Hidden players';

  @override
  String get groupHiddenNone => 'No hidden players.';

  @override
  String get groupShowAgain => 'Show again';

  @override
  String get groupHiddenRemoved => 'Removed';

  @override
  String get groupHiddenAnonymised => 'Anonymised';

  @override
  String get groupViewerErrorTitle => 'Couldn\'t load the scoreboard';

  @override
  String get groupViewerErrorBody => 'Check your internet connection.';

  @override
  String get groupViewerRetry => 'Try again';

  @override
  String get groupViewerRefresh => 'Refresh';

  @override
  String get groupViewerCopyLink => 'Copy scoreboard link';

  @override
  String get groupViewerOpenInBrowser => 'Open in browser';

  @override
  String get groupScoreboardLabel => 'Scoreboard';

  @override
  String get groupManageLabel => 'Manage';

  @override
  String get groupJoinLinkLabel => 'Join link';

  @override
  String get groupPublicPage => 'Public page';

  @override
  String get groupPublicPageHint => 'Anyone with the address can view';

  @override
  String get groupSeasons => 'Seasons';

  @override
  String get groupPlayers => 'Players';

  @override
  String get groupGames => 'Games';

  @override
  String groupGamesStatGames(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'games',
      one: 'game',
    );
    return '$_temp0';
  }

  @override
  String get groupGamesStatMoved => 'changed hands';

  @override
  String get groupGamesStatAvgPlayers => 'players a night';

  @override
  String groupGamePlayerCount(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n players',
      one: '1 player',
    );
    return '$_temp0';
  }

  @override
  String groupGameBuyInCount(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n buy-ins',
      one: '1 buy-in',
    );
    return '$_temp0';
  }

  @override
  String groupGameChangedHands(String money) {
    return '$money changed hands';
  }

  @override
  String get groupGameRemoveFromScoreboard => 'Remove from scoreboard';

  @override
  String get groupRemovedLabel => 'Removed';

  @override
  String get groupRemovedGamesHint =>
      'Hidden from the scoreboard; you can restore them';

  @override
  String get groupGamesElsewhere => 'Games from another phone';

  @override
  String get groupResetJoinLink => 'Reset join link';

  @override
  String get groupResetJoinLinkHint => 'Hosts must paste the new link';

  @override
  String get groupResetPill => 'Reset';

  @override
  String get groupNewSeason => 'New season';

  @override
  String get groupSeasonsNone =>
      'No seasons yet. Games are grouped by calendar year.';

  @override
  String get groupResetJoinLinkTitle => 'Reset the join link?';

  @override
  String get groupResetJoinLinkButton => 'Reset link';

  @override
  String groupPlayersSearch(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Search $count players',
      one: 'Search 1 player',
    );
    return '$_temp0';
  }

  @override
  String get groupPlayersMostGames => 'Most games first';

  @override
  String get groupPlayersNoMatch => 'No players match';

  @override
  String get groupPlayersNone => 'No players on the scoreboard yet.';

  @override
  String groupPlayerGames(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count games',
      one: '1 game',
    );
    return '$_temp0';
  }

  @override
  String get groupPlayerMergeInto => 'Merge into another name…';

  @override
  String get groupPlayerRemoveFromScoreboard => 'Remove from scoreboard';

  @override
  String groupMergePickTitle(String name) {
    return 'Merge $name into…';
  }

  @override
  String get groupMergeNoOthers => 'No other players to merge into.';

  @override
  String groupMergeConfirmTitle(String from, String to) {
    return 'Merge $from into $to?';
  }

  @override
  String groupMergeConfirmBody(String to) {
    return 'Their games count under $to. You can undo this under Merged names.';
  }

  @override
  String get groupMergedNames => 'Merged names';

  @override
  String get groupAllTimeUnavailable =>
      'Couldn\'t open the all-time view. Try again later.';

  @override
  String groupAnonPlayer(String n) {
    return 'Player $n';
  }

  @override
  String get groupViewerExpired =>
      'This link has expired. Tap Try again for a fresh one.';

  @override
  String groupGamesSeasonCount(String season) {
    return '$season season';
  }

  @override
  String get groupInviteLinks => 'Invite links';

  @override
  String get groupJoinLinkRowHint =>
      'Anyone with it can join the group and add games.';

  @override
  String get groupOwnerLinkRow => 'Owner link';

  @override
  String get groupOwnerLinkRowHint =>
      'Full control of the group. Only for a co-owner.';

  @override
  String get groupShareOwnerTitle => 'Share the owner link?';

  @override
  String get groupShareOwnerBody =>
      'Whoever has it can remove games, change players and reset the links. Send it only to someone who will help run the group.';

  @override
  String groupJoinShareText(String group, String link) {
    return 'Join $group on ColorUp: $link';
  }

  @override
  String groupOwnerShareText(String group, String link) {
    return 'Owner link for $group on ColorUp (keep it private): $link';
  }

  @override
  String get groupSaveJoinTitle => 'Paste the current join link';

  @override
  String get groupSaveJoinBody =>
      'The server doesn\'t have this group\'s join link yet. Paste the link you gave your hosts once, and you can share it from here. Nobody gets cut off.';

  @override
  String get groupSaveJoinButton => 'Save';

  @override
  String get groupSaveJoinWrong =>
      'That isn\'t this group\'s current join link.';
}
