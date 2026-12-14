import UIKit

private struct CoursePlaceCandidate {
    let place: JejuPlace
    let category: String
    // 시연 장소는 애월 권역까지만 제공한다.
    let address = "제주특별자치도 제주시 애월읍"

    static let all: [Self] = {
        let categories = [
            "book": "책방", "cafe": "카페", "sunset": "전망 명소", "coast": "산책로",
            "forest": "숲길", "grove": "숲길", "roastery": "카페", "spa": "웰니스",
            "gallery": "전시", "food": "음식점", "market": "시장",
        ]
        return JejuSample.rankedPlaces(active: false).map { id in
            Self(place: JejuSample.place(id), category: categories[id, default: "명소"])
        }
    }()

    var hoursText: String {
        guard let hours = JejuSample.openingHours[place.id] else { return "운영시간 확인 필요" }
        if hours.status == "alwaysOpen" { return "상시 개방 · 시연 기준" }
        let names = ["mon": "월", "tue": "화", "wed": "수", "thu": "목", "fri": "금", "sat": "토", "sun": "일"]
        let intervals = hours.intervals.map { interval in
            let days = Set(interval.weekdays) == Set(names.keys) ? "매일" : interval.weekdays.compactMap { names[$0] }.joined(separator: "·")
            return "\(days) \(interval.opensAt)–\(interval.closesAt)"
        }
        return intervals.isEmpty ? "운영시간 확인 필요" : (intervals + ["시연 기준"]).joined(separator: "\n")
    }
}

final class CoursePlacePickerViewController: UIViewController, UITableViewDataSource, UITableViewDelegate, UISearchBarDelegate {
    var includedIDs: Set<String> = []
    var onAdd: ((String) -> Void)?

    @IBOutlet private weak var searchBar: UISearchBar!
    @IBOutlet private weak var tableView: UITableView!
    @IBOutlet private weak var emptyLabel: UILabel!
    private var results = CoursePlaceCandidate.all

    override func viewDidLoad() {
        super.viewDidLoad()
        searchBar.delegate = self
        tableView.dataSource = self
        tableView.delegate = self
        tableView.keyboardDismissMode = .onDrag
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 76
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(false, animated: animated)
    }

    func searchBar(_ searchBar: UISearchBar, textDidChange searchText: String) {
        let terms = searchText.split(whereSeparator: \.isWhitespace).map(String.init)
        results = CoursePlaceCandidate.all.filter { candidate in
            let text = [candidate.place.name, candidate.category, candidate.address].joined(separator: " ")
            return terms.allSatisfy { text.localizedStandardContains($0) }
        }
        emptyLabel.isHidden = !results.isEmpty
        tableView.reloadData()
    }

    func searchBarSearchButtonClicked(_ searchBar: UISearchBar) {
        searchBar.resignFirstResponder()
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        results.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let candidate = results[indexPath.row]
        let cell = tableView.dequeueReusableCell(withIdentifier: "CoursePlaceCell", for: indexPath)
        let included = includedIDs.contains(candidate.place.id)
        var content = cell.defaultContentConfiguration()
        content.text = candidate.place.name
        content.secondaryText = [
            included ? "\(candidate.category) · 코스에 담김" : candidate.category,
            candidate.address,
        ].joined(separator: "\n")
        content.secondaryTextProperties.numberOfLines = 0
        content.image = candidate.place.image
        content.imageProperties.maximumSize = CGSize(width: 52, height: 52)
        content.imageProperties.cornerRadius = 8
        cell.contentConfiguration = content
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        searchBar.resignFirstResponder()
        performSegue(withIdentifier: "showCoursePlace", sender: results[indexPath.row])
    }

    override func prepare(for segue: UIStoryboardSegue, sender: Any?) {
        super.prepare(for: segue, sender: sender)
        guard let detail = segue.destination as? CoursePlaceDetailViewController,
              let candidate = sender as? CoursePlaceCandidate else { return }
        detail.configure(candidate, included: includedIDs.contains(candidate.place.id), onAdd: onAdd)
    }
}

final class CoursePlaceDetailViewController: UIViewController {
    @IBOutlet private weak var photo: UIImageView!
    @IBOutlet private weak var nameLabel: UILabel!
    @IBOutlet private weak var categoryLabel: UILabel!
    @IBOutlet private weak var addressLabel: UILabel!
    @IBOutlet private weak var descriptionLabel: UILabel!
    @IBOutlet private weak var hoursLabel: UILabel!
    @IBOutlet private weak var addButton: UIButton!

    private var candidate: CoursePlaceCandidate?
    private var included = false
    private var onAdd: ((String) -> Void)?

    fileprivate func configure(_ candidate: CoursePlaceCandidate, included: Bool, onAdd: ((String) -> Void)?) {
        self.candidate = candidate
        self.included = included
        self.onAdd = onAdd
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        guard let candidate else { return }
        photo.image = candidate.place.image
        photo.layer.cornerRadius = 16
        nameLabel.text = candidate.place.name
        let environment = candidate.place.isIndoor ? "실내" : "야외"
        categoryLabel.text = "\(candidate.category) · \(environment) · 체류 약 \(candidate.place.stayMinutes)분"
        addressLabel.text = "\(candidate.address)\n상세 주소 미등록"
        descriptionLabel.text = candidate.place.caption
        hoursLabel.text = candidate.hoursText
        if included {
            addButton.configuration?.title = "코스에 담김"
            addButton.isEnabled = false
        }
    }

    @IBAction private func addPlace() {
        guard !included, let candidate else { return }
        onAdd?(candidate.place.id)
    }
}
