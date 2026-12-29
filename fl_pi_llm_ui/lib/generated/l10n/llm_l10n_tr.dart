// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'llm_l10n.dart';

// ignore_for_file: type=lint

/// The translations for Turkish (`tr`).
class LlmLocalizationsTr extends LlmLocalizations {
  LlmLocalizationsTr([String locale = 'tr']) : super(locale);

  @override
  String get addServer => 'Sunucu ekle';

  @override
  String get allow => 'İzin ver';

  @override
  String get allowAlways => 'Her zaman izin ver';

  @override
  String get allowedWithoutAsking => 'Sormadan izin verilenler';

  @override
  String allowToolFmt(String tool) {
    return '$tool izin verilsin mi?';
  }

  @override
  String get allProviders => 'Tüm sağlayıcılar';

  @override
  String alreadyExists(String path) {
    return '$path zaten var';
  }

  @override
  String get attachment => 'Ek';

  @override
  String attachUnsupported(String name) {
    return '$name eklenemiyor: yalnızca görseller ve 512 KB\'a kadar metin dosyaları';
  }

  @override
  String get back => 'Geri';

  @override
  String get builtIn => 'Yerleşik';

  @override
  String get camera => 'Kamera';

  @override
  String charsFmt(int n) {
    return '$n karakter';
  }

  @override
  String get chatRead => 'Sohbeti oku';

  @override
  String get chatSearch => 'Sohbetlerde ara';

  @override
  String get compacted => 'Önceki mesajlar özetlendi';

  @override
  String get compaction => 'Uzun sohbetleri sıkıştır';

  @override
  String get compactionTip =>
      'Bir sohbet modelin bağlamına artık sığmadığında, önceki mesajlar model için özetlenir. Siz hepsini görmeye devam edersiniz.';

  @override
  String connectedFmt(int n) {
    return 'Bağlı · $n araç';
  }

  @override
  String get copied => 'Kopyalandı';

  @override
  String get customProvider => 'Özel sağlayıcı';

  @override
  String get defaultModel => 'Varsayılan model';

  @override
  String get deleteKey => 'Anahtarı sil';

  @override
  String get deny => 'Reddet';

  @override
  String get discard => 'Vazgeç';

  @override
  String get disconnected => 'Bağlı değil';

  @override
  String get endpoint => 'Uç nokta';

  @override
  String get extraVars => 'Ek değişkenler';

  @override
  String get extraVarsTip =>
      'Satır başına bir KEY=VALUE; anahtardan fazlasını isteyen sağlayıcılar için (Azure kaynağı, Cloudflare hesabı).';

  @override
  String get favorite => 'Favoriler';

  @override
  String get history => 'Geçmiş';

  @override
  String get historyToolTip => 'Diğer sohbetlerinizde sormadan arar ve okur';

  @override
  String get httpToolTip => 'Web sayfalarını ve API\'leri getir';

  @override
  String get image => 'Resim';

  @override
  String invalidLinkFmt(Object uri) {
    return 'Bilinmeyen bağlantı: $uri';
  }

  @override
  String get key => 'Anahtar';

  @override
  String get mcpServers => 'MCP sunucuları';

  @override
  String get memory => 'Hafıza';

  @override
  String get memoryDelete => 'Bellekten sil';

  @override
  String get memoryEdit => 'Belleği düzenle';

  @override
  String get memoryMove => 'Belleği taşı';

  @override
  String get memorySearch => 'Bellekte ara';

  @override
  String get memoryToolTip =>
      'Modelin sohbetler arasında sakladığı dosyalar; sormadan okur ve yazar';

  @override
  String get memoryView => 'Belleği oku';

  @override
  String get memoryWrite => 'Belleğe kaydet';

  @override
  String get message => 'Mesaj';

  @override
  String minutesSecondsFmt(int m, int s) {
    return '$m dk $s sn';
  }

  @override
  String get model => 'Model';

  @override
  String modelsCountFmt(int n) {
    return '$n model';
  }

  @override
  String get modelsListedTip =>
      'İsteğe bağlı: uç noktanın /models listesi alınır. Listede olmayan kimlikleri ekleyin.';

  @override
  String get modelsRequired =>
      'Bu API modellerini listeleyemez: en az bir model kimliği girin.';

  @override
  String moreFmt(int n) {
    return '$n tane daha';
  }

  @override
  String get noProviderKey =>
      'Henüz hiçbir sağlayıcının anahtarı yok. Sohbete başlamak için bir tane ekleyin.';

  @override
  String get refreshModels => 'Modelleri yenile';

  @override
  String get regenerate => 'Yeniden oluştur';

  @override
  String get replyInterrupted => 'Yanıt yarıda kesildi';

  @override
  String get replyWaits => 'Yanıt kararınızı bekliyor.';

  @override
  String get resumeReply => 'Devam et';

  @override
  String get sameAsChat => 'Sohbetle aynı';

  @override
  String get searchModels => 'Model ara';

  @override
  String get searchProviders => 'Sağlayıcı ara';

  @override
  String secondsFmt(String n) {
    return '$n sn';
  }

  @override
  String get send => 'Gönder';

  @override
  String get systemPrompt => 'Sistem istemi';

  @override
  String get thought => 'Düşünce';

  @override
  String thoughtForFmt(String time) {
    return '$time düşündü';
  }

  @override
  String get titleModel => 'Başlık modeli';

  @override
  String tokensFmt(String n) {
    return '$n token';
  }

  @override
  String get tool => 'Araç';

  @override
  String toolCallsFmt(int n) {
    return '$n araç çağrısı';
  }

  @override
  String get toolHttpReqName => 'HTTP isteği';

  @override
  String get unsavedChanges => 'Çıkmadan önce değişiklikler kaydedilsin mi?';

  @override
  String get untitled => 'Başlıksız';

  @override
  String usableModelsFmt(int n, int m) {
    return '$n kullanılabilir · $m sağlayıcı';
  }

  @override
  String get useTools => 'Araçları kullan';

  @override
  String get useToolsTip => 'Aşağıda izin verilmedikçe her çağrı önce sorar';

  @override
  String get allowInsecure => 'Şifresiz HTTP\'ye izin ver';

  @override
  String get allowInsecureTip =>
      'Bu adres bu cihaz dışında http://: API anahtarı şifrelenmeden gönderilir ve ağ yolundaki herkes okuyabilir. Yalnızca güvendiğiniz bir ağda izin verin.';

  @override
  String get configure => 'Yapılandır';

  @override
  String get supportsThinking => 'Düşünme desteği';

  @override
  String get thinkingEffort => 'Düşünme düzeyi';

  @override
  String get providerHeaders => 'Özel başlıklar';

  @override
  String get providerHeadersInvalid =>
      'Bir başlığın geçerli bir adı ve değeri olmalı ve hiçbir ad tekrar etmemelidir.';

  @override
  String get providerHeadersInsecure =>
      'Yukarıda düz HTTP\'ye izin verilmedikçe düz http adresinde başlıklar reddedilir.';

  @override
  String get providerAddHeader => 'Başlık ekle';

  @override
  String get mcpHeaders => 'Başlıklar';

  @override
  String get mcpHeadersTip =>
      'İsteğe bağlı, örneğin Bearer <token> değeriyle Authorization. Yalnızca bu cihazda saklanır, yedeklenmez ve yalnızca bu sunucuya gönderilir.';

  @override
  String get mcpHeadersInvalid =>
      'Bir başlığın harf, rakam ve tirelerden oluşan bir adı ve bir değeri olmalı.';

  @override
  String get mcpNeedsSignIn => 'Oturum açılması gerekiyor';

  @override
  String get mcpSigningIn => 'Oturum açmayı tarayıcıda tamamlayın';

  @override
  String get mcpSignedIn => 'Oturum açıldı. Bu sayfayı kapatabilirsiniz.';

  @override
  String get mcpSignedInShort => 'Oturum açık';

  @override
  String get mcpSignInFailed =>
      'Oturum açılamadı. Bu sayfayı kapatıp yeniden deneyin.';

  @override
  String get mcpInsecure =>
      'Başlık gönderme ve oturum açma yalnızca https adresleriyle kullanılabilir.';

  @override
  String get mcpAddHeader => 'Başlık ekle';

  @override
  String get mcpNotSignedIn => 'Oturum açılmadı';

  @override
  String get mcpSignInTip =>
      'OAuth kullanan bir sunucu için. Oturum tarayıcıda açılır ve belirteç kendiliğinden yenilenir.';

  @override
  String get mcpConnecting => 'Bağlanıyor…';

  @override
  String get skills => 'Skills';

  @override
  String get skillsTip =>
      'Belirli görevler için talimatlar; görev uyduğunda model bunları okur. Yalnızca güvendiğiniz kaynaklardan kurun: model skill içeriğine uyar.';

  @override
  String get skillSourceInvalid =>
      'Bir depo, bağlantı ya da `npx skills add` komutu değil';

  @override
  String get skillsNotFound => 'Orada skill bulunamadı';

  @override
  String get skillsPick => 'Kurulacak skill’ler';

  @override
  String skillsInstalledFmt(int n) {
    return '$n kuruldu';
  }

  @override
  String get skillsUpToDate => 'Güncel';

  @override
  String skillsUpdatedFmt(int n) {
    return '$n güncellendi';
  }

  @override
  String get skillsFromFolder => 'Klasörden kur';

  @override
  String get skillsFromZip => '.zip’ten kur';

  @override
  String skillsUpdateFailedFmt(int n) {
    return '$n kaynak denetlenemedi';
  }

  @override
  String get skillBuiltin => 'Yerleşik';

  @override
  String keyFromEnvFmt(String name) {
    return 'Anahtar $name değişkeninden';
  }

  @override
  String keyFromEnvTipFmt(String name) {
    return 'Şu an $name ortam değişkenindeki anahtar kullanılıyor. Buraya girilen anahtar önceliklidir.';
  }

  @override
  String get skillUpdateAvailable => 'Güncelleme var';

  @override
  String skillsUpdateAllFmt(int n) {
    return 'Tümünü güncelle ($n)';
  }

  @override
  String get askUser => 'Sana sor';

  @override
  String get fieldRequired => 'Zorunlu';

  @override
  String get fieldInvalid => 'Geçersiz';

  @override
  String get waitingForYou => 'Seni bekliyor';

  @override
  String get otherAnswer => 'Diğer';

  @override
  String get otherAnswerHint => 'Kendi cevabın';

  @override
  String get commandRiskReadOnly => 'Salt okunur';

  @override
  String get commandRiskUnknown => 'Sınıflandırılmadı';

  @override
  String get commandRiskCaution => 'Sistemi değiştirir';

  @override
  String get commandRiskDestructive => 'Yüksek risk';

  @override
  String get permMode => 'İzin modu';

  @override
  String get permModeAuto => 'Otomatik';

  @override
  String get permModeManual => 'Manuel';

  @override
  String get permModeBypass => 'Tümüne izin ver';

  @override
  String get permModeBypassOff => 'Bu sunucuda devre dışı';

  @override
  String get permTitle => 'Komut izinleri';

  @override
  String get permDefaultMode => 'Yeni görevlerin varsayılan modu';

  @override
  String get permManualNote =>
      'Yeni görevler hiçbir kuralın kapsamadığı her adım için sorar.';

  @override
  String get permAutoNote =>
      'Yeni görevlerde hiçbir kuralın kapsamadığı her adımı model aşağıdaki otomatik mod kurallarına göre değerlendirir: izin verilirse çalışır, engellenirse nedeni agent\'a bildirilir; karar yoksa size sorulur.';

  @override
  String get permBypassNote =>
      'Silme, yeniden başlatma ve yapılandırma değişiklikleri dahil her adım sormadan çalışır. Reddet ve sor kuralları geçerli kalır.';

  @override
  String get permDisableBypass => 'Tümüne izin ver seçeneğini kapat';

  @override
  String get permDisableBypassSub =>
      'Hiçbir görev Tümüne izin ver modunda çalışmaz; böyle başlatılan görev el ile modundaki gibi sorar.';

  @override
  String get permDangerAsks =>
      'Tümüne izin veren görevler dışında, geri alınamayan bir komut (veri silme, bölümler) sunucu adını yazmanızı ister.';

  @override
  String get permRules => 'Komut kuralları';

  @override
  String get permDeny => 'Reddet';

  @override
  String get permAsk => 'Sor';

  @override
  String get permAllow => 'İzin ver';

  @override
  String get permRulesHint =>
      'Satır başına bir tane. * herhangi bir metindir; örn. systemctl status * ya da apt-get install *; sondaki :* “ *” ile aynıdır. Zincirli bir komut parça parça denetlenir: reddet ve sor herhangi bir parça eşleşirse, izin ver yalnızca her parça kapsanırsa geçerlidir. Kurallar yazılan metinle eşleşir (sh -c \'rm …\', rm * ile eşleşmez); güvenlik sınırı değildir.';

  @override
  String get permAutoRules => 'Otomatik mod kuralları';

  @override
  String get permAutoHint =>
      'Modelin karar verirken kullandığı düz dilde kurallar. Boş bırakılırsa yerleşik liste kullanılır; \$defaults satırı onu korur ve sizinkileri ekler. Sıra: kesin ret, sonra yumuşak ret (bir izin kuralı ya da açık isteğiniz kaldırır), sonra izin.';

  @override
  String get permEnvironment => 'Ortam';

  @override
  String get permSoftDeny => 'Yumuşak ret';

  @override
  String get permHardDeny => 'Kesin ret';

  @override
  String get permBuiltIn => 'Yerleşik kurallar';

  @override
  String permShowDefaults(int n) {
    return 'Yerleşik kurallar ($n)';
  }

  @override
  String get discardUnsaved => 'Kaydedilmemiş değişiklikler atılsın mı?';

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
  String get voiceInput => 'Sesli giriş';

  @override
  String get voiceModels => 'Ses modelleri';

  @override
  String get voiceMirror => 'Model yansısı';

  @override
  String get voicePermissionDenied => 'Mikrofon izni reddedildi';

  @override
  String get voiceInstalled => 'Yüklendi';
}
