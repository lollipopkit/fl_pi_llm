// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'llm_l10n.dart';

// ignore_for_file: type=lint

/// The translations for Chinese (`zh`).
class LlmLocalizationsZh extends LlmLocalizations {
  LlmLocalizationsZh([String locale = 'zh']) : super(locale);

  @override
  String get addServer => '添加服务器';

  @override
  String get allow => '允许';

  @override
  String get allowAlways => '始终允许';

  @override
  String get allowedWithoutAsking => '无需询问即可使用';

  @override
  String allowToolFmt(String tool) {
    return '允许$tool？';
  }

  @override
  String get allProviders => '全部提供商';

  @override
  String alreadyExists(String path) {
    return '$path 已存在';
  }

  @override
  String get attachment => '附件';

  @override
  String attachUnsupported(String name) {
    return '无法附加 $name:仅支持图片和 512 KB 以内的文本文件';
  }

  @override
  String get back => '返回';

  @override
  String get builtIn => '内置';

  @override
  String get camera => '相机';

  @override
  String charsFmt(int n) {
    return '$n 字符';
  }

  @override
  String get chatRead => '读取对话';

  @override
  String get chatSearch => '搜索对话';

  @override
  String get compacted => '较早的消息已被总结';

  @override
  String get compaction => '压缩长对话';

  @override
  String get compactionTip => '对话超出模型上下文时，较早的消息会被总结后发给模型；你仍然能看到全部消息。';

  @override
  String connectedFmt(int n) {
    return '已连接 · $n 个工具';
  }

  @override
  String get copied => '已复制';

  @override
  String get customProvider => '自定义提供商';

  @override
  String get defaultModel => '默认模型';

  @override
  String get deleteKey => '删除密钥';

  @override
  String get deny => '拒绝';

  @override
  String get discard => '放弃';

  @override
  String get disconnected => '未连接';

  @override
  String get endpoint => '端点';

  @override
  String get extraVars => '额外变量';

  @override
  String get extraVarsTip =>
      '每行一个 KEY=VALUE，用于需要不止一个 key 的提供商（如 Azure 资源、Cloudflare 账号）。';

  @override
  String get favorite => '收藏';

  @override
  String get history => '历史';

  @override
  String get historyToolTip => '搜索和读取其他对话,无需确认';

  @override
  String get httpToolTip => '获取网页和 API';

  @override
  String get image => '图片';

  @override
  String invalidLinkFmt(Object uri) {
    return '未知链接：$uri';
  }

  @override
  String get key => '密钥';

  @override
  String get mcpServers => 'MCP 服务器';

  @override
  String get memory => '记忆';

  @override
  String get memoryDelete => '删除记忆';

  @override
  String get memoryEdit => '编辑记忆';

  @override
  String get memoryMove => '移动记忆';

  @override
  String get memorySearch => '搜索记忆';

  @override
  String get memoryToolTip => '模型跨对话保存的文件,读写无需确认';

  @override
  String get memoryView => '读取记忆';

  @override
  String get memoryWrite => '保存记忆';

  @override
  String get message => '消息';

  @override
  String minutesSecondsFmt(int m, int s) {
    return '$m 分 $s 秒';
  }

  @override
  String get model => '模型';

  @override
  String modelsCountFmt(int n) {
    return '$n 个模型';
  }

  @override
  String get modelsListedTip => '可选：会自动获取端点 /models 的模型列表，此处补充其中没有的 ID。';

  @override
  String get modelsRequired => '该 API 无法获取模型列表，请至少填写一个模型 ID。';

  @override
  String moreFmt(int n) {
    return '还有 $n 个';
  }

  @override
  String get noProviderKey => '还没有任何提供商配置了 key，添加一个即可开始对话。';

  @override
  String get refreshModels => '刷新模型';

  @override
  String get regenerate => '重新生成';

  @override
  String get replyInterrupted => '回复被中断';

  @override
  String get replyWaits => '回复会等待你的决定。';

  @override
  String get resumeReply => '继续';

  @override
  String get sameAsChat => '与对话相同';

  @override
  String get searchModels => '搜索模型';

  @override
  String get searchProviders => '搜索提供商';

  @override
  String secondsFmt(String n) {
    return '$n 秒';
  }

  @override
  String get send => '发送';

  @override
  String get systemPrompt => '系统提示词';

  @override
  String get thought => '已思考';

  @override
  String thoughtForFmt(String time) {
    return '思考了 $time';
  }

  @override
  String get titleModel => '生成标题的模型';

  @override
  String tokensFmt(String n) {
    return '$n tokens';
  }

  @override
  String get tool => '工具';

  @override
  String toolCallsFmt(int n) {
    return '$n 次工具调用';
  }

  @override
  String get toolHttpReqName => 'Http 请求';

  @override
  String get unsavedChanges => '离开前保存更改?';

  @override
  String get untitled => '未命名';

  @override
  String usableModelsFmt(int n, int m) {
    return '$n 个可用 · $m 个提供商';
  }

  @override
  String get useTools => '使用工具';

  @override
  String get useToolsTip => '每次调用都会先询问，除非已在下方允许';

  @override
  String get allowInsecure => '允许明文 HTTP';

  @override
  String get allowInsecureTip =>
      '该地址是本机以外的 http://，API Key 会以明文发送，网络路径上的任何人都能读取。仅在可信网络中开启。';

  @override
  String get configure => '配置';

  @override
  String get supportsThinking => '支持思考';

  @override
  String get thinkingEffort => '思考强度';

  @override
  String get providerHeaders => '自定义请求头';

  @override
  String get providerHeadersInvalid => '请求头需要有效的名称和值，且名称不能重复。';

  @override
  String get providerHeadersInsecure => '未允许明文 HTTP 时，请求头不能用于明文 http 地址。';

  @override
  String get providerAddHeader => '添加请求头';

  @override
  String get mcpHeaders => '请求头';

  @override
  String get mcpHeadersTip =>
      '可选，例如名称 Authorization、值 Bearer <token>。只保存在本机，不会备份，只发送给该服务器。';

  @override
  String get mcpHeadersInvalid => '请求头需要名称和值，名称只能包含字母、数字和连字符。';

  @override
  String get mcpNeedsSignIn => '需要登录';

  @override
  String get mcpSigningIn => '请在浏览器中完成登录';

  @override
  String get mcpSignedIn => '已登录，可以关闭此页面。';

  @override
  String get mcpSignedInShort => '已登录';

  @override
  String get mcpSignInFailed => '登录失败，可以关闭此页面后重试。';

  @override
  String get mcpInsecure => '只有 https 地址可以使用请求头或登录。';

  @override
  String get mcpAddHeader => '添加请求头';

  @override
  String get mcpNotSignedIn => '未登录';

  @override
  String get mcpSignInTip => '适用于使用 OAuth 的服务器。在浏览器中完成登录，token 会自动续期。';

  @override
  String get mcpConnecting => '连接中…';

  @override
  String get skills => 'Skills';

  @override
  String get skillsTip => '特定任务的操作说明，任务符合时模型会读取并遵循。只安装你信任的来源：模型会按 skill 的内容执行。';

  @override
  String get skillSourceInvalid => '无法识别：请输入仓库、链接或 `npx skills add` 命令';

  @override
  String get skillsNotFound => '没有找到 skill';

  @override
  String get skillsPick => '选择要安装的 skill';

  @override
  String skillsInstalledFmt(int n) {
    return '已安装 $n 个';
  }

  @override
  String get skillsUpToDate => '已是最新';

  @override
  String skillsUpdatedFmt(int n) {
    return '已更新 $n 个';
  }

  @override
  String get skillsFromFolder => '从文件夹安装';

  @override
  String get skillsFromZip => '从 .zip 安装';

  @override
  String skillsUpdateFailedFmt(int n) {
    return '$n 个来源检查失败';
  }

  @override
  String get skillBuiltin => '内置';

  @override
  String keyFromEnvFmt(String name) {
    return 'key 来自 $name';
  }

  @override
  String keyFromEnvTipFmt(String name) {
    return '当前使用环境变量 $name 中的 key。在此填写的 key 会优先使用。';
  }

  @override
  String get skillUpdateAvailable => '有更新';

  @override
  String skillsUpdateAllFmt(int n) {
    return '全部更新（$n）';
  }

  @override
  String get askUser => '向你询问';

  @override
  String get fieldRequired => '必填';

  @override
  String get fieldInvalid => '格式不正确';

  @override
  String get waitingForYou => '等你处理';

  @override
  String get otherAnswer => '其他';

  @override
  String get otherAnswerHint => '填写你的答案';

  @override
  String get commandRiskReadOnly => '只读';

  @override
  String get commandRiskUnknown => '未判定';

  @override
  String get commandRiskCaution => '会更改系统';

  @override
  String get commandRiskDestructive => '高风险';

  @override
  String get permMode => '权限模式';

  @override
  String get permModeAuto => '自动';

  @override
  String get permModeManual => '手动';

  @override
  String get permModeBypass => '全部放行';

  @override
  String get permModeBypassOff => '此服务器已关闭';

  @override
  String get permTitle => '命令权限';

  @override
  String get permDefaultMode => '新任务的默认模式';

  @override
  String get permManualNote => '规则没有覆盖的每一步都会询问你。';

  @override
  String get permAutoNote =>
      '规则没有覆盖的每一步交给模型按下面的自动模式规则判断：允许就执行，拦截就把原因告诉 Agent；没有结论时询问你。';

  @override
  String get permBypassNote => '所有步骤直接执行，包括删除、重启和改配置，不再询问。拒绝和询问规则仍然生效。';

  @override
  String get permDisableBypass => '关闭全部放行';

  @override
  String get permDisableBypassSub => '任务不能以全部放行运行；已经以它发起的任务按手动处理。';

  @override
  String get permDangerAsks => '除全部放行的任务外，无法撤销的命令（删除数据、分区等）都需要你输入服务器名确认。';

  @override
  String get permRules => '命令规则';

  @override
  String get permDeny => '拒绝';

  @override
  String get permAsk => '询问';

  @override
  String get permAllow => '允许';

  @override
  String get permRulesHint =>
      '每行一条。* 代表任意文本，如 systemctl status * 或 apt-get install *；末尾的 :* 与“ *”相同。组合命令会拆开逐段匹配：拒绝和询问只要有一段命中就生效，允许要求每一段都被覆盖。规则按命令文本匹配（sh -c \'rm …\' 不会命中 rm *），不是安全边界。';

  @override
  String get permAutoRules => '自动模式规则';

  @override
  String get permAutoHint =>
      '用自然语言写，供模型判断。留空使用内置规则；写一行 \$defaults 可以保留内置规则并追加自己的。顺序：硬拒绝 → 软拒绝（允许规则或你明确要求的操作可以放行）→ 允许。';

  @override
  String get permEnvironment => '环境';

  @override
  String get permSoftDeny => '软拒绝';

  @override
  String get permHardDeny => '硬拒绝';

  @override
  String get permBuiltIn => '使用内置规则';

  @override
  String permShowDefaults(int n) {
    return '内置规则（$n 条）';
  }

  @override
  String get discardUnsaved => '放弃未保存的修改？';

  @override
  String get redactRules => '规则';

  @override
  String get redactBuiltIn => '内置';

  @override
  String get redactCustom => '自定义';

  @override
  String get redactAllow => '永不替换';

  @override
  String get redactPattern => '正则';

  @override
  String get redactPatternHint => 'Rust 正则';

  @override
  String get redactGroup => '分组';

  @override
  String get redactGroupHint => '替换哪个捕获组；留空替换整个匹配';

  @override
  String get redactName => '名称';

  @override
  String get redactNameHint => '用作占位符名称，如 MY_TOKEN';

  @override
  String get redactEnabled => '替换机密';

  @override
  String get redactAddRule => '添加规则';

  @override
  String get redactAddAllow => '添加例外值';

  @override
  String get voiceInput => '语音输入';

  @override
  String get voiceModels => '语音模型';

  @override
  String get voiceMirror => '模型镜像';

  @override
  String get voicePermissionDenied => '未获得麦克风权限';

  @override
  String get voiceInstalled => '已下载';
}

/// The translations for Chinese, as used in Taiwan (`zh_TW`).
class LlmLocalizationsZhTw extends LlmLocalizationsZh {
  LlmLocalizationsZhTw() : super('zh_TW');

  @override
  String get addServer => '新增伺服器';

  @override
  String get allow => '允許';

  @override
  String get allowAlways => '一律允許';

  @override
  String get allowedWithoutAsking => '無需詢問即可使用';

  @override
  String allowToolFmt(String tool) {
    return '允許$tool？';
  }

  @override
  String get allProviders => '全部提供者';

  @override
  String alreadyExists(String path) {
    return '$path 已存在';
  }

  @override
  String get attachment => '附件';

  @override
  String attachUnsupported(String name) {
    return '無法附加 $name:僅支援圖片和 512 KB 以內的文字檔';
  }

  @override
  String get back => '返回';

  @override
  String get builtIn => '內建';

  @override
  String get camera => '相機';

  @override
  String charsFmt(int n) {
    return '$n 字元';
  }

  @override
  String get chatRead => '讀取對話';

  @override
  String get chatSearch => '搜尋對話';

  @override
  String get compacted => '較早的訊息已被摘要';

  @override
  String get compaction => '壓縮長對話';

  @override
  String get compactionTip => '當對話超出模型的上下文時，較早的訊息會為模型摘要。你仍可看到全部訊息。';

  @override
  String connectedFmt(int n) {
    return '已連線 · $n 個工具';
  }

  @override
  String get copied => '已複製';

  @override
  String get customProvider => '自訂提供者';

  @override
  String get defaultModel => '預設模型';

  @override
  String get deleteKey => '刪除金鑰';

  @override
  String get deny => '拒絕';

  @override
  String get discard => '捨棄';

  @override
  String get disconnected => '未連線';

  @override
  String get endpoint => '端點';

  @override
  String get extraVars => '額外變數';

  @override
  String get extraVarsTip =>
      '每行一個 KEY=VALUE，用於除金鑰外還需要其他設定的提供者（Azure 資源、Cloudflare 帳號）。';

  @override
  String get favorite => '收藏';

  @override
  String get history => '歷史';

  @override
  String get historyToolTip => '搜尋和讀取其他對話,無需確認';

  @override
  String get httpToolTip => '取得網頁和 API';

  @override
  String get image => '圖片';

  @override
  String invalidLinkFmt(Object uri) {
    return '未知連結：$uri';
  }

  @override
  String get key => '金鑰';

  @override
  String get mcpServers => 'MCP 伺服器';

  @override
  String get memory => '記憶';

  @override
  String get memoryDelete => '刪除記憶';

  @override
  String get memoryEdit => '編輯記憶';

  @override
  String get memoryMove => '移動記憶';

  @override
  String get memorySearch => '搜尋記憶';

  @override
  String get memoryToolTip => '模型跨對話保存的檔案,讀寫無需確認';

  @override
  String get memoryView => '讀取記憶';

  @override
  String get memoryWrite => '儲存記憶';

  @override
  String get message => '訊息';

  @override
  String minutesSecondsFmt(int m, int s) {
    return '$m 分 $s 秒';
  }

  @override
  String get model => '模型';

  @override
  String modelsCountFmt(int n) {
    return '$n 個模型';
  }

  @override
  String get modelsListedTip => '可選：會自動取得端點 /models 的模型清單，此處補充其中沒有的 ID。';

  @override
  String get modelsRequired => '此 API 無法取得模型清單，請至少填寫一個模型 ID。';

  @override
  String moreFmt(int n) {
    return '還有 $n 個';
  }

  @override
  String get noProviderKey => '還沒有提供者設定了金鑰。新增一個即可開始聊天。';

  @override
  String get refreshModels => '重新整理模型';

  @override
  String get regenerate => '重新生成';

  @override
  String get replyInterrupted => '回覆被中斷';

  @override
  String get replyWaits => '回覆會等待你的決定。';

  @override
  String get resumeReply => '繼續';

  @override
  String get sameAsChat => '與對話相同';

  @override
  String get searchModels => '搜尋模型';

  @override
  String get searchProviders => '搜尋提供者';

  @override
  String secondsFmt(String n) {
    return '$n 秒';
  }

  @override
  String get send => '傳送';

  @override
  String get systemPrompt => '系統提示詞';

  @override
  String get thought => '已思考';

  @override
  String thoughtForFmt(String time) {
    return '思考了 $time';
  }

  @override
  String get titleModel => '標題模型';

  @override
  String tokensFmt(String n) {
    return '$n tokens';
  }

  @override
  String get tool => '工具';

  @override
  String toolCallsFmt(int n) {
    return '$n 次工具呼叫';
  }

  @override
  String get toolHttpReqName => 'Http 請求';

  @override
  String get unsavedChanges => '離開前儲存變更?';

  @override
  String get untitled => '未命名';

  @override
  String usableModelsFmt(int n, int m) {
    return '$n 個可用 · $m 個提供者';
  }

  @override
  String get useTools => '使用工具';

  @override
  String get useToolsTip => '每次呼叫都會先詢問，除非已在下方允許';

  @override
  String get allowInsecure => '允許明文 HTTP';

  @override
  String get allowInsecureTip =>
      '該位址是本機以外的 http://，API Key 會以明文傳送，網路路徑上的任何人都能讀取。僅在可信網路中開啟。';

  @override
  String get configure => '設定';

  @override
  String get supportsThinking => '支援思考';

  @override
  String get thinkingEffort => '思考強度';

  @override
  String get providerHeaders => '自訂請求標頭';

  @override
  String get providerHeadersInvalid => '請求標頭需要有效的名稱和值，且名稱不能重複。';

  @override
  String get providerHeadersInsecure => '未允許明文 HTTP 時，請求標頭不能用於明文 http 位址。';

  @override
  String get providerAddHeader => '新增請求標頭';

  @override
  String get mcpHeaders => '請求標頭';

  @override
  String get mcpHeadersTip =>
      '選填，例如名稱 Authorization、值 Bearer <token>。只儲存在本機，不會備份，只傳送給此伺服器。';

  @override
  String get mcpHeadersInvalid => '請求標頭需要名稱和值，名稱只能包含字母、數字和連字號。';

  @override
  String get mcpNeedsSignIn => '需要登入';

  @override
  String get mcpSigningIn => '請在瀏覽器中完成登入';

  @override
  String get mcpSignedIn => '已登入，可以關閉此頁面。';

  @override
  String get mcpSignedInShort => '已登入';

  @override
  String get mcpSignInFailed => '登入失敗，可以關閉此頁面後重試。';

  @override
  String get mcpInsecure => '只有 https 位址可以使用請求標頭或登入。';

  @override
  String get mcpAddHeader => '新增請求標頭';

  @override
  String get mcpNotSignedIn => '未登入';

  @override
  String get mcpSignInTip => '適用於使用 OAuth 的伺服器。在瀏覽器中完成登入，token 會自動續期。';

  @override
  String get mcpConnecting => '連線中…';

  @override
  String get skills => 'Skills';

  @override
  String get skillsTip => '特定任務的操作說明，任務符合時模型會讀取並遵循。只安裝你信任的來源：模型會依 skill 的內容執行。';

  @override
  String get skillSourceInvalid => '無法辨識：請輸入儲存庫、連結或 `npx skills add` 指令';

  @override
  String get skillsNotFound => '沒有找到 skill';

  @override
  String get skillsPick => '選擇要安裝的 skill';

  @override
  String skillsInstalledFmt(int n) {
    return '已安裝 $n 個';
  }

  @override
  String get skillsUpToDate => '已是最新';

  @override
  String skillsUpdatedFmt(int n) {
    return '已更新 $n 個';
  }

  @override
  String get skillsFromFolder => '從資料夾安裝';

  @override
  String get skillsFromZip => '從 .zip 安裝';

  @override
  String skillsUpdateFailedFmt(int n) {
    return '$n 個來源檢查失敗';
  }

  @override
  String get skillBuiltin => '內建';

  @override
  String keyFromEnvFmt(String name) {
    return 'key 來自 $name';
  }

  @override
  String keyFromEnvTipFmt(String name) {
    return '目前使用環境變數 $name 中的 key。在此填寫的 key 會優先使用。';
  }

  @override
  String get skillUpdateAvailable => '有更新';

  @override
  String skillsUpdateAllFmt(int n) {
    return '全部更新（$n）';
  }

  @override
  String get askUser => '向你詢問';

  @override
  String get fieldRequired => '必填';

  @override
  String get fieldInvalid => '格式不正確';

  @override
  String get waitingForYou => '等你處理';

  @override
  String get otherAnswer => '其他';

  @override
  String get otherAnswerHint => '填寫你的答案';

  @override
  String get commandRiskReadOnly => '唯讀';

  @override
  String get commandRiskUnknown => '未判定';

  @override
  String get commandRiskCaution => '會變更系統';

  @override
  String get commandRiskDestructive => '高風險';

  @override
  String get permMode => '權限模式';

  @override
  String get permModeAuto => '自動';

  @override
  String get permModeManual => '手動';

  @override
  String get permModeBypass => '全部允許';

  @override
  String get permModeBypassOff => '此伺服器已關閉';

  @override
  String get permTitle => '命令權限';

  @override
  String get permDefaultMode => '新任務的預設模式';

  @override
  String get permManualNote => '規則未涵蓋的每一步都會詢問您。';

  @override
  String get permAutoNote =>
      '規則未涵蓋的每一步交由模型依下方的自動模式規則判斷：允許就執行，攔截就把原因告訴 Agent；沒有結論時詢問您。';

  @override
  String get permBypassNote => '所有步驟直接執行，包括刪除、重新啟動和修改設定，不再詢問。拒絕和詢問規則仍然生效。';

  @override
  String get permDisableBypass => '關閉全部放行';

  @override
  String get permDisableBypassSub => '任務不能以全部放行執行；已經以它發起的任務按手動處理。';

  @override
  String get permDangerAsks => '除全部放行的任務外，無法復原的命令（刪除資料、分割區等）都需要你輸入伺服器名稱確認。';

  @override
  String get permRules => '命令規則';

  @override
  String get permDeny => '拒絕';

  @override
  String get permAsk => '詢問';

  @override
  String get permAllow => '允許';

  @override
  String get permRulesHint =>
      '每行一條。* 代表任意文字，如 systemctl status * 或 apt-get install *；結尾的 :* 與「 *」相同。組合命令會拆開逐段比對：拒絕和詢問只要有一段命中就生效，允許要求每一段都被涵蓋。規則依命令文字比對（sh -c \'rm …\' 不會命中 rm *），不是安全邊界。';

  @override
  String get permAutoRules => '自動模式規則';

  @override
  String get permAutoHint =>
      '以自然語言撰寫，供模型判斷。留空使用內建規則；寫一行 \$defaults 可保留內建規則並追加自己的。順序：硬拒絕 → 軟拒絕（允許規則或你明確要求的操作可以放行）→ 允許。';

  @override
  String get permEnvironment => '環境';

  @override
  String get permSoftDeny => '軟拒絕';

  @override
  String get permHardDeny => '硬拒絕';

  @override
  String get permBuiltIn => '使用內建規則';

  @override
  String permShowDefaults(int n) {
    return '內建規則（$n 條）';
  }

  @override
  String get discardUnsaved => '放棄未儲存的修改？';

  @override
  String get voiceInput => '語音輸入';

  @override
  String get voiceModels => '語音模型';

  @override
  String get voiceMirror => '模型鏡像';

  @override
  String get voicePermissionDenied => '未取得麥克風權限';

  @override
  String get voiceInstalled => '已下載';
}
