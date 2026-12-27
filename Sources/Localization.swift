import Foundation

func L(_ key: String, _ args: CVarArg...) -> String {
    let format = Localization.bundle.localizedString(forKey: key, value: nil, table: nil)
    return args.isEmpty ? format : String(format: format, arguments: args)
}

/// Язык интерфейса. Хранится там же, где его держат «Системные настройки» → «Язык и регион» → «Приложения»,
/// поэтому выбор здесь и там всегда совпадает.
enum Localization {
    private static let key = "AppleLanguages"

    /// При запуске язык выбирает система, после смены в настройках строки берутся из нужной папки сразу.
    private(set) static var bundle = Bundle.main

    static let available = named(Bundle.main.localizations)

    /// Система перечисляет языки и по папкам, и по Info.plist, поэтому повторы убираем.
    static func named(_ codes: [String]) -> [(code: String, name: String)] {
        Set(codes).subtracting(["Base"]).map { code in
            let name = Locale(identifier: code).localizedString(forIdentifier: code) ?? code
            return (code, name.prefix(1).uppercased() + name.dropFirst())
        }
        .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    /// Язык, выбранный именно для этого приложения; nil — как в системе.
    static var chosen: String? {
        preferences(kCFPreferencesCurrentApplication).flatMap { best(for: $0, from: available.map(\.code)) }
    }

    static func choose(_ code: String?) {
        if let code { UserDefaults.standard.set([code], forKey: key) } else { UserDefaults.standard.removeObject(forKey: key) }
        let language = code ?? best(for: preferences(kCFPreferencesAnyApplication) ?? [], from: available.map(\.code))
        bundle = language.flatMap { Bundle.main.path(forResource: $0, ofType: "lproj") }.flatMap(Bundle.init(path:)) ?? .main
    }

    static func best(for preferences: [String], from languages: [String]) -> String? {
        preferences.isEmpty ? nil : Bundle.preferredLocalizations(from: languages, forPreferences: preferences).first
    }

    private static func preferences(_ application: CFString) -> [String]? {
        CFPreferencesCopyValue(key as CFString, application, kCFPreferencesCurrentUser, kCFPreferencesAnyHost) as? [String]
    }
}
