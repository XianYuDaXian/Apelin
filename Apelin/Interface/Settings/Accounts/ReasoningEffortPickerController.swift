import ApelinProtocol
import UIKit

/// Every reasoning effort a model should offer. Checking one leaves the
/// list open so more than one can be chosen.
final class ReasoningEffortPickerController: FormTableController {
    var onChange: (([AgentReasoningEffort]) -> Void)?

    private var selected: Set<AgentReasoningEffort>

    init(selected: [AgentReasoningEffort]) {
        self.selected = Set(selected)
        super.init()
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = String(localized: "Reasoning Effort")
        navigationItem.largeTitleDisplayMode = .never
        updateRows(animatingDifferences: false)
    }

    @objc private dynamic func updateRows(animatingDifferences: Bool = true) {
        let rows = CustomReasoningEfforts.options.map { effort in
            FormRow.checkmark(
                "effort.\(effort.rawValue)",
                title: effort.localizedTitle,
                selected: selected.contains(effort),
            ) { [weak self] in
                guard let self else { return }
                if !selected.insert(effort).inserted {
                    selected.remove(effort)
                }
                onChange?(CustomReasoningEfforts.options.filter { self.selected.contains($0) })
                updateRows()
            }
        }
        apply([FormSection(
            "efforts",
            footer: String(localized: "Choose every reasoning effort this model should offer. Checking one leaves the list open so more can be chosen."),
            rows: rows,
        )], animatingDifferences: animatingDifferences)
    }
}
