import ApelinProtocol
import UIKit

/// One page for an API-key custom model: ID, context window, maximum output,
/// and every reasoning effort that should stay available. Checking an effort
/// keeps the list open so more than one can be chosen.
final class CustomModelFormController: FormTableController {
    var onAdd: ((String, AgentModelLimits?, [AgentReasoningEffort]) -> Void)?

    private let automatic: AgentModelLimits?
    private var selectedEfforts: Set<AgentReasoningEffort> = []
    private lazy var idField = UITextField.formField(
        placeholder: String(localized: "Model ID"),
        accessibilityLabel: String(localized: "Model ID"),
        keyboard: .asciiCapable,
    )
    private lazy var windowField = UITextField.formField(
        placeholder: TokenLimitFields.placeholder(automatic?.contextWindow),
        accessibilityLabel: TokenLimitField.window.title,
        keyboard: .numberPad,
        onChange: { [weak self] in self?.updateOutputPlaceholder() },
    )
    private lazy var outputField = UITextField.formField(
        placeholder: TokenLimitFields.placeholder(automatic?.maxOutputTokens),
        accessibilityLabel: TokenLimitField.output.title,
        keyboard: .numberPad,
    )
    private lazy var idCell = UITableViewCell.formField(idField)
    private lazy var windowCell = UITableViewCell.formField(windowField)
    private lazy var outputCell = UITableViewCell.formField(outputField)

    init(automatic: AgentModelLimits? = nil) {
        self.automatic = automatic
        super.init()
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = String(localized: "Add Custom Model")
        navigationItem.largeTitleDisplayMode = .never
        navigationItem.rightBarButtonItem = .text(String(localized: "Add")) { [weak self] in self?.commit() }
        tableView.keyboardDismissMode = .interactive
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 52
        updateOutputPlaceholder()
        updateRows(animatingDifferences: false)
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        if idField.text?.isEmpty != false {
            idField.becomeFirstResponder()
        }
    }

    @objc private dynamic func updateRows(animatingDifferences: Bool = true) {
        let share = AgentContextBudget.automaticCompaction.formatted(.percent)
        let effortRows = CustomReasoningEfforts.options.map { effort in
            FormRow.checkmark(
                "effort.\(effort.rawValue)",
                title: effort.localizedTitle,
                selected: selectedEfforts.contains(effort),
            ) { [weak self] in
                guard let self else { return }
                if !selectedEfforts.insert(effort).inserted {
                    selectedEfforts.remove(effort)
                }
                updateRows()
            }
        }
        apply([
            FormSection(
                "identity",
                header: String(localized: "Model ID"),
                footer: String(localized: "Enter the model ID accepted by this provider."),
                rows: [.view("identity", cell: idCell) { [weak self] in self?.idField.becomeFirstResponder() }],
            ),
            FormSection(
                "window",
                header: TokenLimitField.window.title,
                footer: String(localized: "The total tokens a model can process at once. Apelin compacts the chat when the context reaches \(share) of this window."),
                rows: [.view("window", cell: windowCell) { [weak self] in self?.windowField.becomeFirstResponder() }],
            ),
            FormSection(
                "output",
                header: TokenLimitField.output.title,
                footer: String(localized: "The maximum tokens one reply can use, including the model’s thinking. Leave a field empty to use the automatic value. A custom value cannot exceed what the server allows."),
                rows: [.view("output", cell: outputCell) { [weak self] in self?.outputField.becomeFirstResponder() }],
            ),
            FormSection(
                "efforts",
                header: String(localized: "Reasoning Effort"),
                footer: String(localized: "Choose every reasoning effort this model should offer. Checking one leaves the list open so more can be chosen."),
                rows: effortRows,
            ),
        ], animatingDifferences: animatingDifferences)
    }

    @objc private dynamic func updateOutputPlaceholder() {
        let typed: Int? = if case let .success(window) = TokenLimitFields.number(in: windowField) {
            window.flatMap { AgentModelLimits.contextWindowRange.contains($0) ? $0 : nil }
        } else {
            nil
        }
        outputField.placeholder = TokenLimitFields.placeholder(
            AgentModelLimits.automaticOutput(automatic?.maxOutputTokens, window: typed),
        )
    }

    @objc private dynamic func commit() {
        view.endEditing(true)
        let id = (idField.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !id.isEmpty, id.count <= 256, !id.contains(where: \.isWhitespace) else {
            presentNotice(
                title: "Invalid Model ID",
                message: String(localized: "Enter a model ID without spaces or line breaks."),
            )
            return
        }
        guard case let .success(window) = TokenLimitFields.number(in: windowField),
              case let .success(output) = TokenLimitFields.number(in: outputField)
        else {
            presentNotice(
                title: "Invalid Token Limit",
                message: "Enter a whole number of tokens, or leave the field empty to use the automatic value.",
            )
            return
        }
        let limits = AgentModelLimits(contextWindow: window, maxOutputTokens: output)
        let automaticWindow = automatic?.contextWindow
        if let problem = limits.problems(automaticWindow: automaticWindow).first {
            presentNotice(title: "Invalid Token Limit", message: TokenLimitFields.message(problem))
            return
        }
        let efforts = CustomReasoningEfforts.options.filter { selectedEfforts.contains($0) }
        confirm(limits.warnings(automaticWindow: automaticWindow)[...]) { [weak self] in
            guard let self else { return }
            onAdd?(id, limits.isAutomatic ? nil : limits, efforts)
            navigationController?.popViewController(animated: true)
        }
    }

    private func confirm(_ warnings: ArraySlice<AgentModelLimits.Warning>, then save: @escaping () -> Void) {
        guard let warning = warnings.first else {
            save()
            return
        }
        presentConfirmation(title: "Save Token Limits?", message: TokenLimitFields.message(warning), confirmTitle: "Save") { [weak self] in
            self?.confirm(warnings.dropFirst(), then: save)
        }
    }
}
