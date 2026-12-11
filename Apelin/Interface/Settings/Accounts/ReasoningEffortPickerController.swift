import ApelinProtocol
import UIKit

/// Every reasoning effort a model should offer. Checking one leaves the
/// list open so more than one can be chosen.
final class ReasoningEffortPickerController: TableController {
    var onChange: (([AgentReasoningEffort]) -> Void)?

    private var selected: Set<AgentReasoningEffort>

    init(selected: [AgentReasoningEffort]) {
        self.selected = Set(selected)
        super.init(style: .insetGrouped)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("Use init(selected:)")
    }

    private struct EffortRow: Equatable {
        let effort: AgentReasoningEffort
        let selected: Bool
    }

    private lazy var dataSource = TableDataSource<Int, AgentReasoningEffort, EffortRow>(
        tableView: tableView,
        identifier: { $0.effort },
    ) { [weak self] table, indexPath, row in
        self?.cell(in: table, at: indexPath, row: row)
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = String(localized: "Reasoning Effort")
        navigationItem.largeTitleDisplayMode = .never
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "effort")
        dataSource.footerTitle = { _ in
            String(localized: "Choose every reasoning effort this model should offer. Checking one leaves the list open so more can be chosen.")
        }
        reloadRows()
    }

    private func reloadRows() {
        dataSource.update([(0, CustomReasoningEfforts.options.map {
            EffortRow(effort: $0, selected: selected.contains($0))
        })], reconfigure: true)
    }

    private func cell(in tableView: UITableView, at indexPath: IndexPath, row: EffortRow) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "effort", for: indexPath)
        var content = cell.defaultContentConfiguration()
        content.text = row.effort.localizedTitle
        cell.contentConfiguration = content
        cell.accessoryType = row.selected ? .checkmark : .none
        cell.accessibilityTraits = row.selected ? [.button, .selected] : [.button]
        return cell
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        guard let effort = dataSource.itemIdentifier(for: indexPath) else { return }
        if !selected.insert(effort).inserted {
            selected.remove(effort)
        }
        onChange?(CustomReasoningEfforts.options.filter { selected.contains($0) })
        reloadRows()
    }
}
