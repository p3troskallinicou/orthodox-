//
//  KlimaxApp.swift
//  Klimax
//

import SwiftUI
import UIKit

final class KlimaxAppDelegate: NSObject, UIApplicationDelegate {
    static var supportedOrientations: UIInterfaceOrientationMask = .portrait

    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        NotificationManager.shared.start { key in
            AppLanguage.current.locale.orthodox(key)
        }
        return true
    }

    func application(
        _ application: UIApplication,
        supportedInterfaceOrientationsFor window: UIWindow?
    ) -> UIInterfaceOrientationMask {
        Self.supportedOrientations
    }
}

@main
struct KlimaxApp: App {
    @UIApplicationDelegateAdaptor(KlimaxAppDelegate.self) private var appDelegate

    @Environment(\.scenePhase) private var scenePhase
    @AppStorage(AppLanguage.key) private var language = AppLanguage.greek

    // One shared content store for the whole app. Today it loads the bundled
    // scripture.json; later this same object will fetch from the CMS instead.
    @State private var scripture = ScriptureStore()
    @State private var diptycha = DiptychaStore()

    var body: some Scene {
        WindowGroup {
            Group {
                #if DEBUG
                if ProcessInfo.processInfo.arguments.contains("--prayer-reader-check") {
                    PrayerReaderPerformanceCheck()
                } else if let preview = ProcessInfo.processInfo.arguments.first(where: { $0.hasPrefix("--athos-preview=") }) {
                    // Isolated visual QA; production launches always use RootView.
                    AthosReferencePreview(screen: String(preview.dropFirst("--athos-preview=".count)))
                } else {
                    RootView()
                }
                #else
                RootView()
                #endif
            }
                .environment(scripture)
                .environment(diptycha)
                .environment(\.locale, language.locale)
                .onChange(of: language, initial: true) { previous, current in
                    WidgetSharedStore.setInterfaceLanguage(current.rawValue)
                    if previous != current { NotificationManager.shared.refresh() }
                }
                .task { await scripture.load() }
                .onChange(of: scripture.readingWidgetCard, initial: true) { _, card in
                    if let card { WidgetSharedStore.updateReading(card) }
                }
                .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in
                    StreakStore.shared.refreshForCurrentDate()
                    NotificationManager.shared.refresh()
                }
                .onChange(of: scenePhase, initial: true) { _, phase in
                    if phase == .active {
                        StreakStore.shared.refreshForCurrentDate()
                        TodayPlanWidget.reconcile()
                        NotificationManager.shared.refresh()
                    } else {
                        StreakStore.shared.flushListeningProgress()
                        if phase == .background { TodayPlanWidget.sync() }
                    }
                }
        }
    }
}
