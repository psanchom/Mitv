platform :ios, '16.0'
use_frameworks!
project 'MiIPTV.xcodeproj'

target 'MiIPTV' do
  # Reproductor: MobileVLCKit (reproduce .ts, .m3u8, mkv, mp4...)
  pod 'MobileVLCKit', '3.6.0'

end

post_install do |installer|
  installer.pods_project.targets.each do |t|
    t.build_configurations.each do |c|
      c.build_settings['IPHONEOS_DEPLOYMENT_TARGET'] = '16.0'
      c.build_settings['ENABLE_USER_SCRIPT_SANDBOXING'] = 'NO'
    end
  end
end
