import Foundation
import Combine

@MainActor
final class UserSearchViewModel: ObservableObject {

    @Published var searchText: String = ""
    @Published private(set) var filteredChats: [Chat] = []

    private var allChats: [Chat] = []
    private var cancellables = Set<AnyCancellable>()

    init() {
        $searchText
            .debounce(for: .milliseconds(200), scheduler: RunLoop.main)
            .removeDuplicates()
            .sink { [weak self] text in
                self?.applySearch(text)
            }
            .store(in: &cancellables)
    }

    func setChats(_ chats: [Chat]) {
        self.allChats = chats
        applySearch(searchText)
    }

    private func applySearch(_ query: String) {
        guard !query.isEmpty else {
            filteredChats = allChats
            return
        }

        let q = query.lowercased()

        filteredChats = allChats
            .filter { chat in
                let name = (chat.chatName ?? "").lowercased()
                return name.contains(q)
            }
            .sorted { lhs, rhs in
                score(lhs, q) > score(rhs, q)
            }
    }

    private func score(_ chat: Chat, _ query: String) -> Int {
        let name = (chat.chatName ?? "").lowercased()

        if name == query { return 100 }
        if name.hasPrefix(query) { return 80 }
        if name.contains(query) { return 50 }
        return 0
    }
}
