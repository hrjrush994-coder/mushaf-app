import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    GeneratedPluginRegistrant.register(with: self)

    // قناة قراءة تاريخ انتهاء شهادة التوقيع (لتذكير التجديد في AltStore).
    if let controller = window?.rootViewController as? FlutterViewController {
      let certChannel = FlutterMethodChannel(
        name: "mushaf/cert",
        binaryMessenger: controller.binaryMessenger
      )
      certChannel.setMethodCallHandler { (call, result) in
        if call.method == "expiryDate" {
          result(Self.provisioningExpiryISO())
        } else {
          result(FlutterMethodNotImplemented)
        }
      }

      // قناة أيقونة الشاشة الرئيسية البديلة (من الإعدادات):
      // قراءة الأيقونة الحالية وتبديلها عبر
      // UIApplication.setAlternateIconName. الأسماء هي أسماء
      // مجموعات الأيقونات البديلة في كتالوج الأصول، معلنة في
      // Info.plist (CFBundleAlternateIcons) وإعداد البناء
      // ASSETCATALOG_COMPILER_ALTERNATE_APPICON_NAMES.
      let iconChannel = FlutterMethodChannel(
        name: "mushaf/app_icon",
        binaryMessenger: controller.binaryMessenger
      )
      iconChannel.setMethodCallHandler { (call, result) in
        switch call.method {
        case "getAlternateIconName":
          result(UIApplication.shared.alternateIconName)
        case "supportsAlternateIcons":
          result(UIApplication.shared.supportsAlternateIcons)
        case "setAlternateIconName":
          let args = call.arguments as? [String: Any]
          let name = args?["name"] as? String
          Self.setAlternateIcon(name: name, result: result)
        default:
          result(FlutterMethodNotImplemented)
        }
      }
    }

    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  /// أسماء الأيقونات البديلة المعلنة للتطبيق (null = الأصلية).
  static let alternateIconNames: Set<String> = [
    "AppIconTeal", "AppIconBurgundy", "AppIconViolet", "AppIconTurquoise", "AppIconSunset",
  ]

  /// تبديل أيقونة الشاشة الرئيسية؛ أي فشل يرجع FlutterError
  /// برمز واضح (unsupported/invalid_icon/set_failed) لتعرض
  /// الواجهة رسالة عربية وتبقي الاختيار السابق كما هو.
  static func setAlternateIcon(name: String?, result: @escaping FlutterResult) {
    guard UIApplication.shared.supportsAlternateIcons else {
      result(FlutterError(
        code: "unsupported",
        message: "Alternate icons are not supported on this device",
        details: nil
      ))
      return
    }
    if let name = name, !alternateIconNames.contains(name) {
      result(FlutterError(
        code: "invalid_icon",
        message: "Unknown alternate icon: \(name)",
        details: nil
      ))
      return
    }
    if UIApplication.shared.alternateIconName == name {
      result(nil)
      return
    }
    UIApplication.shared.setAlternateIconName(name) { error in
      if let error = error {
        result(FlutterError(
          code: "set_failed",
          message: error.localizedDescription,
          details: nil
        ))
      } else {
        result(nil)
      }
    }
  }

  /// تاريخ انتهاء ملف embedded.mobileprovision بصيغة ISO-8601،
  /// أو nil إن غاب الملف أو تعذّرت قراءته (محاكي/بيئة بلا توقيع).
  ///
  /// الملف حزمة PKCS#7 موقّعة تحوي قائمة plist بصيغة XML؛ نستخرج
  /// مقطع الـ XML ونقرأ منه ExpirationDate.
  static func provisioningExpiryISO() -> String? {
    guard let path = Bundle.main.path(forResource: "embedded", ofType: "mobileprovision"),
          let data = try? Data(contentsOf: URL(fileURLWithPath: path)),
          // isoLatin1 يطابق البايتات 1:1 فلا يفشل مع البايتات غير النصية.
          let text = String(data: data, encoding: .isoLatin1),
          let xmlStart = text.range(of: "<?xml"),
          let xmlEnd = text.range(of: "</plist>")
    else { return nil }
    let xml = String(text[xmlStart.lowerBound..<xmlEnd.upperBound])
    guard let plistData = xml.data(using: .utf8),
          let plist = try? PropertyListSerialization.propertyList(
            from: plistData, format: nil) as? [String: Any],
          let date = plist["ExpirationDate"] as? Date
    else { return nil }
    return ISO8601DateFormatter().string(from: date)
  }
}
