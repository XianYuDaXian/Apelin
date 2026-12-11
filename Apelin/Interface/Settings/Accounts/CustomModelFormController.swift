import ApelinProtocol
import UIKit

/// One page for an API-key custom model: ID, context window, maximum output,
/// and every reasoning effort that should stay available. Checking an effort
/// keeps the list open so more than one can be chosen.
final class CustomModelFormController: TableController {
    var onAdd: ((String, AgentModelLimits?, [AgentReasoningEffort]) -> Void)?

    private let automatic: AgentModelLimits?
    private let idField = UITextField()
    private let windowField = UITextField()
    private let outputField = UITextField()
    private var selectedEfforts: Set<AgentReasoningEffort> = []
    private lazy var idCell = Self.cell(containing: idField)
    private lazy var windowCell = Self.cell(containing: windowField)
    private lazy var outputCell = Self.cell(containing: outputField)

    private enum Section: Hashable {
        case identity
        case window
        case output
        case efforts
    }

    private enum Item: Hashable {
        case identity
        case window
        case output
        case effort(AgentReasoningEffort)
    }

    private enum Row: Equatable {
        case identity
        case window
        case output
        case effort(AgentReasoningEffort, selected: Bool)
    }

    private lazy var dataSource = TableDataSource<Section, Item, Row>(
        tableView: tableView,
        identifier: {
            switch $0 {
            case .identity: .identity
            case .window: .window
            case .output: .output
            case let .effort(effort, _): .effort(effort)
            }
        },
    ) { [weak self] table, indexPath, row in
        self?.cell(in: table, at: indexPath, row: row)
    }

    init(automatic: AgentModelLimits? = nil) {
        self.automatic = automatic
        super.init(style: .insetGrouped)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("Use init(automatic:)")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = String(localized: "Add Custom Model")
        navigationItem.largeTitleDisplayMode = .never
        navigationItem.rightBarButtonItem = UIBarButtonItem(
            title: String(localized: "Add"),
            primaryAction: UIAction { [weak self] _ in self?.commit() },
        )
        tableView.keyboardDismissMode = .interactive
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 52
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "effort")
        configure(
            idField,
            title: String(localized: "Model ID"),
            keyboard: .asciiCapable,
            placeholder: String(localized: "Model ID"),
        )
        idField.autocapitalizationType = .none
        idField.autocorrectionType = .no
        idField.spellCheckingType = .no
        idField.smartDashesType = .no
        idField.smartQuotesType = .no
        configure(windowField, title: TokenLimitField.window.title, keyboard: .numberPad)
        configure(outputField, title: TokenLimitField.output.title, keyboard: .numberPad)
        windowField.addAction(UIAction { [weak self] _ in self?.updateOutputPlaceholder() }, for: .editingChanged)
        updateOutputPlaceholder()
        dataSource.headerTitle = { section in
            switch section {
            case .identity: return String(localized: "Model ID")
            case .window: return TokenLimitField.window.title
            case .output: return TokenLimitField.output.title
            case .efforts: return String(localized: "Reasoning Effort")
            }
        }
        dataSource.footerTitle = { section in
            switch section {
            case .identity:
                return String(localized: "Enter the model ID accepted by this provider.")
            case .window:
                let share = AgentContextBudget.automaticCompaction.formatted(.percent)
                return String(localized: "The total tokens a model can process at once. Apelin compacts the chat when the context reaches \(share) of this window.")
            case .output:
                return String(localized: "The maximum tokens one reply can use, including the model’s thinking. Leave a field empty to use the automatic value. A custom value cannot exceed what the server allows.")
            case .efforts:
                return String(localized: "Choose every reasoning effort this model should offer. Checking one leaves the list open so more can be chosen.")
            }
        }
        reloadRows()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        if idField.text?.isEmpty != false {
            idField.becomeFirstResponder()
        }
    }

    private func reloadRows() {
        dataSource.update([
            (.identity, [.identity]),
            (.window, [.window]),
            (.output, [.output]),
            (.efforts, CustomReasoningEfforts.options.map {
                .effort($0, selected: selectedEfforts.contains($0))
            }),
        ], reconfigure: true)
    }

    private func configure(
        _ field: UITextField,
        title: String,
        keyboard: UIKeyboardType,
        placeholder: String? = nil,
    ) {
        field.font = .preferredFont(forTextStyle: .body)
        field.adjustsFontForContentSizeCategory = true
        field.keyboardType = keyboard
        field.clearButtonMode = .whileEditing
        field.accessibilityLabel = title
        field.placeholder = placeholder ?? TokenLimitFields.placeholder(nil)
    }

    private func updateOutputPlaceholder() {
        let typed: Int? = switch TokenLimitFields.number(in: windowField) {
        case let .success(window): window.flatMap { AgentModelLimits.contextWindowRange.contains($0) ? $0 : nil }
        case .failure: nil
        }
        outputField.placeholder = TokenLimitFields.placeholder(
            AgentModelLimits.automaticOutput(automatic?.maxOutputTokens, window: typed),
        )
    }

    private func cell(in tableView: UITableView, at indexPath: IndexPath, row: Row) -> UITableViewCell {
        switch row {
        case .identity: return idCell
        case .window: return windowCell
        case .output: return outputCell
        case let .effort(effort, selected):
            let cell = tableView.dequeueReusableCell(withIdentifier: "effort", for: indexPath)
            var content = cell.defaultContentConfiguration()
            content.text = effort.localizedTitle
            cell.contentConfiguration = content
            cell.accessoryType = selected ? .checkmark : .none
            cell.accessibilityTraits = selected ? [.button, .selected] : [.button]
            return cell
        }
    }

    private static func cell(containing input: UIView) -> UITableViewCell {
        let cell = UITableViewCell(style: .default, reuseIdentifier: nil)
        cell.selectionStyle = .none
        cell.isAccessibilityElement = false
        input.translatesAutoresizingMaskIntoConstraints = false
        cell.contentView.addSubview(input)
        let margins = cell.contentView.layoutMarginsGuide
        NSLayoutConstraint.activate([
            input.leadingAnchor.constraint(equalTo: margins.leadingAnchor),
            input.trailingAnchor.constraint(equalTo: margins.trailingAnchor),
            input.topAnchor.constraint(equalTo: margins.topAnchor),
            input.bottomAnchor.constraint(equalTo: margins.bottomAnchor),
            cell.contentView.heightAnchor.constraint(greaterThanOrEqualToConstant: 52),
        ])
        return cell
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        switch dataSource.value(at: indexPath) {
        case .identity: idField.becomeFirstResponder()
        case .window: windowField.becomeFirstResponder()
        case .output: outputField.becomeFirstResponder()
        case let .effort(effort, _):
            if !selectedEfforts.insert(effort).inserted {
                selectedEfforts.remove(effort)
            }
            reloadRows()
        case nil: break
        }
    }

    private func commit() {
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
