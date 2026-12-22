import SwiftUI

/// One box and what is in it. Tapping an item takes it or puts it back.
struct BoxDetailView: View {
    @State private var presenter: BoxDetailPresenter
    @State private var isEditing = false

    private let boxID: String
    private let householdID: String
    private let userID: String

    init(boxID: String, title: String, householdID: String, userID: String) {
        self.boxID = boxID
        self.householdID = householdID
        self.userID = userID
        _presenter = State(
            initialValue: BoxDetailPresenter(
                boxID: boxID,
                title: title,
                householdID: householdID,
                userID: userID
            )
        )
    }

    var body: some View {
        let state = presenter.viewState

        ZStack {
            Color.bfBg.ignoresSafeArea()
            content(state)
        }
        .navigationTitle(state.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if state.isEditVisible {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Edit") { isEditing = true }
                }
            }
        }
        .navigationDestination(isPresented: $isEditing) {
            BoxEditorView(householdID: householdID, boxID: boxID, userID: userID)
        }
        .sheet(isPresented: Binding(
            get: { presenter.viewState.nudgeSheet != nil },
            set: { if !$0 { presenter.dismissNudgeTapped() } }
        )) {
            if let sheet = presenter.viewState.nudgeSheet {
                nudgeSheet(sheet)
            }
        }
        .sheet(isPresented: Binding(
            get: { presenter.viewState.moveSheet != nil },
            set: { if !$0 { presenter.dismissMoveTapped() } }
        )) {
            if let sheet = presenter.viewState.moveSheet {
                moveSheet(sheet)
            }
        }
        .sheet(isPresented: Binding(
            get: { presenter.viewState.itemSheet != nil },
            set: { if !$0 { presenter.dismissItemSheetTapped() } }
        )) {
            if let sheet = presenter.viewState.itemSheet {
                itemSheet(sheet)
            }
        }
        .onChange(of: isEditing) { _, editing in
            // Coming back from the editor: the box may have been renamed, had
            // items added, or been deleted outright.
            if !editing { Task { await presenter.returnedToScreen() } }
        }
        .task { await presenter.appeared() }
    }

    @ViewBuilder
    private func content(_ state: BoxDetailViewState) -> some View {
        switch state.content {
        case .loading:
            ProgressView()
        case .failed(let message):
            VStack(spacing: 12) {
                Text(message)
                    .font(.subheadline)
                    .foregroundStyle(Color.bfTextMuted)
                    .multilineTextAlignment(.center)
                Button("Try again") {
                    Task { await presenter.retryTapped() }
                }
                .buttonStyle(.borderedProminent)
                .tint(.bfAccent)
            }
            .padding(.horizontal, 32)
        case .loaded(let box):
            loaded(box)
        }
    }

    private func loaded(_ box: BoxDetailViewState.Loaded) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                ForEach(Array(box.pendingNotes.enumerated()), id: \.offset) { _, note in
                    Label(note, systemImage: "hand.wave")
                        .font(.subheadline)
                        .foregroundStyle(Color.bfAccent)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(12)
                        .background(Color.bfAccentSoft, in: .rect(cornerRadius: 10))
                }

                if let notice = presenter.viewState.notice {
                    Text(notice)
                        .font(.subheadline)
                        .foregroundStyle(Color.bfGreen)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(12)
                        .background(Color.bfGreenSoft, in: .rect(cornerRadius: 10))
                }

                if let url = box.imageURL {
                    AsyncImage(url: url) { image in
                        image.resizable().scaledToFill()
                    } placeholder: {
                        ProgressView().frame(maxWidth: .infinity)
                    }
                    .frame(height: 180)
                    .frame(maxWidth: .infinity)
                    .clipped()
                    .clipShape(.rect(cornerRadius: 12))
                }

                summary(box)

                // Top-level in the stack, where the proposed width is a real
                // number. `TagFlow` needs one to decide where to wrap, and a
                // box with six tags has to wrap.
                if !box.tags.isEmpty {
                    TagFlow(spacing: 6, lineSpacing: 6) {
                        ForEach(box.tags, id: \.self) { tag in
                            Text(tag)
                                .font(.caption.weight(.medium))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(Capsule().fill(Color.bfSurface2))
                                .foregroundStyle(Color.bfText)
                        }
                    }
                }

                if let message = box.emptyMessage {
                    Text(message)
                        .font(.subheadline)
                        .foregroundStyle(Color.bfTextMuted)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.top, 24)
                } else {
                    VStack(spacing: 0) {
                        ForEach(Array(box.items.enumerated()), id: \.element.id) { index, item in
                            if index > 0 {
                                Divider().background(Color.bfBorder)
                            }
                            itemRow(item)
                        }
                    }
                    .background(Color.bfSurface, in: .rect(cornerRadius: 12))
                    .overlay {
                        RoundedRectangle(cornerRadius: 12).stroke(Color.bfBorder, lineWidth: 1)
                    }

                    Text("Tap an item to take it or put it back.")
                        .font(.caption)
                        .foregroundStyle(Color.bfTextMuted)
                        .frame(maxWidth: .infinity, alignment: .center)
                }

                quickAdd(box.quickAdd)
            }
            .padding(20)
        }
    }

    /// Below the list, because that is where the next thing in the box goes.
    ///
    /// Always on the screen rather than behind a button: it is the most
    /// frequent thing anyone does to a box, and a sheet for it would be one
    /// tap of ceremony before every single item.
    private func quickAdd(_ state: BoxDetailViewState.QuickAdd) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                TextField(
                    InventoryCopy.quickAddPrompt,
                    text: Binding(
                        get: { state.name },
                        set: { presenter.draftNameChanged($0) }
                    )
                )
                .textFieldStyle(.plain)
                .disabled(state.isAdding)
                .onSubmit { Task { await presenter.addTapped() } }

                Stepper(
                    value: Binding(
                        get: { state.quantity },
                        set: { presenter.draftQuantityChanged(to: $0) }
                    ),
                    in: 1...999
                ) {
                    Text(state.quantityLabel)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(Color.bfTextMuted)
                        .monospacedDigit()
                }
                .fixedSize()
                .disabled(state.isAdding)
            }
            .padding(12)
            .background(Color.bfSurface, in: .rect(cornerRadius: 10))
            .overlay {
                RoundedRectangle(cornerRadius: 10).stroke(Color.bfBorder, lineWidth: 1)
            }

            Button {
                Task { await presenter.addTapped() }
            } label: {
                if state.isAdding {
                    ProgressView().controlSize(.small)
                        .frame(maxWidth: .infinity)
                } else {
                    Text(InventoryCopy.quickAddButton)
                        .frame(maxWidth: .infinity)
                }
            }
            .buttonStyle(.borderedProminent)
            .tint(.bfAccent)
            .disabled(!state.isAddEnabled)
        }
    }

    /// Name, count and tags on one item.
    ///
    /// A `Form`, like the box editor, because it is the same kind of thing at
    /// a smaller scale and the two should not look like different apps.
    private func itemSheet(_ sheet: BoxDetailViewState.ItemSheet) -> some View {
        NavigationStack {
            Form {
                Section("Item") {
                    TextField("Name", text: Binding(
                        get: { sheet.name },
                        set: { presenter.editNameChanged($0) }
                    ))
                    .disabled(sheet.isSaving)

                    Stepper(
                        value: Binding(
                            get: { sheet.quantity },
                            set: { presenter.editQuantityChanged(to: $0) }
                        ),
                        in: 1...999
                    ) {
                        HStack {
                            Text("Quantity")
                                .foregroundStyle(Color.bfText)
                            Spacer(minLength: 0)
                            Text(sheet.quantityLabel)
                                .font(.callout.weight(.medium))
                                .foregroundStyle(Color.bfTextMuted)
                                .monospacedDigit()
                        }
                    }
                    .disabled(sheet.isSaving)
                }

                Section("Tags") {
                    if !sheet.tags.isEmpty {
                        TagFlow(spacing: 6, lineSpacing: 6) {
                            ForEach(sheet.tags) { tag in
                                Button {
                                    presenter.editTagRemoved(tag.label)
                                } label: {
                                    HStack(spacing: 4) {
                                        Text(tag.label)
                                            .font(.caption.weight(.medium))
                                        Image(systemName: "xmark")
                                            .font(.caption2)
                                            .foregroundStyle(Color.bfTextMuted)
                                    }
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 6)
                                    .background(Capsule().fill(Color.bfSurface2))
                                    .foregroundStyle(Color.bfText)
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("Remove tag \(tag.label)")
                            }
                        }
                        .padding(.vertical, 2)
                    }

                    if sheet.isTagFieldVisible {
                        HStack {
                            TextField(
                                InventoryCopy.tagFieldPrompt,
                                text: Binding(
                                    get: { sheet.tagDraft },
                                    set: { presenter.editTagDraftChanged($0) }
                                )
                            )
                            .autocorrectionDisabled()
                            .textInputAutocapitalization(.never)
                            .onSubmit { presenter.editTagCommitted() }

                            Button("Add tag") { presenter.editTagCommitted() }
                                .disabled(sheet.tagDraft.trimmed.isEmpty)
                        }
                        .disabled(sheet.isSaving)
                    } else if let note = sheet.tagLimitNote {
                        Text(note)
                            .font(.caption)
                            .foregroundStyle(Color.bfTextMuted)
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Color.bfBg)
            .navigationTitle("Edit item")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { presenter.dismissItemSheetTapped() }
                        .disabled(sheet.isSaving)
                }
                ToolbarItem(placement: .confirmationAction) {
                    if sheet.isSaving {
                        ProgressView().controlSize(.small)
                    } else {
                        Button("Save item") {
                            Task { await presenter.saveItemTapped() }
                        }
                        .disabled(!sheet.isSaveEnabled)
                    }
                }
            }
        }
    }

    private func moveSheet(_ sheet: BoxDetailViewState.MoveSheet) -> some View {
        NavigationStack {
            List {
                if sheet.isLoadingTargets {
                    HStack {
                        Spacer(minLength: 0)
                        ProgressView()
                        Spacer(minLength: 0)
                    }
                    .listRowBackground(Color.bfSurface)
                } else if let message = sheet.emptyMessage {
                    Text(message)
                        .font(.subheadline)
                        .foregroundStyle(Color.bfTextMuted)
                        .listRowBackground(Color.bfSurface)
                } else {
                    ForEach(sheet.targets) { target in
                        Button {
                            Task { await presenter.moveTargetTapped(target.id) }
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: target.symbol)
                                    .font(.title3)
                                    .foregroundStyle(Color.bfAccent)
                                    .frame(width: 28)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(target.name)
                                        .foregroundStyle(Color.bfText)
                                    if let detail = target.detail {
                                        Text(detail)
                                            .font(.caption)
                                            .foregroundStyle(Color.bfTextMuted)
                                    }
                                }
                                Spacer(minLength: 0)
                            }
                            .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                        .disabled(sheet.isMoving)
                        .listRowBackground(Color.bfSurface)
                    }
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(Color.bfBg)
            .navigationTitle(InventoryCopy.moveTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { presenter.dismissMoveTapped() }
                        .disabled(sheet.isMoving)
                }
            }
        }
    }

    private func nudgeSheet(_ sheet: BoxDetailViewState.NudgeSheet) -> some View {
        NavigationStack {
            Form {
                if let cooldown = sheet.cooldownNote {
                    Section {
                        Text(cooldown)
                            .font(.subheadline)
                            .foregroundStyle(Color.bfTextMuted)
                    }
                }
                Section("Add a note") {
                    TextField("Optional", text: Binding(
                        get: { sheet.message },
                        set: { presenter.nudgeMessageChanged($0) }
                    ), axis: .vertical)
                    .lineLimit(1...4)
                }
            }
            .scrollContentBackground(.hidden)
            .background(Color.bfBg)
            .navigationTitle(sheet.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { presenter.dismissNudgeTapped() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Ask") {
                        Task { await presenter.sendNudgeTapped() }
                    }
                    .disabled(!sheet.canSend)
                }
            }
        }
        .presentationDetents([.medium])
    }

    private func summary(_ box: BoxDetailViewState.Loaded) -> some View {
        HStack(spacing: 14) {
            Image(systemName: box.symbol)
                .font(.largeTitle)
                .foregroundStyle(Color.bfAccent)
                .frame(width: 56, height: 56)
                .background(Color.bfAccentSoft, in: .rect(cornerRadius: 12))

            VStack(alignment: .leading, spacing: 4) {
                Text(box.itemCount)
                    .font(.body.weight(.medium))
                    .foregroundStyle(Color.bfText)
                if let location = box.location {
                    Label(location, systemImage: "mappin.and.ellipse")
                        .font(.caption)
                        .foregroundStyle(Color.bfTextMuted)
                }
                if let taken = box.takenNote {
                    Text(taken)
                        .font(.caption)
                        .foregroundStyle(Color.bfAccent)
                }
            }
            Spacer(minLength: 0)
        }
    }

    private func itemRow(_ item: BoxDetailViewState.ItemRow) -> some View {
        Button {
            Task { await presenter.itemTapped(item.id) }
        } label: {
            HStack(spacing: 10) {
                if item.isBusy {
                    ProgressView().controlSize(.mini).frame(width: 14)
                } else {
                    Image(systemName: item.isTaken ? "circle.dashed" : "circle.fill")
                        .font(.caption2)
                        .foregroundStyle(item.isTaken ? Color.bfTextMuted : Color.bfGreen)
                        .frame(width: 14)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(item.name)
                        .foregroundStyle(item.isTaken ? Color.bfTextMuted : Color.bfText)
                        .strikethrough(item.isTaken, color: .bfTextMuted)

                    // A line of text rather than chips: this row is itself a
                    // button, and a wrapping layout nested in a button in a
                    // stack is the arrangement that drew nothing twice. The
                    // editor is where tags are chips, because there they are
                    // each tappable.
                    if let tagLine = item.tagLine {
                        Text(tagLine)
                            .font(.caption2)
                            .foregroundStyle(Color.bfTextMuted)
                    }
                }

                Spacer(minLength: 0)

                if let quantity = item.quantity {
                    Text(quantity)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(Color.bfTextMuted)
                }
            }
            .contentShape(.rect)
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
        }
        .buttonStyle(.plain)
        .disabled(item.isBusy)
        .accessibilityLabel(item.isTaken ? "\(item.name), taken" : item.name)
        .accessibilityHint(item.isTaken ? "Put it back" : "Take it")
        .contextMenu {
            // First, because it is the one people will come looking for: a
            // tap already takes the item, so there is no other way in.
            Button {
                presenter.editTapped(item.id)
            } label: {
                Label("Edit item", systemImage: "pencil")
            }
            if item.canAskBack {
                Button {
                    Task { await presenter.askBackTapped(item.id) }
                } label: {
                    Label("Ask for it back", systemImage: "hand.wave")
                }
            }
            // In the context menu rather than as a button on the row: the row
            // is already a button, and nesting one inside it is the
            // hit-testing coin toss this project keeps losing. A long press is
            // also the right weight for a thing done occasionally, next to a
            // tap that is done constantly.
            if item.canMove {
                Button {
                    Task { await presenter.moveTapped(item.id) }
                } label: {
                    Label(InventoryCopy.moveTitle, systemImage: "arrow.right.square")
                }
            }
        }
    }
}
