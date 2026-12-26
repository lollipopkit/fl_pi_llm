// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'llm_l10n.dart';

// ignore_for_file: type=lint

/// The translations for Japanese (`ja`).
class LlmLocalizationsJa extends LlmLocalizations {
  LlmLocalizationsJa([String locale = 'ja']) : super(locale);

  @override
  String get addServer => 'サーバーを追加';

  @override
  String get allow => '許可';

  @override
  String get allowAlways => '常に許可';

  @override
  String get allowedWithoutAsking => '確認なしで許可';

  @override
  String allowToolFmt(String tool) {
    return '$tool を許可しますか？';
  }

  @override
  String get allProviders => 'すべてのプロバイダー';

  @override
  String alreadyExists(String path) {
    return '$path は既に存在します';
  }

  @override
  String get attachment => '添付ファイル';

  @override
  String attachUnsupported(String name) {
    return '$name を添付できません: 画像と 512 KB までのテキストファイルのみ';
  }

  @override
  String get back => '戻る';

  @override
  String get builtIn => '組み込み';

  @override
  String get camera => 'カメラ';

  @override
  String charsFmt(int n) {
    return '$n 文字';
  }

  @override
  String get chatRead => 'チャットを読む';

  @override
  String get chatSearch => 'チャットを検索';

  @override
  String get compacted => '以前のメッセージは要約されました';

  @override
  String get compaction => '長いチャットを圧縮';

  @override
  String get compactionTip =>
      'チャットがモデルのコンテキストに収まらなくなると、以前のメッセージがモデル向けに要約されます。表示上はすべて残ります。';

  @override
  String connectedFmt(int n) {
    return '接続済み · $n 個のツール';
  }

  @override
  String get copied => 'コピーしました';

  @override
  String get customProvider => 'カスタムプロバイダー';

  @override
  String get defaultModel => 'デフォルトモデル';

  @override
  String get deleteKey => 'キーを削除';

  @override
  String get deny => '拒否';

  @override
  String get discard => '破棄';

  @override
  String get disconnected => '未接続';

  @override
  String get endpoint => 'エンドポイント';

  @override
  String get extraVars => '追加の変数';

  @override
  String get extraVarsTip =>
      '1 行に 1 つの KEY=VALUE。キー以外の設定が必要なプロバイダー向けです（Azure リソース、Cloudflare アカウント）。';

  @override
  String get favorite => 'お気に入り';

  @override
  String get history => '履歴';

  @override
  String get historyToolTip => '確認なしで他のチャットを検索・閲覧';

  @override
  String get httpToolTip => 'Web ページと API を取得';

  @override
  String get image => '画像';

  @override
  String invalidLinkFmt(Object uri) {
    return '不明なリンク：$uri';
  }

  @override
  String get key => 'キー';

  @override
  String get mcpServers => 'MCP サーバー';

  @override
  String get memory => 'メモリ';

  @override
  String get memoryDelete => 'メモリを削除';

  @override
  String get memoryEdit => 'メモリを編集';

  @override
  String get memoryMove => 'メモリを移動';

  @override
  String get memorySearch => 'メモリを検索';

  @override
  String get memoryToolTip => 'モデルがチャットをまたいで保持するファイル。確認なしで読み書きします';

  @override
  String get memoryView => 'メモリを読む';

  @override
  String get memoryWrite => 'メモリを保存';

  @override
  String get message => 'メッセージ';

  @override
  String minutesSecondsFmt(int m, int s) {
    return '$m 分 $s 秒';
  }

  @override
  String get model => 'モデル';

  @override
  String modelsCountFmt(int n) {
    return '$n 個のモデル';
  }

  @override
  String get modelsListedTip =>
      '任意：エンドポイントの /models 一覧を取得します。一覧にない ID をここに追加してください。';

  @override
  String get modelsRequired => 'この API はモデル一覧を取得できません。モデル ID を 1 つ以上入力してください。';

  @override
  String moreFmt(int n) {
    return '他 $n 個';
  }

  @override
  String get noProviderKey => 'キーが設定されたプロバイダーがまだありません。追加するとチャットを始められます。';

  @override
  String get refreshModels => 'モデルを更新';

  @override
  String get regenerate => '再生成';

  @override
  String get replyInterrupted => '返信が中断されました';

  @override
  String get replyWaits => '返信はあなたの回答を待っています。';

  @override
  String get resumeReply => '続ける';

  @override
  String get sameAsChat => 'チャットと同じ';

  @override
  String get searchModels => 'モデルを検索';

  @override
  String get searchProviders => 'プロバイダーを検索';

  @override
  String secondsFmt(String n) {
    return '$n 秒';
  }

  @override
  String get send => '送信';

  @override
  String get systemPrompt => 'システムプロンプト';

  @override
  String get thought => '思考';

  @override
  String thoughtForFmt(String time) {
    return '$time 思考';
  }

  @override
  String get titleModel => 'タイトル用モデル';

  @override
  String tokensFmt(String n) {
    return '$n トークン';
  }

  @override
  String get tool => 'ツール';

  @override
  String toolCallsFmt(int n) {
    return 'ツール呼び出し $n 件';
  }

  @override
  String get toolHttpReqName => 'HTTP要求';

  @override
  String get unsavedChanges => '離れる前に変更を保存しますか?';

  @override
  String get untitled => '無題';

  @override
  String usableModelsFmt(int n, int m) {
    return '$n 個使用可能 · $m 個のプロバイダー';
  }

  @override
  String get useTools => 'ツールを使う';

  @override
  String get useToolsTip => '下で許可したもの以外、呼び出しごとに確認します';

  @override
  String get allowInsecure => '平文の HTTP を許可';

  @override
  String get allowInsecureTip =>
      'このアドレスはこの端末以外の http:// です。API キーは暗号化されずに送信され、ネットワーク経路上の誰でも読み取れます。信頼できるネットワークでのみ許可してください。';

  @override
  String get configure => '設定';

  @override
  String get supportsThinking => '思考対応';

  @override
  String get thinkingEffort => '思考レベル';

  @override
  String get providerHeaders => 'Custom headers';

  @override
  String get providerHeadersTip =>
      'Optional, sent with model listings and chat requests, such as a header this endpoint requires. Kept with the provider\'s key, and sent only to this endpoint.';

  @override
  String get providerHeadersInvalid =>
      'A header needs a name of letters, digits and dashes and a value, and no name may repeat.';

  @override
  String get providerHeadersInsecure =>
      'Headers are refused on a plain http address unless plain HTTP is allowed above.';

  @override
  String get providerAddHeader => 'Add header';

  @override
  String get mcpHeaders => 'ヘッダー';

  @override
  String get mcpHeadersTip =>
      '任意。例: 名前 Authorization、値 Bearer <token>。この端末にのみ保存され、バックアップされず、このサーバーにのみ送信されます。';

  @override
  String get mcpHeadersInvalid => 'ヘッダーには英数字とハイフンからなる名前と、値が必要です。';

  @override
  String get mcpNeedsSignIn => 'サインインが必要です';

  @override
  String get mcpSigningIn => 'ブラウザでサインインを完了してください';

  @override
  String get mcpSignedIn => 'サインインしました。このページは閉じてかまいません。';

  @override
  String get mcpSignedInShort => 'サインイン済み';

  @override
  String get mcpSignInFailed => 'サインインに失敗しました。このページを閉じてやり直してください。';

  @override
  String get mcpInsecure => 'ヘッダーの送信やサインインは https のアドレスでのみ使えます。';

  @override
  String get mcpAddHeader => 'ヘッダーを追加';

  @override
  String get mcpNotSignedIn => '未サインイン';

  @override
  String get mcpSignInTip => 'OAuth を使うサーバー向けです。サインインはブラウザで行い、トークンは自動で更新されます。';

  @override
  String get mcpConnecting => '接続中…';

  @override
  String get skills => 'Skills';

  @override
  String get skillsTip =>
      '特定の作業のための手順書で、作業が合うとモデルが読み込みます。信頼できる提供元からのみインストールしてください。モデルは skill の内容に従います。';

  @override
  String get skillSourceInvalid => 'リポジトリ、リンク、`npx skills add` コマンドのいずれでもありません';

  @override
  String get skillsNotFound => 'skill が見つかりません';

  @override
  String get skillsPick => 'インストールする skill';

  @override
  String skillsInstalledFmt(int n) {
    return '$n 件インストールしました';
  }

  @override
  String get skillsUpToDate => '最新です';

  @override
  String skillsUpdatedFmt(int n) {
    return '$n 件更新しました';
  }

  @override
  String get skillsFromFolder => 'フォルダからインストール';

  @override
  String get skillsFromZip => '.zip からインストール';

  @override
  String skillsUpdateFailedFmt(int n) {
    return '$n 件の提供元を確認できませんでした';
  }

  @override
  String get skillBuiltin => '内蔵';

  @override
  String keyFromEnvFmt(String name) {
    return '$name のキー';
  }

  @override
  String keyFromEnvTipFmt(String name) {
    return '環境変数 $name のキーを使用しています。ここに入力したキーが優先されます。';
  }

  @override
  String get skillUpdateAvailable => '更新あり';

  @override
  String skillsUpdateAllFmt(int n) {
    return 'すべて更新（$n）';
  }

  @override
  String get askUser => 'あなたに質問';

  @override
  String get fieldRequired => '必須';

  @override
  String get fieldInvalid => '形式が正しくありません';

  @override
  String get waitingForYou => 'あなたの操作待ち';

  @override
  String get otherAnswer => 'その他';

  @override
  String get otherAnswerHint => '自分の回答';

  @override
  String get commandRiskReadOnly => '読み取り専用';

  @override
  String get commandRiskUnknown => '判定不能';

  @override
  String get commandRiskCaution => 'システムを変更';

  @override
  String get commandRiskDestructive => '高リスク';

  @override
  String get permMode => '権限モード';

  @override
  String get permModeAuto => '自動';

  @override
  String get permModeManual => '手動';

  @override
  String get permModeBypass => 'すべて許可';

  @override
  String get permModeBypassOff => 'このサーバーでは無効';

  @override
  String get permTitle => 'コマンドの権限';

  @override
  String get permDefaultMode => '新しいタスクの既定モード';

  @override
  String get permManualNote => '新しいタスクは、どのルールにも該当しないすべての手順について確認します。';

  @override
  String get permAutoNote =>
      '新しいタスクでは、どのルールにも該当しない手順を下の自動モードのルールに沿ってモデルが判断します：許可なら実行、ブロックなら理由を Agent に伝え、判断がなければ確認します。';

  @override
  String get permBypassNote =>
      '削除、再起動、設定変更を含め、すべての手順を確認なしで実行します。拒否と確認のルールは引き続き有効です。';

  @override
  String get permDisableBypass => 'すべて許可をオフにする';

  @override
  String get permDisableBypassSub =>
      'すべて許可ではタスクを実行できません。すでにそのモードで始めたタスクは手動として扱います。';

  @override
  String get permDangerAsks =>
      'すべて許可のタスク以外では、元に戻せないコマンド（データ削除、パーティション操作など）はサーバー名の入力が必要です。';

  @override
  String get permRules => 'コマンドルール';

  @override
  String get permDeny => '拒否';

  @override
  String get permAsk => '確認';

  @override
  String get permAllow => '許可';

  @override
  String get permRulesHint =>
      '1 行に 1 つ。* は任意の文字列です（例: systemctl status *、apt-get install *）。末尾の :* は「 *」と同じです。連結されたコマンドは部分ごとに照合し、拒否と確認はどれか 1 つが一致すれば、許可はすべての部分が一致したときだけ適用されます。ルールは書かれた文字列に一致するもので（sh -c \'rm …\' は rm * に一致しません）、セキュリティ境界ではありません。';

  @override
  String get permAutoRules => '自動モードルール';

  @override
  String get permAutoHint =>
      'モデルが判断に使う自然文のルールです。空欄なら組み込みのルールを使います。\$defaults の行を書くと組み込みを残して追加できます。順序: ハード拒否 → ソフト拒否（許可ルールかあなたの明確な依頼で解除）→ 許可。';

  @override
  String get permEnvironment => '環境';

  @override
  String get permSoftDeny => 'ソフト拒否';

  @override
  String get permHardDeny => 'ハード拒否';

  @override
  String get permBuiltIn => '組み込みのルール';

  @override
  String permShowDefaults(int n) {
    return '組み込みのルール（$n 件）';
  }

  @override
  String get discardUnsaved => '保存していない変更を破棄しますか？';

  @override
  String get redactRules => 'Rules';

  @override
  String get redactBuiltIn => 'Built-in';

  @override
  String get redactCustom => 'Your own';

  @override
  String get redactAllow => 'Never replaced';

  @override
  String get redactPattern => 'Pattern';

  @override
  String get redactPatternHint => 'A Rust regex';

  @override
  String get redactGroup => 'Group';

  @override
  String get redactGroupHint =>
      'Which capture to replace; empty for the whole match';

  @override
  String get redactName => 'Name';

  @override
  String get redactNameHint => 'Names the placeholder, e.g. MY_TOKEN';

  @override
  String get redactEnabled => 'Replace secrets';

  @override
  String get redactAddRule => 'Add a rule';

  @override
  String get redactAddAllow => 'Never replace a value';
}
