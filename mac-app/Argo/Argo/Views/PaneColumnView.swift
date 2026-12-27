import SwiftUI

struct PaneColumnView: View {
    let windowNumber: Int
    let paneNumber: Int
    let items: [PaneItem]
    /// 이 pane 의 Claude Code 대화 진행 상태. 할 일 카드 색이 된다. 대화가 없으면 nil.
    var sessionState: SessionState?
    /// 이 pane 의 할 일과 같은 이름의 대화가 제안한 후속 작업. 할 일 카드 밑에 카드로 나열한다.
    var subTasks: [SubTask] = []
    var onCompleteSubTask: ((SubTask) -> Void)?
    var onComplete: ((PaneItem) -> Void)?
    var onRemovePane: ((PaneItem) -> Void)?
    var onDrop: ((PaneItem, Int) -> Void)?
    var onDuplicate: ((PaneItem, Int) -> Void)?

    @State private var isTargeted = false

    var body: some View {
        VStack(spacing: 2) {
            if items.isEmpty {
                Text("pane \(paneNumber)")
                    .font(WB.caption)
                    .foregroundStyle(WB.textSecondary.opacity(0.6))
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 3)
            } else {
                ForEach(items) { item in
                    cardView(for: item)
                        .draggable(item.paneId + ":::" + item.title)
                }
            }
            if !subTasks.isEmpty {
                subTaskSection
            }
        }
        .padding(.horizontal, WB.Space.s1)
        .padding(.vertical, WB.Space.s1 / 2)
        .frame(maxWidth: .infinity)
        .background(isTargeted ? WB.primary.opacity(0.28) : Color.clear)
        .clipShape(WB.shape(WB.Radius.controlSm))
        .dropDestination(for: String.self) { droppedItems, _ in
            guard let payload = droppedItems.first,
                  let item = decode(payload) else { return false }
            if NSEvent.modifierFlags.contains([.command, .shift]) {
                onDuplicate?(item, paneNumber)
            } else {
                onDrop?(item, paneNumber)
            }
            return true
        } isTargeted: { targeted in
            isTargeted = targeted
        }
    }

    private func cardView(for item: PaneItem) -> some View {
        let colors = CardColors(state: sessionState)
        return HStack(spacing: 0) {
            CopyNameButton(text: item.title, colors: colors)
                .padding(.leading, WB.Space.s2)

            Spacer()

            Text(item.title)
                .font(WB.label)
                .foregroundColor(colors.text)
                .lineLimit(1)

            Spacer()

            Button {
                onComplete?(item)
            } label: {
                Text("완료")
                    .font(WB.captionStrong)
                    .foregroundColor(colors.completeText)
                    .padding(.horizontal, WB.Space.s2)
                    .padding(.vertical, WB.Space.s1 / 2)
                    .background(colors.completeFill)
                    .clipShape(WB.shape(WB.Radius.badge))
            }
            .buttonStyle(.plain)
            .padding(.trailing, WB.Space.s1)

            Button {
                onRemovePane?(item)
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundColor(colors.text)
                    .frame(width: 22, height: 22)
                    .background(colors.iconFill)
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)
            .padding(.trailing, WB.Space.s2)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 36)
        .background(colors.card)
        .clipShape(WB.shape(WB.Radius.controlSm))
    }

    /// 한 pane 에 한꺼번에 그리는 하위 작업 수. 넘치면 "+N개 더" 로 접는다(창이 끝없이 커지지 않게).
    private static let subTaskLimit = 8

    private var subTaskSection: some View {
        VStack(spacing: 2) {
            ForEach(subTasks.prefix(Self.subTaskLimit)) { task in
                SubTaskCard(task: task) { onCompleteSubTask?(task) }
            }
            if subTasks.count > Self.subTaskLimit {
                Text("+\(subTasks.count - Self.subTaskLimit)개 더")
                    .font(WB.caption)
                    .foregroundStyle(WB.textSecondary)
                    .padding(.vertical, WB.Space.s1)
            }
        }
        .padding(.top, WB.Space.s1)
    }

    private func decode(_ payload: String) -> PaneItem? {
        let parts = payload.components(separatedBy: ":::")
        guard parts.count == 2 else { return nil }
        return PaneItem(
            windowId: windowNumber, paneId: parts[0], title: parts[1],
            parentName: nil, parentType: nil
        )
    }
}

/// 진행 상태별 할 일 카드 색. 면 색은 웹 현황판(`TerminalStatus.tsx` 의 `STATE_STYLE`)과 같다:
/// 진행 중 primary, 백그라운드 실행 짙은 회색, 응답 필요 warning, 완료·대화 없음 흰 카드.
private struct CardColors {
    let card: Color
    let text: Color
    let iconFill: Color
    let completeFill: Color
    let completeText: Color

    init(state: SessionState?) {
        switch state {
        case .running:
            card = WB.primary
            text = WB.onPrimary
        case .background:
            card = WB.textSecondary
            text = WB.background
        case .waiting:
            card = WB.warning
            text = WB.background
        case .done, nil:
            card = WB.surface
            text = WB.textPrimary
        }
        iconFill = card == WB.surface ? WB.fillSubtle : text.opacity(0.16)
        // primary 카드 위의 primary 버튼은 묻히므로 색을 뒤집는다.
        completeFill = state == .running ? WB.onPrimary : WB.primary
        completeText = state == .running ? WB.primary : WB.onPrimary
    }
}

/// 할 일 카드의 이름 복사 버튼. 오른쪽 닫기 버튼과 같은 원형이고, 복사하면 잠깐 체크 아이콘으로 바뀐다.
private struct CopyNameButton: View {
    let text: String
    let colors: CardColors

    @State private var copied = false

    var body: some View {
        Button {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(text, forType: .string)
            copied = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { copied = false }
        } label: {
            Image(systemName: copied ? "checkmark" : "doc.on.doc")
                .font(.system(size: 10, weight: .bold))
                .foregroundColor(colors.text)
                .frame(width: 22, height: 22)
                .background(colors.iconFill)
                .clipShape(Circle())
        }
        .buttonStyle(.plain)
        .help("이름 복사")
    }
}

/// 하위 작업 카드 하나: 디자인 시스템의 Compact Card(안쪽 여백 4, 모서리 12) 안에
/// 내용과 Compact Button(높이 32, 모서리 8) 둘 — 이름 복사(Icon)·완료(Tertiary). 줄마다 반복되는 버튼이라 Primary 를 쓰지 않는다.
/// 복사하면 잠깐 체크 아이콘으로 바뀐다.
private struct SubTaskCard: View {
    let task: SubTask
    let onComplete: () -> Void

    @State private var copied = false

    var body: some View {
        HStack(spacing: WB.Space.s2) {
            Text(task.text)
                .font(WB.label)
                .foregroundColor(WB.textPrimary)
                .lineLimit(2)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.leading, WB.Space.s2)

            HStack(spacing: WB.Space.s1) {
                Button(action: copy) {
                    Image(systemName: copied ? "checkmark" : "doc.on.doc")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(WB.textPrimary)
                        .frame(width: WB.compactControl, height: WB.compactControl)
                        .background(WB.fillSubtle)
                        .clipShape(WB.shape(WB.Radius.compactControl))
                }
                .buttonStyle(.plain)
                .help("내용 복사")

                Button(action: onComplete) {
                    Text("완료")
                        .font(WB.label)
                        .foregroundColor(WB.textPrimary)
                        .padding(.horizontal, WB.Space.s3)
                        .frame(height: WB.compactControl)
                        .background(WB.fillSubtle)
                        .clipShape(WB.shape(WB.Radius.compactControl))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(WB.Space.s1)
        .frame(maxWidth: .infinity, minHeight: WB.compactControl + WB.Space.s1 * 2)
        .background(WB.surface)
        .clipShape(WB.shape(WB.Radius.compact))
    }

    private func copy() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(task.text, forType: .string)
        copied = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { copied = false }
    }
}
