import Combine
import Foundation

@MainActor
final class StoriesViewModel: ObservableObject {
    @Published private(set) var index = 0
    @Published private(set) var progress = 0.0
    @Published private(set) var isFinished = false

    private let count: Int
    private let duration: TimeInterval = 10
    private var elapsed: TimeInterval = 0

    init(count: Int) {
        self.count = max(0, count)
        isFinished = count <= 0
    }

    func play() async {
        guard !isFinished, !Task.isCancelled else { return }
        var previous = Date()
        let ticks = Timer.publish(every: 0.05, on: .main, in: .common).autoconnect().values
        for await date in ticks {
            guard !Task.isCancelled else { return }
            advance(by: date.timeIntervalSince(previous))
            if isFinished { return }
            previous = date
        }
    }

    func next() {
        guard !isFinished else { return }
        guard index + 1 < count else {
            progress = 1
            isFinished = true
            return
        }
        index += 1
        resetProgress()
    }

    func previous() {
        guard !isFinished else { return }
        index = max(0, index - 1)
        resetProgress()
    }

    func advance(by interval: TimeInterval) {
        guard !isFinished, interval > 0, interval.isFinite else { return }
        elapsed += interval
        if elapsed >= duration {
            next()
        } else {
            progress = elapsed / duration
        }
    }

    private func resetProgress() {
        elapsed = 0
        progress = 0
    }
}
