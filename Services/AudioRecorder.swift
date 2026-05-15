import Foundation
import AVFoundation
import Combine

class AudioRecorder: NSObject, ObservableObject {
    private var audioRecorder: AVAudioRecorder?
    private var recordingSession: AVAudioSession = AVAudioSession.sharedInstance()
    
    func startRecording() {
        // 1. Сначала запрашиваем разрешение
        recordingSession.requestRecordPermission { [weak self] granted in
            guard granted else {
                print("❌ Доступ к микрофону запрещен")
                return
            }
            
            // 2. Выполняем настройку в главном потоке
            DispatchQueue.main.async {
                self?.setupAndStart()
            }
        }
    }
    
    private func setupAndStart() {
        let settings: [String: Any] = [
            AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
            AVSampleRateKey: 12000,
            AVNumberOfChannelsKey: 1,
            AVEncoderAudioQualityKey: AVAudioQuality.low.rawValue
        ]
        
        // Уникальное имя файла, чтобы избежать проблем с кешированием
        let audioFilename = getDocumentsDirectory().appendingPathComponent("recording.m4a")
        
        do {
            // Настройка категории: playAndRecord позволяет и записывать, и слушать
            try recordingSession.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker])
            try recordingSession.setActive(true)
            
            audioRecorder = try AVAudioRecorder(url: audioFilename, settings: settings)
            audioRecorder?.prepareToRecord()
            audioRecorder?.record()
            print("🎤 Запись началась")
        } catch {
            print("❌ Ошибка настройки записи: \(error.localizedDescription)")
        }
    }
    
    func stopRecording() -> Data? {
        guard let recorder = audioRecorder, recorder.isRecording else { return nil }
        
        recorder.stop()
        let url = recorder.url
        
        do {
            let data = try Data(contentsOf: url)
            print("✅ Файл успешно прочитан, размер: \(data.count) байт")
            return data
        } catch {
            print("❌ Ошибка чтения аудио данных: \(error.localizedDescription)")
            return nil
        }
    }
    
    private func getDocumentsDirectory() -> URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }
}
