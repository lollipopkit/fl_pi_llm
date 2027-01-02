// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'llm_l10n.dart';

// ignore_for_file: type=lint

/// The translations for German (`de`).
class LlmLocalizationsDe extends LlmLocalizations {
  LlmLocalizationsDe([String locale = 'de']) : super(locale);

  @override
  String get addServer => 'Server hinzufügen';

  @override
  String get allow => 'Erlauben';

  @override
  String get allowAlways => 'Immer erlauben';

  @override
  String get allowedWithoutAsking => 'Ohne Nachfrage erlaubt';

  @override
  String allowToolFmt(String tool) {
    return '$tool erlauben?';
  }

  @override
  String get allProviders => 'Alle Anbieter';

  @override
  String alreadyExists(String path) {
    return '$path existiert bereits';
  }

  @override
  String get attachment => 'Anhang';

  @override
  String attachUnsupported(String name) {
    return '$name kann nicht angehängt werden: nur Bilder und Textdateien bis 512 KB';
  }

  @override
  String get back => 'Zurück';

  @override
  String get builtIn => 'Integriert';

  @override
  String get camera => 'Kamera';

  @override
  String charsFmt(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n Zeichen',
      one: '1 Zeichen',
    );
    return '$_temp0';
  }

  @override
  String get chatRead => 'Chat lesen';

  @override
  String get chatSearch => 'Chats durchsuchen';

  @override
  String get compacted => 'Frühere Nachrichten wurden zusammengefasst';

  @override
  String get compaction => 'Lange Chats komprimieren';

  @override
  String get compactionTip =>
      'Passt ein Chat nicht mehr in den Kontext des Modells, werden frühere Nachrichten für das Modell zusammengefasst. Du siehst weiterhin alle.';

  @override
  String connectedFmt(int n) {
    return 'Verbunden · $n Werkzeuge';
  }

  @override
  String get copied => 'Kopiert';

  @override
  String get customProvider => 'Eigener Anbieter';

  @override
  String get defaultModel => 'Standardmodell';

  @override
  String get deleteKey => 'Schlüssel löschen';

  @override
  String get deny => 'Ablehnen';

  @override
  String get discard => 'Verwerfen';

  @override
  String get disconnected => 'Getrennt';

  @override
  String get endpoint => 'Endpunkt';

  @override
  String get extraVars => 'Zusätzliche Variablen';

  @override
  String get extraVarsTip =>
      'Eine KEY=VALUE pro Zeile, für Anbieter, die mehr als einen Schlüssel brauchen (Azure-Ressource, Cloudflare-Konto).';

  @override
  String get favorite => 'Favoriten';

  @override
  String get history => 'Verlauf';

  @override
  String get historyToolTip =>
      'Andere Chats durchsuchen und lesen, ohne Rückfrage';

  @override
  String get httpToolTip => 'Webseiten und APIs abrufen';

  @override
  String get image => 'Bild';

  @override
  String invalidLinkFmt(Object uri) {
    return 'Unbekannter Link: $uri';
  }

  @override
  String get key => 'Schlüssel';

  @override
  String get mcpServers => 'MCP-Server';

  @override
  String get memory => 'Gedächtnis';

  @override
  String get memoryDelete => 'Erinnerung löschen';

  @override
  String get memoryEdit => 'Erinnerung bearbeiten';

  @override
  String get memoryMove => 'Erinnerung verschieben';

  @override
  String get memorySearch => 'Erinnerung durchsuchen';

  @override
  String get memoryToolTip =>
      'Dateien, die das Modell über Chats hinweg behält; es liest und schreibt sie ohne Rückfrage';

  @override
  String get memoryView => 'Erinnerung lesen';

  @override
  String get memoryWrite => 'Erinnerung speichern';

  @override
  String get message => 'Nachricht';

  @override
  String minutesSecondsFmt(int m, int s) {
    return '$m Min. $s s';
  }

  @override
  String get model => 'Modell';

  @override
  String modelsCountFmt(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n Modelle',
      one: '1 Modell',
    );
    return '$_temp0';
  }

  @override
  String get modelsListedTip =>
      'Optional: Die /models-Liste des Endpunkts wird abgerufen. Ergänze IDs, die dort fehlen.';

  @override
  String get modelsRequired =>
      'Diese API kann ihre Modelle nicht auflisten: Gib mindestens eine Modell-ID ein.';

  @override
  String moreFmt(int n) {
    return '$n weitere';
  }

  @override
  String get noProviderKey =>
      'Noch kein Anbieter hat einen Schlüssel. Füge einen hinzu, um zu chatten.';

  @override
  String get refreshModels => 'Modelle aktualisieren';

  @override
  String get regenerate => 'Neu generieren';

  @override
  String get replyInterrupted => 'Die Antwort wurde unterbrochen';

  @override
  String get replyWaits => 'Die Antwort wartet auf deine Entscheidung.';

  @override
  String get resumeReply => 'Fortsetzen';

  @override
  String get sameAsChat => 'Wie im Chat';

  @override
  String get searchModels => 'Modelle suchen';

  @override
  String get searchProviders => 'Anbieter suchen';

  @override
  String secondsFmt(String n) {
    return '$n s';
  }

  @override
  String get send => 'Senden';

  @override
  String get systemPrompt => 'Systemprompt';

  @override
  String get thought => 'Nachgedacht';

  @override
  String thoughtForFmt(String time) {
    return '$time nachgedacht';
  }

  @override
  String get titleModel => 'Modell für Titel';

  @override
  String tokensFmt(String n) {
    return '$n Tokens';
  }

  @override
  String get tool => 'Werkzeug';

  @override
  String toolCallsFmt(int n) {
    return '$n Tool-Aufrufe';
  }

  @override
  String get toolHttpReqName => 'HTTP-Anfrage';

  @override
  String get unsavedChanges => 'Änderungen vor dem Verlassen speichern?';

  @override
  String get untitled => 'Unbenannt';

  @override
  String usableModelsFmt(int n, int m) {
    return '$n nutzbar · $m Anbieter';
  }

  @override
  String get useTools => 'Werkzeuge verwenden';

  @override
  String get useToolsTip =>
      'Jeder Aufruf fragt zuerst, außer er ist unten erlaubt';

  @override
  String get allowInsecure => 'Unverschlüsseltes HTTP erlauben';

  @override
  String get allowInsecureTip =>
      'Diese Adresse ist http:// außerhalb dieses Geräts: Der API-Schlüssel wird unverschlüsselt gesendet und ist für jeden auf dem Netzwerkpfad lesbar. Nur in einem vertrauenswürdigen Netzwerk erlauben.';

  @override
  String get configure => 'Einrichten';

  @override
  String get supportsThinking => 'Denkfähig';

  @override
  String get thinkingEffort => 'Denkaufwand';

  @override
  String get providerHeaders => 'Benutzerdefinierte Header';

  @override
  String get providerHeadersInvalid =>
      'Ein Header braucht einen gültigen Namen und Wert, und kein Name darf doppelt vorkommen.';

  @override
  String get providerHeadersInsecure =>
      'Header werden bei einer unverschlüsselten http-Adresse abgelehnt, sofern unverschlüsseltes HTTP oben nicht erlaubt ist.';

  @override
  String get providerAddHeader => 'Header hinzufügen';

  @override
  String get mcpHeaders => 'Header';

  @override
  String get mcpHeadersTip =>
      'Optional, z. B. Authorization mit Bearer <token>. Nur auf diesem Gerät gespeichert, nie gesichert und nur an diesen Server gesendet.';

  @override
  String get mcpHeadersInvalid =>
      'Ein Header braucht einen Namen aus Buchstaben, Ziffern und Bindestrichen sowie einen Wert.';

  @override
  String get mcpNeedsSignIn => 'Anmeldung erforderlich';

  @override
  String get mcpSigningIn => 'Anmeldung im Browser abschließen';

  @override
  String get mcpSignedIn => 'Angemeldet. Diese Seite kann geschlossen werden.';

  @override
  String get mcpSignedInShort => 'Angemeldet';

  @override
  String get mcpSignInFailed =>
      'Anmeldung fehlgeschlagen. Seite schließen und erneut versuchen.';

  @override
  String get mcpInsecure =>
      'Nur an eine https-Adresse können Header gesendet oder kann sich angemeldet werden.';

  @override
  String get mcpAddHeader => 'Header hinzufügen';

  @override
  String get mcpNotSignedIn => 'Nicht angemeldet';

  @override
  String get mcpSignInTip =>
      'Für einen Server mit OAuth. Die Anmeldung erfolgt im Browser, das Token wird automatisch erneuert.';

  @override
  String get mcpConnecting => 'Verbinde…';

  @override
  String get skills => 'Skills';

  @override
  String get skillsTip =>
      'Anleitungen für bestimmte Aufgaben, die das Modell liest, wenn eine Aufgabe passt. Nur aus vertrauenswürdigen Quellen installieren: Das Modell folgt dem, was ein Skill sagt.';

  @override
  String get skillSourceInvalid =>
      'Kein Repository, Link oder `npx skills add`-Befehl';

  @override
  String get skillsNotFound => 'Dort wurden keine Skills gefunden';

  @override
  String get skillsPick => 'Zu installierende Skills';

  @override
  String skillsInstalledFmt(int n) {
    return '$n installiert';
  }

  @override
  String get skillsUpToDate => 'Aktuell';

  @override
  String skillsUpdatedFmt(int n) {
    return '$n aktualisiert';
  }

  @override
  String get skillsFromFolder => 'Aus einem Ordner installieren';

  @override
  String get skillsFromZip => 'Aus einer .zip installieren';

  @override
  String skillsUpdateFailedFmt(int n) {
    return '$n Quellen konnten nicht geprüft werden';
  }

  @override
  String get skillBuiltin => 'Integriert';

  @override
  String keyFromEnvFmt(String name) {
    return 'Schlüssel aus $name';
  }

  @override
  String keyFromEnvTipFmt(String name) {
    return 'Verwendet wird der Schlüssel aus der Umgebungsvariable $name. Ein hier eingegebener Schlüssel hat Vorrang.';
  }

  @override
  String get skillUpdateAvailable => 'Update verfügbar';

  @override
  String skillsUpdateAllFmt(int n) {
    return 'Alle aktualisieren ($n)';
  }

  @override
  String get askUser => 'Dich fragen';

  @override
  String get fieldRequired => 'Erforderlich';

  @override
  String get fieldInvalid => 'Ungültig';

  @override
  String get waitingForYou => 'Wartet auf dich';

  @override
  String get otherAnswer => 'Andere';

  @override
  String get otherAnswerHint => 'Eigene Antwort';

  @override
  String get commandRiskReadOnly => 'Nur lesend';

  @override
  String get commandRiskUnknown => 'Nicht eingestuft';

  @override
  String get commandRiskCaution => 'Verändert das System';

  @override
  String get commandRiskDestructive => 'Hohes Risiko';

  @override
  String get permMode => 'Berechtigungsmodus';

  @override
  String get permModeAuto => 'Automatisch';

  @override
  String get permModeManual => 'Manuell';

  @override
  String get permModeBypass => 'Alles erlauben';

  @override
  String get permModeBypassOff => 'Auf diesem Server deaktiviert';

  @override
  String get permTitle => 'Befehlsberechtigungen';

  @override
  String get permDefaultMode => 'Standardmodus für neue Aufgaben';

  @override
  String get permManualNote =>
      'Neue Aufgaben fragen bei jedem Schritt nach, den keine Regel abdeckt.';

  @override
  String get permAutoNote =>
      'Bei neuen Aufgaben beurteilt das Modell jeden Schritt, den keine Regel abdeckt, anhand der Regeln für den automatischen Modus unten: Erlaubtes läuft, Blockiertes wird dem Agent begründet; ohne Urteil wirst du gefragt.';

  @override
  String get permBypassNote =>
      'Jeder Schritt läuft ohne Nachfrage, auch Löschen, Neustarts und Konfigurationsänderungen. Verweigern- und Fragen-Regeln gelten weiter.';

  @override
  String get permDisableBypass => '„Alles erlauben“ abschalten';

  @override
  String get permDisableBypassSub =>
      'Keine Aufgabe läuft mit „Alles erlauben“; eine so gestartete fragt wie im manuellen Modus.';

  @override
  String get permDangerAsks =>
      'Außer in Aufgaben mit „Alles erlauben“ verlangt ein Befehl, der sich nicht rückgängig machen lässt (Daten löschen, Partitionen), dass du den Servernamen eingibst.';

  @override
  String get permRules => 'Befehlsregeln';

  @override
  String get permDeny => 'Verbieten';

  @override
  String get permAsk => 'Fragen';

  @override
  String get permAllow => 'Erlauben';

  @override
  String get permRulesHint =>
      'Eine pro Zeile. * steht für beliebigen Text, z. B. systemctl status * oder apt-get install *; ein abschließendes :* entspricht „ *“. Verkettete Befehle werden teilweise geprüft: Verbieten und Fragen greifen, wenn ein Teil passt, Erlauben nur, wenn jeder Teil abgedeckt ist. Regeln passen auf den geschriebenen Befehl (sh -c \'rm …\' passt nicht auf rm *) und sind keine Sicherheitsgrenze.';

  @override
  String get permAutoRules => 'Regeln des automatischen Modus';

  @override
  String get permAutoHint =>
      'Regeln in Klartext, nach denen das Modell urteilt. Leer nutzt die eingebaute Liste; eine Zeile \$defaults behält sie und ergänzt Ihre. Reihenfolge: hartes Verbot, dann weiches Verbot (eine Erlaubnisregel oder Ihre ausdrückliche Bitte hebt es auf), dann Erlauben.';

  @override
  String get permEnvironment => 'Umgebung';

  @override
  String get permSoftDeny => 'Weiches Verbot';

  @override
  String get permHardDeny => 'Hartes Verbot';

  @override
  String get permBuiltIn => 'Eingebaute Regeln';

  @override
  String permShowDefaults(int n) {
    return 'Eingebaute Regeln ($n)';
  }

  @override
  String get discardUnsaved => 'Ungespeicherte Änderungen verwerfen?';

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
  String get voiceInput => 'Spracheingabe';

  @override
  String get voiceModels => 'Sprachmodelle';

  @override
  String get voiceMirror => 'Modell-Mirror';

  @override
  String get voicePermissionDenied => 'Mikrofonberechtigung verweigert';

  @override
  String get voiceInstalled => 'Installiert';
}
