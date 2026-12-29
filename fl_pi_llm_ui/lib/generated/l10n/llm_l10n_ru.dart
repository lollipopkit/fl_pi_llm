// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'llm_l10n.dart';

// ignore_for_file: type=lint

/// The translations for Russian (`ru`).
class LlmLocalizationsRu extends LlmLocalizations {
  LlmLocalizationsRu([String locale = 'ru']) : super(locale);

  @override
  String get addServer => 'Добавить сервер';

  @override
  String get allow => 'Разрешить';

  @override
  String get allowAlways => 'Всегда разрешать';

  @override
  String get allowedWithoutAsking => 'Разрешены без запроса';

  @override
  String allowToolFmt(String tool) {
    return 'Разрешить $tool?';
  }

  @override
  String get allProviders => 'Все провайдеры';

  @override
  String alreadyExists(String path) {
    return '$path уже существует';
  }

  @override
  String get attachment => 'Вложение';

  @override
  String attachUnsupported(String name) {
    return 'Не удалось прикрепить $name: только изображения и текстовые файлы до 512 КБ';
  }

  @override
  String get back => 'Назад';

  @override
  String get builtIn => 'Встроенные';

  @override
  String get camera => 'Камера';

  @override
  String charsFmt(int n) {
    return 'Символов: $n';
  }

  @override
  String get chatRead => 'Прочитать чат';

  @override
  String get chatSearch => 'Поиск по чатам';

  @override
  String get compacted => 'Ранние сообщения были сжаты в резюме';

  @override
  String get compaction => 'Сжимать длинные чаты';

  @override
  String get compactionTip =>
      'Когда чат перестаёт помещаться в контекст модели, ранние сообщения пересказываются для модели. Вы по-прежнему видите их все.';

  @override
  String connectedFmt(int n) {
    return 'Подключён · инструментов: $n';
  }

  @override
  String get copied => 'Скопировано';

  @override
  String get customProvider => 'Свой провайдер';

  @override
  String get defaultModel => 'Модель по умолчанию';

  @override
  String get deleteKey => 'Удалить ключ';

  @override
  String get deny => 'Запретить';

  @override
  String get discard => 'Отменить изменения';

  @override
  String get disconnected => 'Отключён';

  @override
  String get endpoint => 'Эндпоинт';

  @override
  String get extraVars => 'Дополнительные переменные';

  @override
  String get extraVarsTip =>
      'По одной KEY=VALUE в строке — для провайдеров, которым нужно больше, чем ключ (ресурс Azure, аккаунт Cloudflare).';

  @override
  String get favorite => 'Избранное';

  @override
  String get history => 'История';

  @override
  String get historyToolTip => 'Искать и читать другие чаты без запроса';

  @override
  String get httpToolTip => 'Загружать веб-страницы и API';

  @override
  String get image => 'Изображение';

  @override
  String invalidLinkFmt(Object uri) {
    return 'Неизвестная ссылка: $uri';
  }

  @override
  String get key => 'Ключ';

  @override
  String get mcpServers => 'Серверы MCP';

  @override
  String get memory => 'Память';

  @override
  String get memoryDelete => 'Удалить из памяти';

  @override
  String get memoryEdit => 'Изменить память';

  @override
  String get memoryMove => 'Переместить в памяти';

  @override
  String get memorySearch => 'Поиск в памяти';

  @override
  String get memoryToolTip =>
      'Файлы, которые модель хранит между чатами; читает и пишет их без запроса';

  @override
  String get memoryView => 'Прочитать память';

  @override
  String get memoryWrite => 'Сохранить в память';

  @override
  String get message => 'Сообщение';

  @override
  String minutesSecondsFmt(int m, int s) {
    return '$m мин $s с';
  }

  @override
  String get model => 'Модель';

  @override
  String modelsCountFmt(int n) {
    return 'Моделей: $n';
  }

  @override
  String get modelsListedTip =>
      'Необязательно: список /models эндпоинта загружается автоматически. Добавьте ID, которых в нём нет.';

  @override
  String get modelsRequired =>
      'Этот API не умеет перечислять модели: укажите хотя бы один ID модели.';

  @override
  String moreFmt(int n) {
    return 'Ещё $n';
  }

  @override
  String get noProviderKey =>
      'Ни у одного провайдера пока нет ключа. Добавьте ключ, чтобы начать чат.';

  @override
  String get refreshModels => 'Обновить модели';

  @override
  String get regenerate => 'Сгенерировать заново';

  @override
  String get replyInterrupted => 'Ответ был прерван';

  @override
  String get replyWaits => 'Ответ ждёт вашего решения.';

  @override
  String get resumeReply => 'Продолжить';

  @override
  String get sameAsChat => 'Как в чате';

  @override
  String get searchModels => 'Поиск моделей';

  @override
  String get searchProviders => 'Поиск провайдеров';

  @override
  String secondsFmt(String n) {
    return '$n с';
  }

  @override
  String get send => 'Отправить';

  @override
  String get systemPrompt => 'Системный промпт';

  @override
  String get thought => 'Размышления';

  @override
  String thoughtForFmt(String time) {
    return 'Размышлял $time';
  }

  @override
  String get titleModel => 'Модель для заголовков';

  @override
  String tokensFmt(String n) {
    return 'Токенов: $n';
  }

  @override
  String get tool => 'Инструмент';

  @override
  String toolCallsFmt(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n вызовов инструментов',
      few: '$n вызова инструментов',
      one: '$n вызов инструмента',
    );
    return '$_temp0';
  }

  @override
  String get toolHttpReqName => 'HTTP-запрос';

  @override
  String get unsavedChanges => 'Сохранить изменения перед выходом?';

  @override
  String get untitled => 'Без названия';

  @override
  String usableModelsFmt(int n, int m) {
    return 'Доступно: $n · провайдеров: $m';
  }

  @override
  String get useTools => 'Использовать инструменты';

  @override
  String get useToolsTip =>
      'Каждый вызов сначала спрашивает, если он не разрешён ниже';

  @override
  String get allowInsecure => 'Разрешить незашифрованный HTTP';

  @override
  String get allowInsecureTip =>
      'Этот адрес — http:// вне этого устройства: ключ API передаётся без шифрования и доступен любому на сетевом пути. Разрешайте только в доверенной сети.';

  @override
  String get configure => 'Настроить';

  @override
  String get supportsThinking => 'Поддерживает рассуждения';

  @override
  String get thinkingEffort => 'Глубина рассуждений';

  @override
  String get providerHeaders => 'Пользовательские заголовки';

  @override
  String get providerHeadersInvalid =>
      'Заголовку нужны корректные имя и значение, имена не должны повторяться.';

  @override
  String get providerHeadersInsecure =>
      'Заголовки отклоняются для незашифрованного http-адреса, если выше не разрешён обычный HTTP.';

  @override
  String get providerAddHeader => 'Добавить заголовок';

  @override
  String get mcpHeaders => 'Заголовки';

  @override
  String get mcpHeadersTip =>
      'Необязательно, например Authorization со значением Bearer <token>. Хранятся только на этом устройстве, не попадают в резервные копии и отправляются только этому серверу.';

  @override
  String get mcpHeadersInvalid =>
      'Заголовку нужны имя из букв, цифр и дефисов и значение.';

  @override
  String get mcpNeedsSignIn => 'Требуется вход';

  @override
  String get mcpSigningIn => 'Завершите вход в браузере';

  @override
  String get mcpSignedIn => 'Вход выполнен. Эту страницу можно закрыть.';

  @override
  String get mcpSignedInShort => 'Вход выполнен';

  @override
  String get mcpSignInFailed =>
      'Не удалось войти. Закройте страницу и попробуйте снова.';

  @override
  String get mcpInsecure =>
      'Заголовки и вход доступны только для адреса https.';

  @override
  String get mcpAddHeader => 'Добавить заголовок';

  @override
  String get mcpNotSignedIn => 'Вход не выполнен';

  @override
  String get mcpSignInTip =>
      'Для сервера с OAuth. Вход выполняется в браузере, токен обновляется автоматически.';

  @override
  String get mcpConnecting => 'Подключение…';

  @override
  String get skills => 'Skills';

  @override
  String get skillsTip =>
      'Инструкции для определённых задач: модель читает их, когда задача подходит. Устанавливайте только из надёжных источников: модель следует тому, что написано в skill.';

  @override
  String get skillSourceInvalid =>
      'Это не репозиторий, ссылка или команда `npx skills add`';

  @override
  String get skillsNotFound => 'Там не найдено skills';

  @override
  String get skillsPick => 'Какие skills установить';

  @override
  String skillsInstalledFmt(int n) {
    return 'Установлено: $n';
  }

  @override
  String get skillsUpToDate => 'Всё актуально';

  @override
  String skillsUpdatedFmt(int n) {
    return 'Обновлено: $n';
  }

  @override
  String get skillsFromFolder => 'Установить из папки';

  @override
  String get skillsFromZip => 'Установить из .zip';

  @override
  String skillsUpdateFailedFmt(int n) {
    return 'Не удалось проверить источники: $n';
  }

  @override
  String get skillBuiltin => 'Встроенный';

  @override
  String keyFromEnvFmt(String name) {
    return 'Ключ из $name';
  }

  @override
  String keyFromEnvTipFmt(String name) {
    return 'Сейчас используется ключ из переменной окружения $name. Ключ, введённый здесь, имеет приоритет.';
  }

  @override
  String get skillUpdateAvailable => 'Есть обновление';

  @override
  String skillsUpdateAllFmt(int n) {
    return 'Обновить все ($n)';
  }

  @override
  String get askUser => 'Спросить вас';

  @override
  String get fieldRequired => 'Обязательно';

  @override
  String get fieldInvalid => 'Неверный формат';

  @override
  String get waitingForYou => 'Ждёт вас';

  @override
  String get otherAnswer => 'Другое';

  @override
  String get otherAnswerHint => 'Свой ответ';

  @override
  String get commandRiskReadOnly => 'Только чтение';

  @override
  String get commandRiskUnknown => 'Не определено';

  @override
  String get commandRiskCaution => 'Изменяет систему';

  @override
  String get commandRiskDestructive => 'Высокий риск';

  @override
  String get permMode => 'Режим разрешений';

  @override
  String get permModeAuto => 'Авто';

  @override
  String get permModeManual => 'Вручную';

  @override
  String get permModeBypass => 'Разрешить всё';

  @override
  String get permModeBypassOff => 'Отключено на этом сервере';

  @override
  String get permTitle => 'Разрешения команд';

  @override
  String get permDefaultMode => 'Режим новых задач по умолчанию';

  @override
  String get permManualNote =>
      'Новые задачи спрашивают о каждом шаге, который не покрыт правилами.';

  @override
  String get permAutoNote =>
      'В новых задачах каждый шаг, не покрытый правилами, оценивает модель по правилам автоматического режима ниже: разрешённое выполняется, о заблокированном агенту сообщается причина; без вердикта спрашивают вас.';

  @override
  String get permBypassNote =>
      'Все шаги выполняются без вопросов, включая удаление, перезапуск и изменение конфигурации. Правила запрета и вопроса продолжают действовать.';

  @override
  String get permDisableBypass => 'Отключить «Разрешить всё»';

  @override
  String get permDisableBypassSub =>
      'Задачи не могут работать в «Разрешить всё»; запущенная так задача спрашивает, как в ручном режиме.';

  @override
  String get permDangerAsks =>
      'Кроме задач с «Разрешить всё», необратимая команда (удаление данных, разделы) требует ввести имя сервера.';

  @override
  String get permRules => 'Правила команд';

  @override
  String get permDeny => 'Запретить';

  @override
  String get permAsk => 'Спрашивать';

  @override
  String get permAllow => 'Разрешить';

  @override
  String get permRulesHint =>
      'По одному в строке. * — любой текст, например systemctl status * или apt-get install *; :* в конце равносильно « *». Составная команда проверяется по частям: запрет и запрос действуют, если совпала любая часть, разрешение — только если покрыта каждая. Правила сравнивают написанный текст (sh -c \'rm …\' не совпадает с rm *) и не являются границей безопасности.';

  @override
  String get permAutoRules => 'Правила автоматического режима';

  @override
  String get permAutoHint =>
      'Правила на обычном языке, по которым судит модель. Пусто — встроенный список; строка \$defaults сохраняет его и добавляет ваши. Порядок: жёсткий запрет, затем мягкий (снимается правилом разрешения или вашей явной просьбой), затем разрешение.';

  @override
  String get permEnvironment => 'Окружение';

  @override
  String get permSoftDeny => 'Мягкий запрет';

  @override
  String get permHardDeny => 'Жёсткий запрет';

  @override
  String get permBuiltIn => 'Встроенные правила';

  @override
  String permShowDefaults(int n) {
    return 'Встроенные правила ($n)';
  }

  @override
  String get discardUnsaved => 'Отменить несохранённые изменения?';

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

  @override
  String get voiceInput => 'Голосовой ввод';

  @override
  String get voiceModels => 'Голосовые модели';

  @override
  String get voiceMirror => 'Зеркало моделей';

  @override
  String get voicePermissionDenied => 'Доступ к микрофону запрещён';

  @override
  String get voiceInstalled => 'Установлено';
}
