#if canImport(CarPlay)
import CarPlay
import Foundation

/// Optional CarPlay template scene delegate.
/// Requires Apple's approved CarPlay entitlement (`com.apple.developer.carplay-audio`
/// or `com.apple.developer.carplay-driving-task`) and matching provisioning profile.
@MainActor
public final class CarPlaySceneDelegate: UIResponder, CPTemplateApplicationSceneDelegate {
    private var interfaceController: CPInterfaceController?

    public func templateApplicationScene(
        _ templateApplicationScene: CPTemplateApplicationScene,
        didConnect interfaceController: CPInterfaceController
    ) {
        self.interfaceController = interfaceController
        JarvisAppRuntime.shared.coordinator.triggerCandidateFromShortcut()
        interfaceController.setRootTemplate(buildRootTemplate(), animated: true, completion: nil)
    }

    public func templateApplicationScene(
        _ templateApplicationScene: CPTemplateApplicationScene,
        didDisconnectInterfaceController interfaceController: CPInterfaceController
    ) {
        self.interfaceController = nil
        JarvisAppRuntime.shared.coordinator.handleDisconnectFromShortcut()
    }

    private func buildRootTemplate() -> CPListTemplate {
        let coord = JarvisAppRuntime.shared.coordinator
        let statusItem = CPListItem(
            text: "Status: \(coord.phase.rawValue)",
            detailText: "\(coord.routeLabel) · \(coord.effectiveMode.rawValue)"
        )
        let autoItem = CPListItem(text: "Auto Mode (Media-Aware)", detailText: "Recommended default")
        autoItem.handler = { [weak self] _, done in
            coord.store.updateSettings { $0.modePolicy = .auto }
            coord.refreshMode()
            self?.interfaceController?.setRootTemplate(self?.buildRootTemplate() ?? CPListTemplate(title: "J.A.R.V.I.S.", sections: []), animated: false, completion: nil)
            done()
        }

        let modeItems: [CPListItem] = OperatingMode.allCases.map { mode in
            let item = CPListItem(text: mode.rawValue, detailText: mode.subtitle)
            item.handler = { [weak self] _, done in
                coord.store.updateSettings {
                    $0.modePolicy = .pinned
                    $0.pinnedMode = mode
                }
                coord.refreshMode()
                self?.interfaceController?.setRootTemplate(self?.buildRootTemplate() ?? CPListTemplate(title: "J.A.R.V.I.S.", sections: []), animated: false, completion: nil)
                done()
            }
            return item
        }

        return CPListTemplate(
            title: "J.A.R.V.I.S.",
            sections: [
                CPListSection(items: [statusItem], header: "Ford Fusion", sectionIndexTitle: nil),
                CPListSection(items: [autoItem] + modeItems, header: "Operating Mode", sectionIndexTitle: nil)
            ]
        )
    }
}
#endif
