Pod::Spec.new do |s|
  s.name             = 'flutter_geoatlas'
  s.version          = '0.1.1'
  s.summary          = 'OpenStreetMap maps and device GPS for Flutter.'
  s.description      = <<-DESC
Device location and compass through CoreLocation for flutter_geoatlas. No third-party
dependencies.
                       DESC
  s.homepage         = 'https://github.com/jacd007/flutter_geoatlas'
  s.license          = { :file => '../LICENSE' }
  s.author           = { 'flutter_geoatlas' => 'flutter_geoatlas' }
  s.source           = { :path => '.' }
  s.source_files     = 'flutter_geoatlas/Sources/flutter_geoatlas/**/*.swift'
  s.resource_bundles = {
    'flutter_geoatlas_privacy' => ['flutter_geoatlas/Sources/flutter_geoatlas/PrivacyInfo.xcprivacy']
  }
  s.ios.dependency 'Flutter'
  s.osx.dependency 'FlutterMacOS'
  s.ios.deployment_target = '15.0'
  s.osx.deployment_target = '12.0'
  s.frameworks = 'CoreLocation'
  s.pod_target_xcconfig = { 'DEFINES_MODULE' => 'YES', 'EXCLUDED_ARCHS[sdk=iphonesimulator*]' => 'i386' }
  s.swift_version = '5.0'
end
