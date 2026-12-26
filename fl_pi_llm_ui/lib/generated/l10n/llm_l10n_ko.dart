// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'llm_l10n.dart';

// ignore_for_file: type=lint

/// The translations for Korean (`ko`).
class LlmLocalizationsKo extends LlmLocalizations {
  LlmLocalizationsKo([String locale = 'ko']) : super(locale);

  @override
  String get addServer => '서버 추가';

  @override
  String get allow => '허용';

  @override
  String get allowAlways => '항상 허용';

  @override
  String get allowedWithoutAsking => '묻지 않고 허용됨';

  @override
  String allowToolFmt(String tool) {
    return '$tool을(를) 허용할까요?';
  }

  @override
  String get allProviders => '모든 제공자';

  @override
  String alreadyExists(String path) {
    return '$path이(가) 이미 있습니다';
  }

  @override
  String get attachment => '첨부 파일';

  @override
  String attachUnsupported(String name) {
    return '$name을(를) 첨부할 수 없습니다: 이미지와 512 KB 이하의 텍스트 파일만 지원됩니다';
  }

  @override
  String get back => '뒤로';

  @override
  String get builtIn => '내장';

  @override
  String get camera => '카메라';

  @override
  String charsFmt(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '문자 $n개',
      one: '문자 1개',
    );
    return '$_temp0';
  }

  @override
  String get chatRead => '채팅 읽기';

  @override
  String get chatSearch => '채팅 검색';

  @override
  String get compacted => '이전 메시지가 요약되었습니다';

  @override
  String get compaction => '긴 채팅 압축';

  @override
  String get compactionTip =>
      '채팅이 모델의 컨텍스트에 더 이상 들어가지 않으면 모델을 위해 이전 메시지를 요약합니다. 모든 메시지는 계속 볼 수 있습니다.';

  @override
  String connectedFmt(int n) {
    return '연결됨 · 도구 $n개';
  }

  @override
  String get copied => '복사됨';

  @override
  String get customProvider => '사용자 지정 제공자';

  @override
  String get defaultModel => '기본 모델';

  @override
  String get deleteKey => '키 삭제';

  @override
  String get deny => '거부';

  @override
  String get discard => '취소';

  @override
  String get disconnected => '연결 끊김';

  @override
  String get endpoint => 'Endpoint';

  @override
  String get extraVars => '추가 변수';

  @override
  String get extraVarsTip =>
      '키 외에 추가 값이 필요한 제공자를 위해 한 줄에 하나씩 KEY=VALUE를 입력하세요(Azure 리소스, Cloudflare 계정).';

  @override
  String get favorite => '즐겨찾기';

  @override
  String get history => '기록';

  @override
  String get historyToolTip => '묻지 않고 다른 채팅 검색 및 읽기';

  @override
  String get httpToolTip => '웹 페이지와 API 가져오기';

  @override
  String get image => '이미지';

  @override
  String invalidLinkFmt(Object uri) {
    return '잘못된 링크: $uri';
  }

  @override
  String get key => '키';

  @override
  String get mcpServers => 'MCP 서버';

  @override
  String get memory => '메모리';

  @override
  String get memoryDelete => '메모리 삭제';

  @override
  String get memoryEdit => '메모리 수정';

  @override
  String get memoryMove => '메모리 이동';

  @override
  String get memorySearch => '메모리 검색';

  @override
  String get memoryToolTip => '모델이 채팅 간에 보관하는 파일이며 묻지 않고 읽고 씁니다';

  @override
  String get memoryView => '메모리 읽기';

  @override
  String get memoryWrite => '메모리 저장';

  @override
  String get message => '메시지';

  @override
  String minutesSecondsFmt(int m, int s) {
    return '$m분 $s초';
  }

  @override
  String get model => '모델';

  @override
  String modelsCountFmt(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '모델 $n개',
      one: '모델 1개',
    );
    return '$_temp0';
  }

  @override
  String get modelsListedTip =>
      '선택 사항: endpoint의 /models 목록을 가져옵니다. 목록에 없는 ID를 추가하세요.';

  @override
  String get modelsRequired => '이 API는 모델 목록을 제공하지 않습니다. 모델 ID를 하나 이상 입력하세요.';

  @override
  String moreFmt(int n) {
    return '외 $n개';
  }

  @override
  String get noProviderKey => '아직 키가 등록된 제공자가 없습니다. 채팅을 시작하려면 키를 추가하세요.';

  @override
  String get refreshModels => '모델 새로고침';

  @override
  String get regenerate => '다시 생성';

  @override
  String get replyInterrupted => '응답이 중단되었습니다';

  @override
  String get replyWaits => '응답이 사용자의 답변을 기다립니다.';

  @override
  String get resumeReply => '계속';

  @override
  String get sameAsChat => '채팅과 동일';

  @override
  String get searchModels => '모델 검색';

  @override
  String get searchProviders => '제공자 검색';

  @override
  String secondsFmt(String n) {
    return '$n초';
  }

  @override
  String get send => '보내기';

  @override
  String get systemPrompt => '시스템 프롬프트';

  @override
  String get thought => '생각';

  @override
  String thoughtForFmt(String time) {
    return '$time 동안 생각함';
  }

  @override
  String get titleModel => '제목용 모델';

  @override
  String tokensFmt(String n) {
    return '토큰 $n개';
  }

  @override
  String get tool => '도구';

  @override
  String toolCallsFmt(int n) {
    return '도구 호출 $n회';
  }

  @override
  String get toolHttpReqName => 'HTTP 요청';

  @override
  String get unsavedChanges => '나가기 전에 변경 사항을 저장할까요?';

  @override
  String get untitled => '제목 없음';

  @override
  String usableModelsFmt(int n, int m) {
    String _temp0 = intl.Intl.pluralLogic(
      m,
      locale: localeName,
      other: '제공자 $m개',
      one: '제공자 1개',
    );
    return '사용 가능 $n개 · $_temp0';
  }

  @override
  String get useTools => '도구 사용';

  @override
  String get useToolsTip => '아래에서 허용한 경우가 아니면 호출할 때마다 먼저 묻습니다';

  @override
  String get allowInsecure => '일반 HTTP 허용';

  @override
  String get allowInsecureTip =>
      '이 주소는 이 기기 외부에서 http://를 사용합니다. API 키가 암호화되지 않은 상태로 전송되어 네트워크 경로상의 누구나 읽을 수 있습니다. 신뢰할 수 있는 네트워크에서만 허용하세요.';

  @override
  String get configure => '설정';

  @override
  String get supportsThinking => 'Thinking 지원';

  @override
  String get thinkingEffort => 'Thinking 강도';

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
  String get mcpHeaders => 'Headers';

  @override
  String get mcpHeadersTip =>
      '선택 사항(예: Bearer <token>을 사용하는 Authorization). 이 기기에만 저장되고 백업되지 않으며 이 서버에만 전송됩니다.';

  @override
  String get mcpHeadersInvalid =>
      'Header 이름은 영문자, 숫자, 하이픈으로 구성되어야 하며 값도 입력해야 합니다.';

  @override
  String get mcpNeedsSignIn => '로그인 필요';

  @override
  String get mcpSigningIn => '브라우저에서 로그인을 완료하세요';

  @override
  String get mcpSignedIn => '로그인되었습니다. 이 페이지를 닫아도 됩니다.';

  @override
  String get mcpSignedInShort => '로그인됨';

  @override
  String get mcpSignInFailed => '로그인에 실패했습니다. 이 페이지를 닫고 다시 시도할 수 있습니다.';

  @override
  String get mcpInsecure => 'https 주소에만 headers를 전송하거나 로그인할 수 있습니다.';

  @override
  String get mcpAddHeader => 'Header 추가';

  @override
  String get mcpNotSignedIn => '로그인되지 않음';

  @override
  String get mcpSignInTip =>
      'OAuth를 사용하는 서버용입니다. 브라우저에서 로그인하면 token이 자동으로 갱신됩니다.';

  @override
  String get mcpConnecting => '연결 중…';

  @override
  String get skills => 'Skills';

  @override
  String get skillsTip =>
      '특정 작업을 위한 지침이며, 작업이 일치하면 모델이 읽습니다. 신뢰할 수 있는 출처에서만 설치하세요. 모델은 Skill의 지침을 따릅니다.';

  @override
  String get skillSourceInvalid =>
      'repository, 링크 또는 `npx skills add` 명령이 아닙니다';

  @override
  String get skillsNotFound => '해당 위치에서 Skill을 찾을 수 없습니다';

  @override
  String get skillsPick => '설치할 Skills';

  @override
  String skillsInstalledFmt(int n) {
    return '$n개 설치됨';
  }

  @override
  String get skillsUpToDate => '최신 상태';

  @override
  String skillsUpdatedFmt(int n) {
    return '$n개 업데이트됨';
  }

  @override
  String get skillsFromFolder => '폴더에서 설치';

  @override
  String get skillsFromZip => '.zip에서 설치';

  @override
  String skillsUpdateFailedFmt(int n) {
    return '$n개 source를 확인할 수 없습니다';
  }

  @override
  String get skillBuiltin => '내장';

  @override
  String keyFromEnvFmt(String name) {
    return '$name에서 가져온 키';
  }

  @override
  String keyFromEnvTipFmt(String name) {
    return '현재 사용 중인 키는 환경 변수 $name에 있습니다. 여기에 입력한 키가 이를 대체합니다.';
  }

  @override
  String get skillUpdateAvailable => '업데이트 사용 가능';

  @override
  String skillsUpdateAllFmt(int n) {
    return '모두 업데이트 ($n)';
  }

  @override
  String get askUser => '사용자에게 묻기';

  @override
  String get fieldRequired => '필수';

  @override
  String get fieldInvalid => '올바르지 않음';

  @override
  String get waitingForYou => '응답 대기 중';

  @override
  String get otherAnswer => '기타';

  @override
  String get otherAnswerHint => '직접 입력한 답변';

  @override
  String get commandRiskReadOnly => '읽기 전용';

  @override
  String get commandRiskUnknown => '분류되지 않음';

  @override
  String get commandRiskCaution => '시스템 변경';

  @override
  String get commandRiskDestructive => '높은 위험';

  @override
  String get permMode => '권한 모드';

  @override
  String get permModeAuto => '자동';

  @override
  String get permModeManual => '수동';

  @override
  String get permModeBypass => '모두 허용';

  @override
  String get permModeBypassOff => '이 서버에서 사용 중지됨';

  @override
  String get permTitle => '명령 권한';

  @override
  String get permDefaultMode => '새 작업의 기본 모드';

  @override
  String get permManualNote => '새 작업은 어떤 규칙에도 해당하지 않는 모든 단계에 대해 확인을 요청합니다.';

  @override
  String get permAutoNote =>
      '새 작업에서는 어떤 규칙에도 해당하지 않는 단계를 아래 자동 모드 규칙에 따라 모델이 판단합니다: 허용되면 실행하고, 차단되면 Agent에 이유를 알리며, 판단이 없으면 확인을 요청합니다.';

  @override
  String get permBypassNote =>
      '삭제, 재시작, 설정 변경을 포함한 모든 단계를 묻지 않고 실행합니다. 거부 및 확인 규칙은 계속 적용됩니다.';

  @override
  String get permDisableBypass => '모두 허용 끄기';

  @override
  String get permDisableBypassSub =>
      '작업을 모두 허용으로 실행할 수 없습니다. 이미 그 모드로 시작한 작업은 수동으로 처리합니다.';

  @override
  String get permDangerAsks =>
      '모두 허용 작업이 아니면 되돌릴 수 없는 명령(데이터 삭제, 파티션 등)은 서버 이름을 입력해야 실행됩니다.';

  @override
  String get permRules => '명령 규칙';

  @override
  String get permDeny => '거부';

  @override
  String get permAsk => '확인';

  @override
  String get permAllow => '허용';

  @override
  String get permRulesHint =>
      '한 줄에 하나씩. *는 임의의 텍스트입니다(예: systemctl status *, apt-get install *). 끝의 :*는 \" *\"와 같습니다. 연결된 명령은 부분마다 대조하며, 거부와 확인은 한 부분만 맞아도, 허용은 모든 부분이 맞을 때만 적용됩니다. 규칙은 작성된 문자열과 대조하므로(sh -c \'rm …\'은 rm *에 맞지 않음) 보안 경계가 아닙니다.';

  @override
  String get permAutoRules => '자동 모드 규칙';

  @override
  String get permAutoHint =>
      '모델이 판단에 쓰는 자연어 규칙입니다. 비워 두면 기본 규칙을 쓰고, \$defaults 줄을 쓰면 기본 규칙을 유지하며 추가합니다. 순서: 하드 거부 → 소프트 거부(허용 규칙이나 명시적 요청으로 해제) → 허용.';

  @override
  String get permEnvironment => '환경';

  @override
  String get permSoftDeny => '소프트 거부';

  @override
  String get permHardDeny => '하드 거부';

  @override
  String get permBuiltIn => '기본 규칙 사용';

  @override
  String permShowDefaults(int n) {
    return '기본 규칙 ($n개)';
  }

  @override
  String get discardUnsaved => '저장하지 않은 변경 사항을 버릴까요?';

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
