import UIKit

enum CoursePlan: String {
    case standard = "plan-a"
    case alternative = "plan-b"

    var title: String {
        switch self {
        case .standard: "날씨 맞춤 코스 · 플랜 A"
        case .alternative: "날씨 맞춤 코스 · 플랜 B"
        }
    }
}

final class FinishOnboardingSegue: UIStoryboardSegue {
    override func perform() {
        if let navigation = source.navigationController, navigation.presentingViewController != nil {
            navigation.dismiss(animated: true)
        } else {
            source.view.window?.rootViewController = destination
        }
    }
}

final class JourneyTabSegue: UIStoryboardSegue {
    override func perform() {
        guard let tabs = source.tabBarController as? JourneyTabBarController,
              let page = destination as? ViewController,
              let identifier = page.restorationIdentifier,
              let route = JourneyTabBarController.Route(rawValue: identifier) else { return }

        let plan = self.identifier.flatMap(CoursePlan.init(rawValue:))
        tabs.open(page, route: route, heading: plan?.title)
    }
}

final class JourneyTabBarController: UITabBarController {
    fileprivate enum Tab: Int {
        case home, discover, course, saved
    }

    fileprivate enum Route: String {
        case home, themes, mood, discover, weather, localCourse, weatherCourse, saved

        fileprivate var tab: Tab {
            switch self {
            case .home, .themes: .home
            case .mood, .discover, .weather: .discover
            case .localCourse, .weatherCourse: .course
            case .saved: .saved
            }
        }

        fileprivate var usesWeather: Bool? {
            switch self {
            case .mood, .discover, .localCourse: false
            case .weather, .weatherCourse: true
            default: nil
            }
        }
    }

    private var showsWeather = false

    fileprivate func open(_ destination: ViewController, route: Route, heading: String?) {
        guard let tabs = viewControllers as? [UINavigationController] else { return }
        if let usesWeather = route.usesWeather, usesWeather != showsWeather {
            switchRecommendationTabs(tabs, toWeather: usesWeather)
        }

        let navigation = tabs[route.tab.rawValue]
        let animated = selectedViewController === navigation
        if let existing = navigation.viewControllers.last(where: { $0.restorationIdentifier == route.rawValue }) as? ViewController {
            if let heading { existing.updateHeading(heading) }
            if existing !== navigation.topViewController {
                navigation.popToViewController(existing, animated: animated)
            }
        } else {
            if let heading { destination.updateHeading(heading) }
            navigation.pushViewController(destination, animated: animated)
        }
        selectedViewController = navigation
    }

    private func switchRecommendationTabs(_ tabs: [UINavigationController], toWeather: Bool) {
        let discover = UIStoryboard(name: toWeather ? "Weather" : "Discover", bundle: nil)
            .instantiateViewController(withIdentifier: toWeather ? Route.weather.rawValue : Route.mood.rawValue)
        let course = UIStoryboard(name: "Course", bundle: nil)
            .instantiateViewController(withIdentifier: toWeather ? Route.weatherCourse.rawValue : Route.localCourse.rawValue)

        tabs[Tab.discover.rawValue].setViewControllers([discover], animated: false)
        tabs[Tab.course.rawValue].setViewControllers([course], animated: false)
        showsWeather = toWeather
    }
}
