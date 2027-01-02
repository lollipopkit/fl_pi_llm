Pod::Spec.new do |s|
  s.name             = 'fl_pi_llm_ui'
  s.version          = '0.1.0'
  s.summary          = 'Apple SpeechAnalyzer bridge for fl_pi_llm_ui.'
  s.homepage         = 'https://github.com/lollipopkit/fl_pi_llm'
  s.license          = { :type => 'AGPL-3.0' }
  s.author           = { 'lollipopkit' => 'lollipopkit' }
  s.source           = { :path => '.' }
  s.source_files     = 'fl_pi_llm_ui/Sources/fl_pi_llm_ui/**/*.swift'
  s.swift_version    = '5.9'

  s.ios.dependency 'Flutter'
  s.osx.dependency 'FlutterMacOS'
  s.ios.deployment_target = '13.0'
  s.osx.deployment_target = '11.0'
  s.frameworks = 'AVFoundation', 'Speech'
end
