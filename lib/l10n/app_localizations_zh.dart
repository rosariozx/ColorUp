// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Chinese (`zh`).
class AppLocalizationsZh extends AppLocalizations {
  AppLocalizationsZh([String locale = 'zh']) : super(locale);

  @override
  String get appTitle => 'ColorUp';

  @override
  String get landingSubtitle => '几秒钟搞定扑克结算。';

  @override
  String get createRoomHeader => '创建房间';

  @override
  String get fieldChipsPerBuyIn => '每次买入筹码';

  @override
  String get fieldChipsPerUnit => '每 1 元货币对应筹码';

  @override
  String get fieldCurrency => '货币';

  @override
  String get buttonCreateRoom => '创建房间';

  @override
  String get buttonCreating => '创建中…';

  @override
  String get toggleEnforceHostLocale => '玩家使用我的语言';

  @override
  String get toggleEnforceHostLocaleSubtitle => '关闭时,每位玩家由各自的浏览器决定。';

  @override
  String get labelRoomCode => '房间号';

  @override
  String get buttonCopyJoinLink => '复制加入链接';

  @override
  String get labelConfig => '配置';

  @override
  String rosterTitle(int count) {
    return '玩家 ($count)';
  }

  @override
  String get buttonRefresh => '刷新';

  @override
  String get rosterEmpty => '还没有玩家加入。分享房间号吧。';

  @override
  String get playerStatusWaiting => '等待提交';

  @override
  String get playerStatusAbsent => '已标记缺席';

  @override
  String playerStatusSubmitted(int buyIns, int chips) {
    return '$buyIns 次买入 · $chips 筹码';
  }

  @override
  String get buttonAbsent => '缺席';

  @override
  String get buttonSettle => '结算';

  @override
  String get hostCardTitle => '你的数据';

  @override
  String get hostCardName => '你的名字';

  @override
  String get hostCardBuyIns => '买入次数';

  @override
  String get hostCardChips => '剩余筹码';

  @override
  String get buttonSubmit => '提交';

  @override
  String get buttonEdit => '编辑';

  @override
  String get settleHelpReady => '核对筹码总数,然后计算转账方案。';

  @override
  String get settleHelpWaiting => '等待 ≥2 名玩家提交。';

  @override
  String get errorNoActiveRoom => '没有活跃房间';

  @override
  String get errorNoWifi => '请连接 WiFi 后再开房。';

  @override
  String get dialogOverrideBody => '通常是因为复盘时算错了。是否忽略并继续?(仅在偏差小于 5 筹码时生效。)';

  @override
  String get buttonCancel => '取消';

  @override
  String get buttonOverride => '忽略并继续';

  @override
  String get dialogDiscardTitle => '放弃此房间?';

  @override
  String get dialogDiscardBody => '玩家将无法访问。';

  @override
  String get buttonDiscard => '放弃';

  @override
  String configSummary(int chips, int ratio, String symbol) {
    return '每次买入 $chips 筹码 · $ratio 筹码 = 1$symbol';
  }

  @override
  String get resultAppBar => '结算结果';

  @override
  String resultRoomLabel(String code) {
    return '房间 $code';
  }

  @override
  String adjustmentNote(int chips) {
    return '已按 $chips 筹码差额调整结算';
  }

  @override
  String get labelReceives => '收到';

  @override
  String get labelPays => '支付';

  @override
  String get labelEven => '持平。';

  @override
  String get buttonCopyAsText => '复制为文本';

  @override
  String get buttonShareImage => '分享图片';

  @override
  String get copiedToClipboard => '已复制到剪贴板';

  @override
  String get shareCardFooter => '由 ColorUp 结算';

  @override
  String get shareFailed => '无法生成图片,请重试。';

  @override
  String clipboardHeader(String code) {
    return 'ColorUp · 房间 $code';
  }

  @override
  String clipboardReceivesLine(String amount, String from) {
    return '  收到 $amount,来自 $from';
  }

  @override
  String clipboardPaysLine(String amount, String to) {
    return '  支付 $amount,给 $to';
  }

  @override
  String get languagePickerTitle => '语言';

  @override
  String get languageSystem => '跟随系统';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageChinese => '中文';

  @override
  String get roomErrorRoomNotFound => '找不到房间';

  @override
  String get roomErrorRoomClosed => '房间已关闭';

  @override
  String get roomErrorRoomAlreadySettled => '房间已结算';

  @override
  String get roomErrorNameInvalid => '名字需为 1–24 个字符';

  @override
  String get roomErrorNameTaken => '名字已被占用';

  @override
  String get roomErrorPlayerNotInRoom => '玩家不在房间中';

  @override
  String get roomErrorBuyInCountInvalid => '买入次数至少为 1';

  @override
  String get roomErrorRemainingChipsInvalid => '剩余筹码不能为负';

  @override
  String get roomErrorCodeGenerationFailed => '无法生成房间号,请重试';

  @override
  String get roomErrorNotEnoughActivePlayers => '至少需要 2 名活跃玩家';

  @override
  String roomErrorConservationFailed(int delta) {
    return '相差 $delta 筹码';
  }

  @override
  String get yourNumbersTitle => '你的数据';

  @override
  String get playersAppearAutomatically => '手动添加玩家,或分享房间号让他们加入。';

  @override
  String get buttonSave => '保存';

  @override
  String get enterRemainingChips => '请输入剩余筹码以保存买入次数';

  @override
  String get buttonUpdate => '更新';

  @override
  String get chipsSuffix => '筹码';

  @override
  String get yourName => '你的姓名';

  @override
  String get buyInsLabel => '买入次数';

  @override
  String get remainingChipsLabel => '剩余筹码';

  @override
  String get lostItAllZero => '全输光 (0)';

  @override
  String get yourNet => '你的净盈亏';

  @override
  String get tooManyChipsWarn => '筹码数超过了游戏中的总数，请再次确认。';

  @override
  String get scanToJoinRoom => '扫码加入 · 房间';

  @override
  String get copyLink => '复制链接';

  @override
  String get shareLabel => '分享';

  @override
  String get readyToScan => '可以扫码加入';

  @override
  String get statusWaiting => '等待中';

  @override
  String get statusAbsent => '已离场';

  @override
  String get menuMarkAbsent => '标为离场';

  @override
  String rosterRowChips(int chips) {
    return '$chips 筹码';
  }

  @override
  String editPlayerSheetTitle(String name) {
    return '编辑 $name 的数据';
  }

  @override
  String get loaderStartingRoom => '正在创建房间…';

  @override
  String get loaderFindingWifi => '正在获取 Wi-Fi 地址…';

  @override
  String get buttonRetry => '重试';

  @override
  String couldntCreateRoom(String error) {
    return '无法创建房间：$error';
  }

  @override
  String get validationEnterPositive => '请输入大于 0 的数值。';

  @override
  String get enterChipsAndPriceToSeeRate => '请输入筹码与买入价以查看汇率。';

  @override
  String get rateLinePrefix => '汇率 · ';

  @override
  String get fieldBuyInPrice => '买入价';

  @override
  String get fieldBuyInPriceHint => '一次买入需要多少钱。';

  @override
  String get fieldChipsPerBuyInHint => '每位玩家的起始筹码。';

  @override
  String get headerAllSettled => '全部结清';

  @override
  String get headerAllSquare => '全部相抵';

  @override
  String get allSquareSubtitle => '大家都打平了 — 无需结算。';

  @override
  String get labelBiggestWinner => '最大赢家';

  @override
  String get labelRoughNight => '今夜艰难';

  @override
  String get labelMostBuyIns => '买入最多';

  @override
  String get statPot => '彩池';

  @override
  String get statPlayers => '玩家';

  @override
  String get statTransfers => '转账';

  @override
  String get buyInsLegend => '买入次数';

  @override
  String buyInCount(int count) {
    return '买入$count次';
  }

  @override
  String get sectionStandings => '排名';

  @override
  String get sectionSettleUp => '支付清单';

  @override
  String transferFrom(String name) {
    return '来自 $name';
  }

  @override
  String transferTo(String name) {
    return '给 $name';
  }

  @override
  String get buttonDone => '完成';

  @override
  String get chipsOnTable => '桌上筹码';

  @override
  String offByN(int n) {
    return '差 $n';
  }

  @override
  String progressNOfM(int entered, int active) {
    return '$entered/$active 已提交';
  }

  @override
  String configPillLabel(int chips, String price) {
    return '$chips 筹码 · $price 一次买入';
  }

  @override
  String get currencySheetTitle => '货币';

  @override
  String get currencyAuto => '自动';

  @override
  String get currencyAutoSubtitle => '根据你的设备区域。';

  @override
  String get currencyYuan => '人民币';

  @override
  String get currencyDollar => '美元';

  @override
  String get currencyEuro => '欧元';

  @override
  String get currencyPound => '英镑';

  @override
  String get historyTitle => '历史';

  @override
  String get historyEmptyTitle => '还没有历史房间';

  @override
  String get historyEmptyBody => '结算完成的房间会出现在这里。点击查看结果。';

  @override
  String get historyDeleted => '已删除';

  @override
  String get historyUndo => '撤销';

  @override
  String get resumeLabel => '继续';

  @override
  String resumeTitle(String code) {
    return '房间 #$code';
  }

  @override
  String resumeMeta(int count) {
    return '$count 名玩家 · 进行中';
  }

  @override
  String get hubMenuCreate => '创建房间';

  @override
  String get hubMenuJoin => '加入';

  @override
  String get hubMenuHistory => '历史';

  @override
  String get discardActiveTitle => '创建新房间?';

  @override
  String get discardActiveBody => '已有房间正在进行。放弃会结束当前房间,所有玩家将断开。';

  @override
  String get discardActiveCancel => '取消';

  @override
  String get discardActiveConfirm => '放弃并创建';

  @override
  String get addPlayerTitle => '添加玩家';

  @override
  String get buttonAddToRoster => '加入名单';

  @override
  String get menuRemove => '移除';

  @override
  String get badgeHost => '主持';

  @override
  String get labelNet => '净盈亏';

  @override
  String get buttonEditResult => '修改结果';

  @override
  String get buttonRecalculate => '重新结算';

  @override
  String get editResultTitle => '修改结果';

  @override
  String get dialogDiscardEditsTitle => '放弃修改？';

  @override
  String get dialogDiscardEditsBody => '原结果将保持不变。';

  @override
  String get roomLabel => '房间';

  @override
  String get buttonShowQr => '显示二维码';

  @override
  String get buttonHideQr => '收起二维码';

  @override
  String get playerNameLabel => '姓名';

  @override
  String addedToRoster(String name) {
    return '已添加 $name';
  }

  @override
  String get hubMenuGroup => '群组';

  @override
  String get groupFallbackName => '群组';

  @override
  String groupAddSwitch(String name) {
    return '加入 $name 记分板';
  }

  @override
  String get groupStaysNote => '在群主移除之前，它会保留在记分板上。';

  @override
  String historyDeletedStays(String name) {
    return '已删除。它仍保留在 $name 记分板上。';
  }

  @override
  String get groupMarkPending => '等待上传到记分板';

  @override
  String get groupMarkHostedElsewhere => '已在另一部手机上主持';

  @override
  String get groupMarkInvalid => '无法加入记分板';

  @override
  String get groupJoinTitle => '加入群组';

  @override
  String get groupJoinHint => '粘贴邀请链接';

  @override
  String get groupJoinButton => '加入';

  @override
  String get groupErrorInvalidLink => '这不是有效的群组链接。';

  @override
  String get groupErrorRejected => '无法加入，请检查链接和密钥。';

  @override
  String get groupErrorOffline => '无法连接到群组，请检查网络。';

  @override
  String get groupPickerTitle => '添加过往牌局';

  @override
  String get groupPickerBody => '选择要放上记分板的已结算牌局。新牌局会自动加入。';

  @override
  String get groupPickerEmpty => '还没有已结算的牌局。';

  @override
  String get groupSelectAll => '全选';

  @override
  String get groupContinue => '继续';

  @override
  String get groupScreenTitle => '群组';

  @override
  String get groupLeave => '退出群组';

  @override
  String get groupStatusAllSent => '所有对局已发送';

  @override
  String groupStatusWaiting(int n) {
    return '$n 局等待发送';
  }

  @override
  String get groupStatusRejected => '无法上传：请检查群组链接';

  @override
  String groupStatusHostedElsewhere(int n) {
    return '$n 局由其他手机主持';
  }

  @override
  String groupStatusInvalid(int n) {
    return '$n 局无法加入群组';
  }

  @override
  String get groupViewScoreboard => '查看记分板';

  @override
  String get groupShareScoreboard => '分享记分板';

  @override
  String get groupAllTime => '历史总榜';

  @override
  String get groupOwnerTools => '管理工具';

  @override
  String get groupLeaveConfirmTitle => '退出此群组？';

  @override
  String get groupLeaveConfirmBody => '已在记分板上的对局会保留。你可以用链接重新加入。';

  @override
  String get groupCancel => '取消';

  @override
  String get groupActionFailed => '操作失败。请检查网络后重试。';

  @override
  String get groupOwnerToolsTitle => '管理工具';

  @override
  String get groupSeasonName => '赛季名称';

  @override
  String groupSeasonStarts(String date) {
    return '开始日期 $date';
  }

  @override
  String get groupSeasonPreview => '预览';

  @override
  String get groupSeasonPreviewTitle => '将移入此赛季的对局';

  @override
  String get groupSeasonNoMoves => '没有对局会被移动。';

  @override
  String get groupSeasonStart => '开始赛季';

  @override
  String get groupSeasonDelete => '删除赛季';

  @override
  String groupSeasonDeleteTitle(String name) {
    return '删除赛季 $name？';
  }

  @override
  String get groupSeasonDeleteBody => '其中的对局会回到按年份划分的赛季。';

  @override
  String get groupMergeButton => '合并';

  @override
  String get groupMergeUndo => '撤销';

  @override
  String get groupMergeHiddenNote => '撤销合并后，已隐藏的玩家仍保持隐藏。';

  @override
  String get groupPlayerRemove => '移除';

  @override
  String get groupPlayerAnonymise => '匿名';

  @override
  String groupPlayerRemoveTitle(String name) {
    return '移除 $name？';
  }

  @override
  String get groupPlayerRemoveBody => '其成绩将从记分板中消失。';

  @override
  String groupPlayerAnonymiseTitle(String name) {
    return '匿名 $name？';
  }

  @override
  String get groupPlayerAnonymiseBody => '名字将被隐藏，成绩保留。';

  @override
  String get groupRemovedGamesSection => '已移除的对局';

  @override
  String get groupRemovedNone => '没有已移除的对局。';

  @override
  String get groupRestore => '恢复';

  @override
  String get groupRestoreNote => '恢复的是移除前最后上传的版本。';

  @override
  String get groupRemoveGameTitle => '移除此对局？';

  @override
  String get groupRemoveGameBody => '它将从记分板消失。你可以在“已移除的对局”中恢复。';

  @override
  String get groupRemoveGameNone => '本赛季没有对局。';

  @override
  String get groupRebindSection => '将对局改由本机主持';

  @override
  String get groupRebindNone => '没有由其他手机主持的对局。';

  @override
  String get groupRebindButton => '改由本机';

  @override
  String get groupResetKeyBody => '旧的加入链接将失效，成员需用新链接重新加入。';

  @override
  String get groupNewJoinLink => '新的加入链接';

  @override
  String get groupNewJoinNote => '旧的加入链接已失效。请把这个链接发给成员。';

  @override
  String get groupCopy => '复制';

  @override
  String get groupCopied => '已复制';

  @override
  String get groupShare => '分享';

  @override
  String get groupRemoveConfirm => '移除';

  @override
  String get groupLoadFailed => '部分群组数据加载失败。请检查网络。';

  @override
  String get groupRetry => '重试';

  @override
  String get groupHiddenSection => '已隐藏的玩家';

  @override
  String get groupHiddenNone => '没有已隐藏的玩家。';

  @override
  String get groupShowAgain => '重新显示';

  @override
  String get groupHiddenRemoved => '已移除';

  @override
  String get groupHiddenAnonymised => '已匿名';

  @override
  String get groupViewerErrorTitle => '无法加载记分板';

  @override
  String get groupViewerErrorBody => '请检查网络连接。';

  @override
  String get groupViewerRetry => '重试';

  @override
  String get groupViewerRefresh => '刷新';

  @override
  String get groupViewerCopyLink => '复制记分板链接';

  @override
  String get groupViewerOpenInBrowser => '在浏览器中打开';

  @override
  String get groupScoreboardLabel => '记分板';

  @override
  String get groupManageLabel => '管理';

  @override
  String get groupJoinLinkLabel => '加入链接';

  @override
  String get groupPublicPage => '公开页面';

  @override
  String get groupPublicPageHint => '任何拿到网址的人都能查看';

  @override
  String get groupSeasons => '赛季';

  @override
  String get groupPlayers => '玩家';

  @override
  String get groupGames => '对局';

  @override
  String groupGamesStatGames(int n) {
    return '场对局';
  }

  @override
  String get groupGamesStatMoved => '易手金额';

  @override
  String get groupGamesStatAvgPlayers => '人/场';

  @override
  String groupGamePlayerCount(int n) {
    return '$n 人';
  }

  @override
  String groupGameBuyInCount(int n) {
    return '$n 次买入';
  }

  @override
  String groupGameChangedHands(String money) {
    return '易手 $money';
  }

  @override
  String get groupGameRemoveFromScoreboard => '从记分板移除';

  @override
  String get groupRemovedLabel => '已移除';

  @override
  String get groupRemovedGamesHint => '已从记分板隐藏，可以恢复';

  @override
  String get groupGamesElsewhere => '其他手机的对局';

  @override
  String get groupResetJoinLink => '重置加入链接';

  @override
  String get groupResetJoinLinkHint => '主持人需要粘贴新链接';

  @override
  String get groupResetPill => '重置';

  @override
  String get groupNewSeason => '新赛季';

  @override
  String get groupSeasonsNone => '还没有赛季。对局按年份划分。';

  @override
  String get groupResetJoinLinkTitle => '重置加入链接？';

  @override
  String get groupResetJoinLinkButton => '重置链接';

  @override
  String groupPlayersSearch(int count) {
    return '搜索 $count 位玩家';
  }

  @override
  String get groupPlayersMostGames => '按局数从多到少';

  @override
  String get groupPlayersNoMatch => '没有匹配的玩家';

  @override
  String get groupPlayersNone => '记分板上还没有玩家。';

  @override
  String groupPlayerGames(int count) {
    return '$count 局';
  }

  @override
  String get groupPlayerMergeInto => '合并到另一个名字…';

  @override
  String get groupPlayerRemoveFromScoreboard => '从记分板移除';

  @override
  String groupMergePickTitle(String name) {
    return '将 $name 合并到…';
  }

  @override
  String get groupMergeNoOthers => '没有可以合并到的其他玩家。';

  @override
  String groupMergeConfirmTitle(String from, String to) {
    return '将 $from 合并到 $to？';
  }

  @override
  String groupMergeConfirmBody(String to) {
    return '其对局将计入 $to。可在“已合并的名字”中撤销。';
  }

  @override
  String get groupMergedNames => '已合并的名字';

  @override
  String get groupAllTimeUnavailable => '无法打开历史总榜，请稍后再试。';

  @override
  String groupAnonPlayer(String n) {
    return '玩家 $n';
  }

  @override
  String get groupViewerExpired => '此链接已过期，点“重试”获取新链接。';

  @override
  String groupGamesSeasonCount(String season) {
    return '$season 赛季';
  }
}
