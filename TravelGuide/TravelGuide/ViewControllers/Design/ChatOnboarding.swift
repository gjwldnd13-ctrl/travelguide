import CoreLocation
import UIKit

/// 첫 실행(또는 24시간 뒤)에 보여 주는 대화형 온보딩(화면설계서 SC-01).
/// 날씨 인사 뒤 질문 두 개(오늘 하고 싶은 것, 이동수단)에 답하면 지도로 간다.
final class ChatOnboardingViewController: UIViewController, CLLocationManagerDelegate {
    // MARK: 화면 부품(스토리보드)

    @IBOutlet private weak var heroHeight: NSLayoutConstraint!
    @IBOutlet private weak var locationLabel: UILabel!
    @IBOutlet private weak var weatherLabel: UILabel!
    @IBOutlet private weak var chatScroll: UIScrollView!
    @IBOutlet private weak var chatStack: UIStackView!
    @IBOutlet private weak var repliesStack: UIStackView!
    @IBOutlet private weak var inputField: UITextField!
    @IBOutlet private weak var sendButton: UIButton!
    @IBOutlet private weak var inputBottom: NSLayoutConstraint!

    // MARK: 색

    private enum Look {
        static let paper = UIColor(hex: 0xF8F2E8)
        static let cream = UIColor(hex: 0xFFFAF0)
        static let line = UIColor(hex: 0xD9CFC1)
        static let ink = UIColor(hex: 0x20202A)
        static let blue = UIColor(hex: 0x3049D8)
    }

    // MARK: 대화 내용

    private struct Region {
        let name: String
        let label: String
        let latitude: Double
        let longitude: Double
    }

    private static let regions = [
        Region(name: "애월", label: "서부 · 애월/한림", latitude: 33.463, longitude: 126.320),
        Region(name: "제주시", label: "북부 · 제주시/공항", latitude: 33.500, longitude: 126.531),
        Region(name: "성산", label: "동부 · 성산/구좌", latitude: 33.462, longitude: 126.934),
        Region(name: "서귀포", label: "남부 · 서귀포/중문", latitude: 33.253, longitude: 126.561),
    ]

    private struct Weather {
        var label = "맑음"
        var temperature = 8
        var windText = "바람 잔잔"
        var isWet = false
        var isWindy = false
    }

    private struct Reply {
        let title: String
        let value: String
    }

    private enum Question { case theme, transport }

    private var region = ChatOnboardingViewController.regions[0]
    private var weather = Weather()
    private var isLive = false
    private var answers: (theme: String?, transport: String?) = (nil, nil)
    private var pendingReplies: [Reply] = []
    private var currentQuestion: Question?
    private var busy = false
    private var finished = false

    private let locator = CLLocationManager()
    private var locationContinuation: CheckedContinuation<CLLocationCoordinate2D?, Never>?

    // MARK: 생명 주기

    override func viewDidLoad() {
        super.viewDidLoad()
        overrideUserInterfaceStyle = .light
        view.backgroundColor = Look.paper
        locator.delegate = self
        sendButton.addAction(UIAction { [weak self] _ in self?.submitText() }, for: .touchUpInside)
        inputField.addAction(UIAction { [weak self] _ in self?.submitText() }, for: .primaryActionTriggered)
        inputField.accessibilityLabel = "직접 말하기"
        chatStack.accessibilityTraits = .updatesFrequently
        updateChips()
        NotificationCenter.default.addObserver(self, selector: #selector(keyboardChanged(_:)),
                                               name: UIResponder.keyboardWillChangeFrameNotification, object: nil)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(true, animated: false)
    }

    private var started = false

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        guard !started else { return }
        started = true
        Task { await start() }
    }

    @objc private func keyboardChanged(_ note: Notification) {
        guard let frame = (note.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? NSValue)?.cgRectValue else { return }
        let overlap = max(0, view.bounds.height - view.convert(frame, from: nil).minY - view.safeAreaInsets.bottom)
        inputBottom.constant = 10 + overlap
        UIView.animate(withDuration: 0.25) { self.view.layoutIfNeeded() }
        scrollToBottom()
    }

    // MARK: 흐름

    private func start() async {
        busy = true
        let loader = Task { await self.refreshWeather() }
        // 위치와 날씨는 최대 2.5초만 기다린다. 못 가져오면 기본값(서부, 맑음)으로 진행한다.
        let timeout = Task {
            try? await Task.sleep(nanoseconds: 2_500_000_000)
            guard !Task.isCancelled else { return }
            loader.cancel()
            self.resumeLocation(nil)
        }
        await loader.value
        timeout.cancel()
        updateChips()
        await say([greeting()], lead: true)
        if OnboardingStore.completedAt != nil && !OnboardingStore.replay {
            let themes = OnboardingStore.themes.joined(separator: "\n")
            await say(["지난번 취향\n\(themes)\n오늘도 그대로 갈까?"])
            offer([Reply(title: "그대로 지도 열기", value: "__keep"), Reply(title: "다시 답하기", value: "__redo")], question: nil)
        } else {
            await ask(.theme)
        }
        OnboardingStore.replay = false
        busy = false
    }

    private func ask(_ question: Question) async {
        busy = true
        switch question {
        case .theme:
            let wet = weather.isWet
            await say([wet ? "\(weather.label == "눈" ? "눈" : "비") 오는 날에도 갈 곳은 많아.\n오늘은 뭐 하고 싶어?" : "어디든 좋은 날이야.\n오늘은 뭐 하고 싶어?"])
            let all = [Reply(title: "걷고 싶어", value: "트레킹 · 액티비티"), Reply(title: "맛있는 거", value: "로컬 맛집"),
                       Reply(title: "쉬고 싶어", value: "힐링 · 웰니스"), Reply(title: "한라산 오르고 싶어", value: "한라산 등반")]
            offer(wet ? [all[2], all[1], all[0], all[3]] : all, question: .theme)
        case .transport:
            await say(["좋아, 기억해 둘게.", "차는 있어?"])
            offer([Reply(title: "있어", value: "자동차"), Reply(title: "자전거 탈 거야", value: "자전거"), Reply(title: "대중교통을 이용할 거야", value: "대중교통"), Reply(title: "없어, 뚜벅이야", value: "도보")], question: .transport)
        }
        busy = false
    }

    private func answer(_ reply: Reply) async {
        guard !busy else { return }
        clearReplies()
        append(text: reply.title, mine: true)
        switch (currentQuestion, reply.value) {
        case (nil, "__keep"), (nil, "__go"):
            finish()
        case (nil, "__redo"):
            await ask(.theme)
        case (.theme?, _):
            answers.theme = reply.value
            await ask(.transport)
        case (.transport?, _):
            answers.transport = reply.value
            busy = true
            await say(["다 기억해 둘게.", "이제 지도에서 가고 싶은 쪽을 골라 봐."])
            offer([Reply(title: "지도 열기 →", value: "__go")], question: nil)
            busy = false
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            finish()
        default:
            break
        }
    }

    private func submitText() {
        guard !busy, let text = inputField.text?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else { return }
        inputField.text = ""
        let pending = pendingReplies
        let question = currentQuestion
        clearReplies()
        append(text: text, mine: true)
        Task {
            busy = true
            await say(["알려줘서 고마워.", "그래도 아래에서 하나만 골라 줄래?"])
            offer(pending, question: question)
            busy = false
        }
    }

    private func finish() {
        guard !finished else { return }
        finished = true
        view.endEditing(true)
        OnboardingStore.complete(themes: answers.theme.map { [$0] }, transport: answers.transport, region: region.label)
        if let navigation = navigationController, navigation.presentingViewController != nil {
            navigation.dismiss(animated: true)
        } else if let window = view.window, let main = UIStoryboard(name: "Main", bundle: nil).instantiateInitialViewController() {
            UIView.transition(with: window, duration: 0.3, options: .transitionCrossDissolve) { window.rootViewController = main }
        }
    }

    // MARK: 말풍선

    private func greeting() -> String {
        let name = region.name
        let topic = name + (Self.hasFinalConsonant(name) ? "은" : "는")
        if weather.isWet { return "오늘 \(topic) \(weather.label == "눈" ? "눈이" : "비가") 와.\n\(weather.label == "눈" ? "길이 미끄러울 수 있어." : "우산은 챙겼지?")" }
        if weather.label == "맑음" { return "오늘 \(topic) 맑아.\n\(weather.isWindy ? "바람이 꽤 불어." : "바람도 잔잔해.")" }
        return "오늘 \(topic) 구름이 많아.\n그래도 다니기엔 괜찮아."
    }

    private static func hasFinalConsonant(_ text: String) -> Bool {
        guard let scalar = text.unicodeScalars.last, (0xAC00...0xD7A3).contains(scalar.value) else { return false }
        return (scalar.value - 0xAC00) % 28 > 0
    }

    private func say(_ lines: [String], lead: Bool = false) async {
        for (index, line) in lines.enumerated() {
            let typing = makeBubble(text: "···", mine: false, lead: false)
            chatStack.addArrangedSubview(typing)
            scrollToBottom()
            try? await Task.sleep(nanoseconds: 520_000_000)
            typing.removeFromSuperview()
            append(text: line, mine: false, lead: lead && index == 0)
            try? await Task.sleep(nanoseconds: 140_000_000)
        }
    }

    private func append(text: String, mine: Bool, lead: Bool = false) {
        chatStack.addArrangedSubview(makeBubble(text: text, mine: mine, lead: lead))
        UIAccessibility.post(notification: .announcement, argument: text)
        scrollToBottom()
    }

    private func makeBubble(text: String, mine: Bool, lead: Bool) -> UIView {
        let label = UILabel()
        label.text = text
        label.numberOfLines = 0
        label.font = .systemFont(ofSize: lead ? 18 : 14, weight: lead || mine ? .heavy : .regular)
        label.textColor = mine ? .white : Look.ink
        label.translatesAutoresizingMaskIntoConstraints = false
        let bubble = UIView()
        bubble.backgroundColor = mine ? Look.blue : Look.cream
        bubble.layer.cornerRadius = 16
        bubble.layer.maskedCorners = mine ? [.layerMinXMinYCorner, .layerMaxXMinYCorner, .layerMinXMaxYCorner]
                                          : [.layerMinXMinYCorner, .layerMaxXMinYCorner, .layerMaxXMaxYCorner]
        bubble.layer.borderWidth = 1
        bubble.layer.borderColor = (mine ? Look.blue : Look.line).cgColor
        bubble.translatesAutoresizingMaskIntoConstraints = false
        bubble.addSubview(label)
        NSLayoutConstraint.activate([
            label.topAnchor.constraint(equalTo: bubble.topAnchor, constant: 12), label.bottomAnchor.constraint(equalTo: bubble.bottomAnchor, constant: -12),
            label.leadingAnchor.constraint(equalTo: bubble.leadingAnchor, constant: 15), label.trailingAnchor.constraint(equalTo: bubble.trailingAnchor, constant: -15),
        ])
        let spacer = UIView()
        let row = UIStackView(arrangedSubviews: mine ? [spacer, bubble] : [bubble, spacer])
        row.axis = .horizontal
        bubble.widthAnchor.constraint(lessThanOrEqualTo: row.widthAnchor, multiplier: 0.82).isActive = true
        return row
    }

    private func offer(_ replies: [Reply], question: Question?) {
        pendingReplies = replies
        currentQuestion = question
        repliesStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        for (index, reply) in replies.enumerated() {
            var config = index == 0 ? UIButton.Configuration.filled() : UIButton.Configuration.plain()
            config.cornerStyle = .large
            config.baseBackgroundColor = index == 0 ? Look.blue : Look.cream
            config.baseForegroundColor = index == 0 ? .white : Look.ink
            config.background.strokeColor = index == 0 ? Look.blue : Look.ink
            config.background.strokeWidth = 1
            config.contentInsets = NSDirectionalEdgeInsets(top: 12, leading: 18, bottom: 12, trailing: 18)
            var text = AttributedString(reply.title)
            text.font = .systemFont(ofSize: 14, weight: .heavy)
            config.attributedTitle = text
            let button = UIButton(configuration: config)
            button.addAction(UIAction { [weak self] _ in Task { await self?.answer(reply) } }, for: .touchUpInside)
            repliesStack.addArrangedSubview(button)
        }
        // 첫 질문 뒤에는 위쪽 그림을 작게 줄여 대화 공간을 넓힌다.
        if currentQuestion == .transport || question == nil && !replies.isEmpty { shrinkHero() }
    }

    private func clearReplies() {
        pendingReplies = []
        repliesStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
    }

    private func shrinkHero() {
        guard heroHeight.constant > 130 else { return }
        heroHeight.constant = 120
        UIView.animate(withDuration: 0.3) { self.view.layoutIfNeeded() }
    }

    private func scrollToBottom() {
        view.layoutIfNeeded()
        let offset = max(0, chatScroll.contentSize.height - chatScroll.bounds.height + chatScroll.contentInset.bottom)
        chatScroll.setContentOffset(CGPoint(x: 0, y: offset), animated: true)
    }

    private func updateChips() {
        locationLabel.text = "⌖ \(isLive ? "● " : "")\(region.label)"
        weatherLabel.text = "\(weather.label) · \(weather.temperature)°C · \(weather.windText)"
    }

    // MARK: 위치와 날씨

    private func refreshWeather() async {
        let coordinate = await currentCoordinate()
        guard !Task.isCancelled else { return }
        let target = coordinate.map { here in
            Self.regions.min { distance($0, here) < distance($1, here) } ?? Self.regions[0]
        } ?? Self.regions[0]
        region = target
        let query = coordinate ?? CLLocationCoordinate2D(latitude: target.latitude, longitude: target.longitude)
        guard let url = URL(string: "https://api.open-meteo.com/v1/forecast?latitude=\(query.latitude)&longitude=\(query.longitude)&timezone=Asia/Seoul&current=temperature_2m,weather_code,precipitation,wind_speed_10m&wind_speed_unit=ms") else { return }
        var request = URLRequest(url: url)
        request.timeoutInterval = 7
        guard let (data, _) = try? await URLSession.shared.data(for: request),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let current = json["current"] as? [String: Any] else { return }
        let code = (current["weather_code"] as? Int) ?? 0
        let rain = (current["precipitation"] as? Double) ?? 0
        let wind = (current["wind_speed_10m"] as? Double) ?? 0
        let temperature = (current["temperature_2m"] as? Double) ?? 8
        var next = Weather()
        next.temperature = Int(temperature.rounded())
        next.isWindy = wind >= 8
        next.windText = wind >= 8 ? "바람 강함" : wind >= 4 ? "바람 약간" : "바람 잔잔"
        if [71, 73, 75, 77, 85, 86].contains(code) { next.label = "눈"; next.isWet = true }
        else if [51, 53, 55, 56, 57, 61, 63, 65, 66, 67, 80, 81, 82, 95, 96, 99].contains(code) || rain >= 0.1 { next.label = "비"; next.isWet = true }
        else if (45...48).contains(code) { next.label = "안개" }
        else if code <= 1 { next.label = "맑음" }
        else { next.label = code == 2 ? "구름 조금" : "흐림" }
        weather = next
        isLive = coordinate != nil
    }

    private func distance(_ region: Region, _ here: CLLocationCoordinate2D) -> Double {
        hypot((region.latitude - here.latitude) * 111, (region.longitude - here.longitude) * 93)
    }

    private func currentCoordinate() async -> CLLocationCoordinate2D? {
        guard CLLocationManager.locationServicesEnabled() else { return nil }
        switch locator.authorizationStatus {
        case .denied, .restricted: return nil
        default: break
        }
        return await withCheckedContinuation { continuation in
            locationContinuation = continuation
            if locator.authorizationStatus == .notDetermined {
                locator.requestWhenInUseAuthorization()
            } else {
                locator.requestLocation()
            }
        }
    }

    private func resumeLocation(_ value: CLLocationCoordinate2D?) {
        locationContinuation?.resume(returning: value)
        locationContinuation = nil
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        let coordinate = locations.last?.coordinate
        Task { @MainActor in self.resumeLocation(coordinate) }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        Task { @MainActor in self.resumeLocation(nil) }
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        if status == .denied || status == .restricted { Task { @MainActor in self.resumeLocation(nil) } }
        else if status == .authorizedWhenInUse || status == .authorizedAlways { manager.requestLocation() }
    }
}
