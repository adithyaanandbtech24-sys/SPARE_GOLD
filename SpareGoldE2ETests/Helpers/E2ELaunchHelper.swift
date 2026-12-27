import XCTest

@MainActor
enum E2ELaunchHelper {
    @discardableResult
    static func launchReset(timeout: TimeInterval = 12) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = [E2ELaunchArg.reset]
        app.launch()
        let welcomeIndicator = E2EUIFlowHelpers.element(
            app,
            id: E2EID.btnGetStarted,
            labelFallback: "Get Started",
            timeout: timeout
        )
        _ = welcomeIndicator.waitForExistence(timeout: timeout)
        return app
    }

    @discardableResult
    static func launchSeeded(timeout: TimeInterval = 12) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = [E2ELaunchArg.seeded]
        app.launch()
        let homeTab = E2EUIFlowHelpers.tabButton(app, id: E2EID.tabHome, title: E2ETabs.home)
        _ = homeTab.waitForExistence(timeout: timeout)
        return app
    }

    @discardableResult
    static func relaunchPersistent(after terminatingPreviousApp: XCUIApplication? = nil, timeout: TimeInterval = 12) -> XCUIApplication {
        terminatingPreviousApp?.terminate()
        let app = XCUIApplication()
        app.launchArguments = []
        app.launch()
        let tabOrWelcome = E2EUIFlowHelpers.tabButton(app, id: E2EID.tabHome, title: E2ETabs.home)
        if !tabOrWelcome.waitForExistence(timeout: 4) {
            let welcome = E2EUIFlowHelpers.element(app, id: E2EID.btnGetStarted, labelFallback: "Get Started", timeout: timeout)
            _ = welcome.waitForExistence(timeout: timeout)
        }
        return app
    }

    static func terminate(_ app: XCUIApplication) {
        app.terminate()
    }
}
