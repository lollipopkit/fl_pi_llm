// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'llm_l10n.dart';

// ignore_for_file: type=lint

/// The translations for Portuguese (`pt`).
class LlmLocalizationsPt extends LlmLocalizations {
  LlmLocalizationsPt([String locale = 'pt']) : super(locale);

  @override
  String get addServer => 'Adicionar servidor';

  @override
  String get allow => 'Permitir';

  @override
  String get allowAlways => 'Sempre permitir';

  @override
  String get allowedWithoutAsking => 'Permitidas sem perguntar';

  @override
  String allowToolFmt(String tool) {
    return 'Permitir $tool?';
  }

  @override
  String get allProviders => 'Todos os provedores';

  @override
  String alreadyExists(String path) {
    return '$path já existe';
  }

  @override
  String get attachment => 'Anexo';

  @override
  String attachUnsupported(String name) {
    return 'Não é possível anexar $name: apenas imagens e arquivos de texto até 512 KB';
  }

  @override
  String get back => 'Voltar';

  @override
  String get builtIn => 'Integradas';

  @override
  String get camera => 'Câmera';

  @override
  String charsFmt(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n caracteres',
      one: '1 caractere',
    );
    return '$_temp0';
  }

  @override
  String get chatRead => 'Ler chat';

  @override
  String get chatSearch => 'Pesquisar chats';

  @override
  String get compacted => 'As mensagens anteriores foram resumidas';

  @override
  String get compaction => 'Compactar conversas longas';

  @override
  String get compactionTip =>
      'Quando uma conversa não cabe mais no contexto do modelo, as mensagens anteriores são resumidas para o modelo. Você continua vendo todas.';

  @override
  String connectedFmt(int n) {
    return 'Conectado · $n ferramentas';
  }

  @override
  String get copied => 'Copiado';

  @override
  String get customProvider => 'Provedor personalizado';

  @override
  String get defaultModel => 'Modelo padrão';

  @override
  String get deleteKey => 'Excluir chave';

  @override
  String get deny => 'Negar';

  @override
  String get discard => 'Descartar';

  @override
  String get disconnected => 'Desconectado';

  @override
  String get endpoint => 'Endpoint';

  @override
  String get extraVars => 'Variáveis extras';

  @override
  String get extraVarsTip =>
      'Uma KEY=VALUE por linha, para provedores que precisam de mais que uma chave (recurso do Azure, conta do Cloudflare).';

  @override
  String get favorite => 'Favoritos';

  @override
  String get history => 'Histórico';

  @override
  String get historyToolTip =>
      'Pesquisar e ler seus outros chats, sem perguntar';

  @override
  String get httpToolTip => 'Buscar páginas web e APIs';

  @override
  String get image => 'Imagem';

  @override
  String invalidLinkFmt(Object uri) {
    return 'Link desconhecido: $uri';
  }

  @override
  String get key => 'Chave';

  @override
  String get mcpServers => 'Servidores MCP';

  @override
  String get memory => 'Memória';

  @override
  String get memoryDelete => 'Excluir memória';

  @override
  String get memoryEdit => 'Editar memória';

  @override
  String get memoryMove => 'Mover memória';

  @override
  String get memorySearch => 'Pesquisar na memória';

  @override
  String get memoryToolTip =>
      'Arquivos que o modelo mantém entre chats; lê e escreve sem perguntar';

  @override
  String get memoryView => 'Ler memória';

  @override
  String get memoryWrite => 'Guardar memória';

  @override
  String get message => 'Mensagem';

  @override
  String minutesSecondsFmt(int m, int s) {
    return '$m min $s s';
  }

  @override
  String get model => 'Modelo';

  @override
  String modelsCountFmt(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n modelos',
      one: '1 modelo',
    );
    return '$_temp0';
  }

  @override
  String get modelsListedTip =>
      'Opcional: a lista /models do endpoint é obtida. Adicione os IDs que não estiverem nela.';

  @override
  String get modelsRequired =>
      'Esta API não consegue listar seus modelos: informe pelo menos um ID de modelo.';

  @override
  String moreFmt(int n) {
    return 'mais $n';
  }

  @override
  String get noProviderKey =>
      'Nenhum provedor tem chave ainda. Adicione uma para começar a conversar.';

  @override
  String get refreshModels => 'Atualizar modelos';

  @override
  String get regenerate => 'Gerar novamente';

  @override
  String get replyInterrupted => 'A resposta foi interrompida';

  @override
  String get replyWaits => 'A resposta aguarda sua decisão.';

  @override
  String get resumeReply => 'Continuar';

  @override
  String get sameAsChat => 'Igual à conversa';

  @override
  String get searchModels => 'Buscar modelos';

  @override
  String get searchProviders => 'Buscar provedores';

  @override
  String secondsFmt(String n) {
    return '$n s';
  }

  @override
  String get send => 'Enviar';

  @override
  String get systemPrompt => 'Prompt do sistema';

  @override
  String get thought => 'Raciocínio';

  @override
  String thoughtForFmt(String time) {
    return 'Pensou por $time';
  }

  @override
  String get titleModel => 'Modelo para títulos';

  @override
  String tokensFmt(String n) {
    return '$n tokens';
  }

  @override
  String get tool => 'Ferramenta';

  @override
  String toolCallsFmt(int n) {
    return '$n chamadas de ferramentas';
  }

  @override
  String get toolHttpReqName => 'Solicitação HTTP';

  @override
  String get unsavedChanges => 'Salvar as alterações antes de sair?';

  @override
  String get untitled => 'Sem título';

  @override
  String usableModelsFmt(int n, int m) {
    return '$n disponíveis · $m provedores';
  }

  @override
  String get useTools => 'Usar ferramentas';

  @override
  String get useToolsTip =>
      'Cada chamada pergunta antes, a menos que esteja permitida abaixo';

  @override
  String get allowInsecure => 'Permitir HTTP sem criptografia';

  @override
  String get allowInsecureTip =>
      'Este endereço é http:// fora deste dispositivo: a chave de API é enviada sem criptografia e qualquer pessoa no caminho da rede pode lê-la. Permita apenas em uma rede confiável.';

  @override
  String get configure => 'Configurar';

  @override
  String get supportsThinking => 'Suporta raciocínio';

  @override
  String get thinkingEffort => 'Esforço de raciocínio';

  @override
  String get providerHeaders => 'Cabeçalhos personalizados';

  @override
  String get providerHeadersInvalid =>
      'Um cabeçalho precisa de um nome e valor válidos, e nenhum nome pode se repetir.';

  @override
  String get providerHeadersInsecure =>
      'Cabeçalhos são recusados em endereços http sem criptografia, a menos que HTTP sem criptografia seja permitido acima.';

  @override
  String get providerAddHeader => 'Adicionar cabeçalho';

  @override
  String get mcpHeaders => 'Cabeçalhos';

  @override
  String get mcpHeadersTip =>
      'Opcional, como Authorization com Bearer <token>. Guardados só neste dispositivo, nunca em backups, e enviados só a este servidor.';

  @override
  String get mcpHeadersInvalid =>
      'Um cabeçalho precisa de um nome com letras, dígitos e hífens, e de um valor.';

  @override
  String get mcpNeedsSignIn => 'Requer login';

  @override
  String get mcpSigningIn => 'Conclua o login no navegador';

  @override
  String get mcpSignedIn => 'Login feito. Pode fechar esta página.';

  @override
  String get mcpSignedInShort => 'Login feito';

  @override
  String get mcpSignInFailed =>
      'Falha no login. Feche esta página e tente de novo.';

  @override
  String get mcpInsecure =>
      'Só um endereço https pode receber cabeçalhos ou login.';

  @override
  String get mcpAddHeader => 'Adicionar cabeçalho';

  @override
  String get mcpNotSignedIn => 'Sem login';

  @override
  String get mcpSignInTip =>
      'Para um servidor que usa OAuth. O login é feito no navegador e o token é renovado sozinho.';

  @override
  String get mcpConnecting => 'Conectando…';

  @override
  String get skills => 'Skills';

  @override
  String get skillsTip =>
      'Instruções para tarefas específicas, que o modelo lê quando uma tarefa corresponde. Instale só de fontes confiáveis: o modelo segue o que um skill diz.';

  @override
  String get skillSourceInvalid =>
      'Não é um repositório, link ou comando `npx skills add`';

  @override
  String get skillsNotFound => 'Nenhum skill encontrado ali';

  @override
  String get skillsPick => 'Skills para instalar';

  @override
  String skillsInstalledFmt(int n) {
    return '$n instalados';
  }

  @override
  String get skillsUpToDate => 'Atualizado';

  @override
  String skillsUpdatedFmt(int n) {
    return '$n atualizados';
  }

  @override
  String get skillsFromFolder => 'Instalar de uma pasta';

  @override
  String get skillsFromZip => 'Instalar de um .zip';

  @override
  String skillsUpdateFailedFmt(int n) {
    return 'Não foi possível verificar $n fontes';
  }

  @override
  String get skillBuiltin => 'Integrado';

  @override
  String keyFromEnvFmt(String name) {
    return 'Chave de $name';
  }

  @override
  String keyFromEnvTipFmt(String name) {
    return 'A chave em uso vem da variável de ambiente $name. Uma chave inserida aqui tem prioridade.';
  }

  @override
  String get skillUpdateAvailable => 'Atualização disponível';

  @override
  String skillsUpdateAllFmt(int n) {
    return 'Atualizar tudo ($n)';
  }

  @override
  String get askUser => 'Perguntar a você';

  @override
  String get fieldRequired => 'Obrigatório';

  @override
  String get fieldInvalid => 'Inválido';

  @override
  String get waitingForYou => 'Aguardando você';

  @override
  String get otherAnswer => 'Outra';

  @override
  String get otherAnswerHint => 'Sua própria resposta';

  @override
  String get commandRiskReadOnly => 'Somente leitura';

  @override
  String get commandRiskUnknown => 'Não classificado';

  @override
  String get commandRiskCaution => 'Altera o sistema';

  @override
  String get commandRiskDestructive => 'Alto risco';

  @override
  String get permMode => 'Modo de permissões';

  @override
  String get permModeAuto => 'Automático';

  @override
  String get permModeManual => 'Manual';

  @override
  String get permModeBypass => 'Permitir tudo';

  @override
  String get permModeBypassOff => 'Desativado neste servidor';

  @override
  String get permTitle => 'Permissões de comandos';

  @override
  String get permDefaultMode => 'Modo padrão das novas tarefas';

  @override
  String get permManualNote =>
      'Novas tarefas perguntam sobre cada passo que nenhuma regra cobre.';

  @override
  String get permAutoNote =>
      'Em novas tarefas, o modelo julga cada passo que nenhuma regra cobre segundo as regras do modo automático abaixo: permitido é executado, bloqueado tem o motivo informado ao agente; sem veredito, você é consultado.';

  @override
  String get permBypassNote =>
      'Cada passo é executado sem perguntar, incluindo exclusões, reinícios e mudanças de configuração. As regras de negar e perguntar continuam valendo.';

  @override
  String get permDisableBypass => 'Desativar «Permitir tudo»';

  @override
  String get permDisableBypassSub =>
      'Nenhuma tarefa roda em «Permitir tudo»; uma iniciada assim pergunta como no manual.';

  @override
  String get permDangerAsks =>
      'Exceto em tarefas que permitem tudo, um comando irreversível (apagar dados, partições) pede que você digite o nome do servidor.';

  @override
  String get permRules => 'Regras de comandos';

  @override
  String get permDeny => 'Negar';

  @override
  String get permAsk => 'Perguntar';

  @override
  String get permAllow => 'Permitir';

  @override
  String get permRulesHint =>
      'Uma por linha. * é qualquer texto, como systemctl status * ou apt-get install *; um :* final equivale a “ *”. Um comando encadeado é verificado parte a parte: negar e perguntar valem se alguma parte coincide, permitir só se todas forem cobertas. As regras comparam o texto escrito (sh -c \'rm …\' não coincide com rm *); não são uma fronteira de segurança.';

  @override
  String get permAutoRules => 'Regras do modo automático';

  @override
  String get permAutoHint =>
      'Regras em linguagem natural para o julgamento do modelo. Vazio usa a lista embutida; uma linha \$defaults a mantém e acrescenta as suas. Ordem: negação rígida, depois negação suave (uma regra de permissão ou seu pedido explícito a libera), depois permitir.';

  @override
  String get permEnvironment => 'Ambiente';

  @override
  String get permSoftDeny => 'Negação suave';

  @override
  String get permHardDeny => 'Negação rígida';

  @override
  String get permBuiltIn => 'Regras embutidas';

  @override
  String permShowDefaults(int n) {
    return 'Regras embutidas ($n)';
  }

  @override
  String get discardUnsaved => 'Descartar as alterações não salvas?';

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
  String get voiceInput => 'Entrada de voz';

  @override
  String get voiceModels => 'Modelos de voz';

  @override
  String get voiceMirror => 'Espelho de modelos';

  @override
  String get voicePermissionDenied => 'Permissão de microfone negada';

  @override
  String get voiceInstalled => 'Instalado';
}
