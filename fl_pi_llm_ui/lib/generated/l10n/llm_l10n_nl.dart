// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'llm_l10n.dart';

// ignore_for_file: type=lint

/// The translations for Dutch Flemish (`nl`).
class LlmLocalizationsNl extends LlmLocalizations {
  LlmLocalizationsNl([String locale = 'nl']) : super(locale);

  @override
  String get addServer => 'Server toevoegen';

  @override
  String get allow => 'Toestaan';

  @override
  String get allowAlways => 'Altijd toestaan';

  @override
  String get allowedWithoutAsking => 'Toegestaan zonder te vragen';

  @override
  String allowToolFmt(String tool) {
    return '$tool toestaan?';
  }

  @override
  String get allProviders => 'Alle providers';

  @override
  String alreadyExists(String path) {
    return '$path bestaat al';
  }

  @override
  String get attachment => 'Bijlage';

  @override
  String attachUnsupported(String name) {
    return 'Kan $name niet bijvoegen: alleen afbeeldingen en tekstbestanden tot 512 KB';
  }

  @override
  String get back => 'Terug';

  @override
  String get builtIn => 'Ingebouwd';

  @override
  String get camera => 'Camera';

  @override
  String charsFmt(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n tekens',
      one: '1 teken',
    );
    return '$_temp0';
  }

  @override
  String get chatRead => 'Chat lezen';

  @override
  String get chatSearch => 'Chats doorzoeken';

  @override
  String get compacted => 'Eerdere berichten zijn samengevat';

  @override
  String get compaction => 'Lange chats comprimeren';

  @override
  String get compactionTip =>
      'Past een chat niet meer in de context van het model, dan worden eerdere berichten voor het model samengevat. Jij ziet ze nog allemaal.';

  @override
  String connectedFmt(int n) {
    return 'Verbonden · $n tools';
  }

  @override
  String get copied => 'Gekopieerd';

  @override
  String get customProvider => 'Aangepaste provider';

  @override
  String get defaultModel => 'Standaardmodel';

  @override
  String get deleteKey => 'Sleutel verwijderen';

  @override
  String get deny => 'Weigeren';

  @override
  String get discard => 'Verwerpen';

  @override
  String get disconnected => 'Niet verbonden';

  @override
  String get endpoint => 'Endpoint';

  @override
  String get extraVars => 'Extra variabelen';

  @override
  String get extraVarsTip =>
      'Eén KEY=VALUE per regel, voor providers die meer dan een sleutel nodig hebben (Azure-resource, Cloudflare-account).';

  @override
  String get favorite => 'Favorieten';

  @override
  String get history => 'Geschiedenis';

  @override
  String get historyToolTip =>
      'Je andere chats doorzoeken en lezen, zonder te vragen';

  @override
  String get httpToolTip => 'Webpagina\'s en API\'s ophalen';

  @override
  String get image => 'Afbeelding';

  @override
  String invalidLinkFmt(Object uri) {
    return 'Onbekende link: $uri';
  }

  @override
  String get key => 'Sleutel';

  @override
  String get mcpServers => 'MCP-servers';

  @override
  String get memory => 'Geheugen';

  @override
  String get memoryDelete => 'Geheugen verwijderen';

  @override
  String get memoryEdit => 'Geheugen bewerken';

  @override
  String get memoryMove => 'Geheugen verplaatsen';

  @override
  String get memorySearch => 'Geheugen doorzoeken';

  @override
  String get memoryToolTip =>
      'Bestanden die het model tussen chats bewaart; het leest en schrijft ze zonder te vragen';

  @override
  String get memoryView => 'Geheugen lezen';

  @override
  String get memoryWrite => 'Geheugen opslaan';

  @override
  String get message => 'Bericht';

  @override
  String minutesSecondsFmt(int m, int s) {
    return '$m min $s s';
  }

  @override
  String get model => 'Model';

  @override
  String modelsCountFmt(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n modellen',
      one: '1 model',
    );
    return '$_temp0';
  }

  @override
  String get modelsListedTip =>
      'Optioneel: de /models-lijst van het endpoint wordt opgehaald. Voeg id’s toe die er niet in staan.';

  @override
  String get modelsRequired =>
      'Deze API kan zijn modellen niet opsommen: vul minstens één model-id in.';

  @override
  String moreFmt(int n) {
    return '$n meer';
  }

  @override
  String get noProviderKey =>
      'Nog geen enkele provider heeft een sleutel. Voeg er een toe om te chatten.';

  @override
  String get refreshModels => 'Modellen vernieuwen';

  @override
  String get regenerate => 'Opnieuw genereren';

  @override
  String get replyInterrupted => 'Het antwoord is onderbroken';

  @override
  String get replyWaits => 'Het antwoord wacht op je beslissing.';

  @override
  String get resumeReply => 'Doorgaan';

  @override
  String get sameAsChat => 'Zelfde als de chat';

  @override
  String get searchModels => 'Modellen zoeken';

  @override
  String get searchProviders => 'Providers zoeken';

  @override
  String secondsFmt(String n) {
    return '$n s';
  }

  @override
  String get send => 'Verzenden';

  @override
  String get systemPrompt => 'Systeemprompt';

  @override
  String get thought => 'Nagedacht';

  @override
  String thoughtForFmt(String time) {
    return '$time nagedacht';
  }

  @override
  String get titleModel => 'Model voor titels';

  @override
  String tokensFmt(String n) {
    return '$n tokens';
  }

  @override
  String get tool => 'Tool';

  @override
  String toolCallsFmt(int n) {
    return '$n toolaanroepen';
  }

  @override
  String get toolHttpReqName => 'HTTP-verzoek';

  @override
  String get unsavedChanges => 'Wijzigingen opslaan voor het verlaten?';

  @override
  String get untitled => 'Naamloos';

  @override
  String usableModelsFmt(int n, int m) {
    return '$n bruikbaar · $m providers';
  }

  @override
  String get useTools => 'Tools gebruiken';

  @override
  String get useToolsTip =>
      'Elke aanroep vraagt eerst, tenzij hieronder toegestaan';

  @override
  String get allowInsecure => 'Onversleuteld HTTP toestaan';

  @override
  String get allowInsecureTip =>
      'Dit adres is http:// buiten dit apparaat: de API-sleutel wordt onversleuteld verzonden en is leesbaar voor iedereen op het netwerkpad. Sta dit alleen toe op een vertrouwd netwerk.';

  @override
  String get configure => 'Instellen';

  @override
  String get supportsThinking => 'Ondersteunt denken';

  @override
  String get thinkingEffort => 'Denkinspanning';

  @override
  String get providerHeaders => 'Aangepaste headers';

  @override
  String get providerHeadersInvalid =>
      'Een header heeft een geldige naam en waarde nodig, en geen enkele naam mag worden herhaald.';

  @override
  String get providerHeadersInsecure =>
      'Headers worden geweigerd op een onversleuteld http-adres tenzij onversleuteld HTTP hierboven is toegestaan.';

  @override
  String get providerAddHeader => 'Header toevoegen';

  @override
  String get mcpHeaders => 'Headers';

  @override
  String get mcpHeadersTip =>
      'Optioneel, zoals Authorization met Bearer <token>. Alleen op dit apparaat bewaard, nooit geback-upt en alleen naar deze server verstuurd.';

  @override
  String get mcpHeadersInvalid =>
      'Een header heeft een naam van letters, cijfers en streepjes nodig, en een waarde.';

  @override
  String get mcpNeedsSignIn => 'Aanmelden vereist';

  @override
  String get mcpSigningIn => 'Rond het aanmelden af in de browser';

  @override
  String get mcpSignedIn => 'Aangemeld. Je kunt deze pagina sluiten.';

  @override
  String get mcpSignedInShort => 'Aangemeld';

  @override
  String get mcpSignInFailed =>
      'Aanmelden mislukt. Sluit deze pagina en probeer het opnieuw.';

  @override
  String get mcpInsecure =>
      'Alleen naar een https-adres kunnen headers worden gestuurd of kan worden aangemeld.';

  @override
  String get mcpAddHeader => 'Header toevoegen';

  @override
  String get mcpNotSignedIn => 'Niet aangemeld';

  @override
  String get mcpSignInTip =>
      'Voor een server die OAuth gebruikt. Je meldt je aan in de browser en het token wordt vanzelf vernieuwd.';

  @override
  String get mcpConnecting => 'Verbinden…';

  @override
  String get skills => 'Skills';

  @override
  String get skillsTip =>
      'Instructies voor bepaalde taken, die het model leest als een taak erbij past. Installeer alleen uit bronnen die je vertrouwt: het model volgt wat een skill zegt.';

  @override
  String get skillSourceInvalid =>
      'Geen repository, link of `npx skills add`-opdracht';

  @override
  String get skillsNotFound => 'Daar zijn geen skills gevonden';

  @override
  String get skillsPick => 'Te installeren skills';

  @override
  String skillsInstalledFmt(int n) {
    return '$n geïnstalleerd';
  }

  @override
  String get skillsUpToDate => 'Actueel';

  @override
  String skillsUpdatedFmt(int n) {
    return '$n bijgewerkt';
  }

  @override
  String get skillsFromFolder => 'Installeren uit een map';

  @override
  String get skillsFromZip => 'Installeren uit een .zip';

  @override
  String skillsUpdateFailedFmt(int n) {
    return '$n bronnen konden niet worden gecontroleerd';
  }

  @override
  String get skillBuiltin => 'Ingebouwd';

  @override
  String keyFromEnvFmt(String name) {
    return 'Sleutel uit $name';
  }

  @override
  String keyFromEnvTipFmt(String name) {
    return 'De sleutel komt uit de omgevingsvariabele $name. Een hier ingevoerde sleutel gaat voor.';
  }

  @override
  String get skillUpdateAvailable => 'Update beschikbaar';

  @override
  String skillsUpdateAllFmt(int n) {
    return 'Alles bijwerken ($n)';
  }

  @override
  String get askUser => 'Jou vragen';

  @override
  String get fieldRequired => 'Verplicht';

  @override
  String get fieldInvalid => 'Ongeldig';

  @override
  String get waitingForYou => 'Wacht op jou';

  @override
  String get otherAnswer => 'Anders';

  @override
  String get otherAnswerHint => 'Je eigen antwoord';

  @override
  String get commandRiskReadOnly => 'Alleen lezen';

  @override
  String get commandRiskUnknown => 'Niet ingedeeld';

  @override
  String get commandRiskCaution => 'Wijzigt het systeem';

  @override
  String get commandRiskDestructive => 'Hoog risico';

  @override
  String get permMode => 'Machtigingsmodus';

  @override
  String get permModeAuto => 'Automatisch';

  @override
  String get permModeManual => 'Handmatig';

  @override
  String get permModeBypass => 'Alles toestaan';

  @override
  String get permModeBypassOff => 'Uitgeschakeld op deze server';

  @override
  String get permTitle => 'Opdrachtmachtigingen';

  @override
  String get permDefaultMode => 'Standaardmodus voor nieuwe taken';

  @override
  String get permManualNote =>
      'Nieuwe taken vragen bij elke stap die geen regel dekt.';

  @override
  String get permAutoNote =>
      'Bij nieuwe taken beoordeelt het model elke stap die geen regel dekt aan de hand van de regels voor de automatische modus hieronder: toegestaan wordt uitgevoerd, geblokkeerd krijgt de agent de reden; zonder oordeel wordt het jou gevraagd.';

  @override
  String get permBypassNote =>
      'Elke stap wordt zonder vragen uitgevoerd, ook verwijderen, herstarten en configuratiewijzigingen. Weiger- en vraagregels blijven gelden.';

  @override
  String get permDisableBypass => 'Alles toestaan uitschakelen';

  @override
  String get permDisableBypassSub =>
      'Geen taak draait met Alles toestaan; een taak die zo is gestart vraagt zoals handmatig.';

  @override
  String get permDangerAsks =>
      'Behalve in taken die alles toestaan, vraagt een onomkeerbare opdracht (gegevens wissen, partities) om de servernaam te typen.';

  @override
  String get permRules => 'Opdrachtregels';

  @override
  String get permDeny => 'Weigeren';

  @override
  String get permAsk => 'Vragen';

  @override
  String get permAllow => 'Toestaan';

  @override
  String get permRulesHint =>
      'Eén per regel. * is willekeurige tekst, zoals systemctl status * of apt-get install *; een :* aan het eind is gelijk aan ‘ *’. Een gekoppelde opdracht wordt per deel gecontroleerd: weigeren en vragen gelden als één deel past, toestaan alleen als elk deel gedekt is. Regels passen op de geschreven tekst (sh -c \'rm …\' past niet op rm *); ze zijn geen beveiligingsgrens.';

  @override
  String get permAutoRules => 'Regels voor de automatische modus';

  @override
  String get permAutoHint =>
      'Regels in gewone taal waarop het model oordeelt. Leeg gebruikt de ingebouwde lijst; een regel \$defaults houdt die en voegt de jouwe toe. Volgorde: harde weigering, dan zachte weigering (op te heffen door een toestaanregel of je eigen expliciete verzoek), dan toestaan.';

  @override
  String get permEnvironment => 'Omgeving';

  @override
  String get permSoftDeny => 'Zachte weigering';

  @override
  String get permHardDeny => 'Harde weigering';

  @override
  String get permBuiltIn => 'Ingebouwde regels';

  @override
  String permShowDefaults(int n) {
    return 'Ingebouwde regels ($n)';
  }

  @override
  String get discardUnsaved => 'Niet-opgeslagen wijzigingen verwerpen?';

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
  String get voiceInput => 'Spraakinvoer';

  @override
  String get voiceModels => 'Spraakmodellen';

  @override
  String get voiceMirror => 'Modelmirror';

  @override
  String get voicePermissionDenied => 'Microfoonmachtiging geweigerd';

  @override
  String get voiceInstalled => 'Geïnstalleerd';
}
