import Foundation
import AVFoundation
import Combine


class AudioPlayer: NSObject, ObservableObject, AVAudioPlayerDelegate {
    private var audioPlayer: AVAudioPlayer?
    @Published var isPlaying = false
    @Published var currentlyPlayingMessageId: String?

    func playMessage(base64String: String, messageId: String) {
        // Если уже играет это же сообщение — останавливаем
        if currentlyPlayingMessageId == messageId && isPlaying {
            stopPlayback()
            return
        }

        guard let audioData = Data(base64Encoded: base64String) else {
            print("❌ Ошибка декодирования Base64")
            return
        }

        do {
            // Настройка аудио-сессии для вывода звука
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
            try AVAudioSession.sharedInstance().setActive(true)

            audioPlayer = try AVAudioPlayer(data: audioData)
            audioPlayer?.delegate = self
            audioPlayer?.play()
            
            isPlaying = true
            currentlyPlayingMessageId = messageId
        } catch {
            print("❌ Ошибка воспроизведения: \(error.localizedDescription)")
        }
    }

    func stopPlayback() {
        audioPlayer?.stop()
        isPlaying = false
        currentlyPlayingMessageId = nil
    }

    func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        DispatchQueue.main.async {
            self.isPlaying = false
            self.currentlyPlayingMessageId = nil
        }
    }
}
