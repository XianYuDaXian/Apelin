import AlertController
import ApelinCore
import ApelinProtocol
import UIKit

/// Not `@main`: `main.swift` clears saved scenes before `UIApplicationMain`.
final class AppDelegate: UIResponder, UIApplicationDelegate {
    @objc dynamic func application(_ application: UIApplication, didFinishLaunchingWithOptions _: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        ExecutableWatch.start {
            let alert = UIAlertController(title: String(localized: "Apelin Updated or Removed"), message: String(localized: "Quit to apply the change, or keep using this version for now."), preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: String(localized: "Later"), style: .cancel))
            alert.addAction(UIAlertAction(title: String(localized: "Quit"), style: .destructive) { _ in QuietExit.run() })
            Self.presentWhenActive(alert, in: application)
        }
        // Recover container data before anything reads DataFolder.app.
        let recovered = DataFolder.container.flatMap { ContainerDataFolder.recover(from: $0, into: .app) }
        AppJournal.start()
        recovered.map(AppJournal.note)
        NetworkAccess.start()
        EnabledModels.forgetRetiredProviders()
        ConversationNotices.start()
        AlertControllerConfiguration.alertImage = UIImage(named: "AppIconMark")
        AlertControllerConfiguration.accentColor = AppAccent.color(glass: .systemBlue)
        AlertControllerConfiguration.accentForegroundColor = AppAccent.foreground(glass: .white)
        ConsoleLaunch.start()
        return true
    }

    @objc dynamic func applicationWillTerminate(_: UIApplication) {
        ChatWidgetPublisher.endActivitiesForQuit()
    }

    @objc dynamic func application(_: UIApplication, configurationForConnecting session: UISceneSession, options _: UIScene.ConnectionOptions) -> UISceneConfiguration {
        let configuration = UISceneConfiguration(name: nil, sessionRole: session.role)
        configuration.delegateClass = SceneDelegate.self
        return configuration
    }

    /// Presents once a scene is active, deferring via `didActivateNotification` if fired at launch or in background.
    @objc private dynamic static func presentWhenActive(_ alert: UIAlertController, in application: UIApplication) {
        guard let scene = application.connectedScenes.first(where: { $0.activationState == .foregroundActive }) as? UIWindowScene else {
            var observer: NSObjectProtocol?
            observer = NotificationCenter.default.addObserver(forName: UIScene.didActivateNotification, object: nil, queue: .main) { _ in
                MainActor.assumeIsolated {
                    observer.map(NotificationCenter.default.removeObserver)
                    presentWhenActive(alert, in: application)
                }
            }
            return
        }
        scene.keyWindow?.rootViewController?.topmostPresented.present(alert, animated: true)
    }
}

final class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    @objc dynamic var window: UIWindow?

    @objc dynamic func scene(_ scene: UIScene, willConnectTo _: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        guard let scene = scene as? UIWindowScene else { return }
        let window = UIWindow(windowScene: scene)
        window.tintColor = AppAccent.windowTint
        window.rootViewController = RootInterfaceController()
        window.makeKeyAndVisible()
        self.window = window
        DispatchQueue.main.async { [weak self] in self?.openURLs(connectionOptions.urlContexts, in: scene) }
    }

    @objc dynamic func scene(_ scene: UIScene, openURLContexts contexts: Set<UIOpenURLContext>) {
        guard let scene = scene as? UIWindowScene else { return }
        openURLs(contexts, in: scene)
    }

    @objc private dynamic func openURLs(_ contexts: Set<UIOpenURLContext>, in scene: UIWindowScene) {
        var samples: [URL] = []
        var showedTransfer = false
        for context in contexts {
            let url = context.url
            if ApelinLinkRouter.open(url, in: scene) {
                continue
            }
            if TransferKind(fileName: url.lastPathComponent) != nil {
                if !showedTransfer {
                    showedTransfer = true
                    TransferOpener.open(url, in: scene)
                }
                continue
            }
            samples.append(url)
        }
        guard !samples.isEmpty else { return }
        receive(samples, in: scene)
    }

    /// Copies each file out of its opener's shelf first (`SampleInbox`), then
    /// hands the copies to the conversation page, where they join the shown
    /// conversation's composer.
    @objc private dynamic func receive(_ urls: [URL], in scene: UIWindowScene) {
        guard let root = Self.rootInterface(in: scene) else { return }
        let folder = DataFolder.app.root
        Task { @MainActor in
            var staged: [StagedSample] = []
            var problems: [String] = []
            for url in urls {
                do {
                    let sample = try await Task.detached(priority: .userInitiated) {
                        try SampleInbox.stage(url, in: folder)
                    }.value
                    staged.append(sample)
                } catch {
                    problems.append("\(url.lastPathComponent): \(error.localizedDescription)")
                }
            }
            if !staged.isEmpty {
                root.receiveSamples(staged)
            }
            if !problems.isEmpty {
                root.presentNotice(title: "Unable to Import File", message: problems.joined(separator: "\n"))
            }
        }
    }

    @objc private dynamic static func rootInterface(in scene: UIWindowScene) -> RootInterfaceController? {
        let scenes = [scene] + UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        return scenes.lazy.flatMap(\.windows).compactMap { $0.rootViewController as? RootInterfaceController }.first
    }
}

@MainActor
enum ApelinLinkRouter {
    @discardableResult
    static func open(_ url: URL, in scene: UIWindowScene?) -> Bool {
        guard let link = ApelinLink(url: url) else { return false }
        let scenes = ([scene] + UIApplication.shared.connectedScenes.map { $0 as? UIWindowScene }).compactMap(\.self)
        scenes.lazy.flatMap(\.windows).compactMap { $0.rootViewController as? RootInterfaceController }.first?.open(link)
        return true
    }
}
