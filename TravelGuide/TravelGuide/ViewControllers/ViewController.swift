//
//  ViewController.swift
//  TravelGuide
//
//  Created by 장주진 on 12/11/26.
//

import UIKit

final class ViewController: UIViewController {
    @IBOutlet private weak var headingLabel: UILabel!

    override func viewDidLoad() {
        super.viewDidLoad()
        headingLabel.text = title
    }

    override func prepare(for segue: UIStoryboardSegue, sender: Any?) {
        super.prepare(for: segue, sender: sender)
        guard let identifier = segue.identifier,
              let destination = segue.destination as? ViewController else { return }

        for prefix in ["region:", "places:"] where identifier.hasPrefix(prefix) {
            destination.updateHeading(String(identifier.dropFirst(prefix.count)))
        }
    }

    @IBAction private func choosePlan(_ sender: UIButton) {
        updateHeading(sender.tag == 2 ? CoursePlan.alternative.title : CoursePlan.standard.title)
    }

    @IBAction func unwindFromPlaceDetail(_ segue: UIStoryboardSegue) {}

    func updateHeading(_ heading: String) {
        title = heading
        headingLabel?.text = heading
    }
}
