import Foundation
import UIKit

enum APIError: Error {
    case invalidURL
    case uploadFailed
    case noData
}

class APIService {
    static let shared = APIService()
    private let apiKey = "eff8042098e56fbd855dcdd570337f15"
    
    func uploadImage(_ image: UIImage) async throws -> String {
        guard let url = URL(string: "https://api.imgbb.com/1/upload?key=\(apiKey)") else {
            throw APIError.invalidURL
        }
        
        // 1. Сжимаем картинку до разумных пределов (ImgBB не любит гигантские файлы)
        guard let imageData = image.jpegData(compressionQuality: 0.5) else {
            throw APIError.uploadFailed
        }
        
        // 2. Создаем уникальный Boundary для Multipart запроса
        let boundary = "Boundary-\(UUID().uuidString)"
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        
        // 3. Формируем тело запроса (в бинарном виде, а не строковом)
        var body = Data()
        body.append("--\(boundary)\r\n".data(using: .utf8)!)
        body.append("Content-Disposition: form-data; name=\"image\"; filename=\"avatar.jpg\"\r\n".data(using: .utf8)!)
        body.append("Content-Type: image/jpeg\r\n\r\n".data(using: .utf8)!)
        body.append(imageData)
        body.append("\r\n--\(boundary)--\r\n".data(using: .utf8)!)
        
        request.httpBody = body
        
        // 4. Выполняем запрос
        let (data, response) = try await URLSession.shared.data(for: request)
        
        guard let httpResponse = response as? HTTPURLResponse, (200...299).contains(httpResponse.statusCode) else {
            print("❌ Ошибка сервера: \((response as? HTTPURLResponse)?.statusCode ?? 0)")
            throw APIError.uploadFailed
        }
        
        let uploadResponse = try JSONDecoder().decode(ImgBBResponse.self, from: data)
        
        if let directURL = uploadResponse.data?.url {
            return directURL
        } else {
            throw APIError.noData
        }
    }
}

struct ImgBBResponse: Codable {
    let data: ImgBBData?
    let success: Bool
}

struct ImgBBData: Codable {
    let url: String?
}
