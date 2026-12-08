//
//  DriveAPIClient.swift
//  BlindKaraoke
//
//  Created by Hamza Ahmad
//

import Foundation

class DriveAPIClient {
    private let apiKey = Secrets.googleAPIKey
    private let rootFolderID = Secrets.rootFolderID
    private let urlSession = URLSession.shared
    private let baseURL = "https://www.googleapis.com/drive/v3/files"

    // MARK: - Categories & Songs

    func fetchCategories(completionHandler: @escaping ([MusicCategory]?, Error?) -> Void) {
        let query = "'\(rootFolderID)' in parents and mimeType = 'application/vnd.google-apps.folder' and trashed = false"
        fetchFileList(query: query, extraItems: [URLQueryItem(name: "orderBy", value: "name")]) { files, error in
            let categories = files?.map { MusicCategory(id: $0.id, name: $0.name) }
            completionHandler(categories, error)
        }
    }

    func fetchSongs(categories: [MusicCategory], completionHandler: @escaping ([Song]?, Error?) -> Void) {
        let group = DispatchGroup()
        var allSongs: [Song] = []
        var firstError: Error?

        // Alle ausgewählten Ordner parallel abfragen.
        for category in categories {
            group.enter()
            let query = "'\(category.id)' in parents and trashed = false"
            fetchFileList(query: query, extraItems: [URLQueryItem(name: "pageSize", value: "1000")]) { files, error in
                if let files {
                    allSongs.append(contentsOf: self.createSongs(from: files, category: category))
                } else if firstError == nil {
                    firstError = error
                }
                group.leave()
            }
        }

        // Erst weitermachen, wenn alle Kategorien fertig geladen sind.
        group.notify(queue: .main) {
            if let firstError {
                completionHandler(nil, firstError)
            } else {
                completionHandler(allSongs, nil)
            }
        }
    }

    private func createSongs(from files: [DriveFile], category: MusicCategory) -> [Song] {
        var songs: [Song] = []
        for file in files where file.name.lowercased().hasSuffix(".m4a") {
            // Aus Artist__Title.m4a werden Artist und Titel.
            let fileName = file.name.replacingOccurrences(of: ".m4a", with: "", options: .caseInsensitive)
            let parts = fileName.components(separatedBy: "__")
            guard parts.count == 2 else { continue }
            songs.append(Song(id: file.id, artist: parts[0], title: parts[1],
                              audioFileID: file.id, category: category))
        }
        return songs
    }

    // MARK: - Lyrics

    func fetchLyrics(completionHandler: @escaping ([String: String]?, Error?) -> Void) {
        let cacheURL = FileManager.default.temporaryDirectory.appendingPathComponent("lyrics.json")

        // Wenn die JSON schon am Handy liegt, sparen wir uns den Request.
        if FileManager.default.fileExists(atPath: cacheURL.path) {
            do {
                let data = try Data(contentsOf: cacheURL)
                let lyrics = try JSONDecoder().decode([String: String].self, from: data)
                #if DEBUG
                print("Using cached lyrics.json")
                #endif
                DispatchQueue.main.async { completionHandler(lyrics, nil) }
                return
            } catch {
                // Kaputter Cache? Löschen und neu laden.
                try? FileManager.default.removeItem(at: cacheURL)
            }
        }

        let query = "'\(rootFolderID)' in parents and name = 'lyrics.json' and trashed = false"
        fetchFileList(query: query) { files, error in
            if let error {
                completionHandler(nil, error)
                return
            }
            guard let fileID = files?.first?.id else {
                completionHandler(nil, URLError(.fileDoesNotExist))
                return
            }
            self.downloadLyricsJSON(fileID: fileID, cacheURL: cacheURL, completionHandler: completionHandler)
        }
    }

    private func downloadLyricsJSON(fileID: String, cacheURL: URL,
                                    completionHandler: @escaping ([String: String]?, Error?) -> Void) {
        guard let request = makeMediaRequest(fileID: fileID) else {
            DispatchQueue.main.async { completionHandler(nil, URLError(.badURL)) }
            return
        }

        urlSession.dataTask(with: request) { data, response, error in
            if let error {
                DispatchQueue.main.async { completionHandler(nil, error) }
                return
            }
            do {
                try Self.checkResponse(response, errorData: data, label: "Lyrics")
                guard let data else { throw URLError(.cannotDecodeContentData) }
                let lyrics = try JSONDecoder().decode([String: String].self, from: data)
                try data.write(to: cacheURL)
                #if DEBUG
                print("Loaded \(lyrics.count) lyrics")
                print("Lyrics saved at:", cacheURL.path)
                #endif
                DispatchQueue.main.async { completionHandler(lyrics, nil) }
            } catch {
                DispatchQueue.main.async { completionHandler(nil, error) }
            }
        }.resume()
    }

    // MARK: - Audio

    func downloadAudioFile(fileID: String, completionHandler: @escaping (URL?, Error?) -> Void) {
        let targetURL = FileManager.default.temporaryDirectory.appendingPathComponent("\(fileID).m4a")

        // Songs aus dem Cache nehmen, solange die Datei nicht leer ist.
        if FileManager.default.fileExists(atPath: targetURL.path) {
            do {
                let attributes = try FileManager.default.attributesOfItem(atPath: targetURL.path)
                if (attributes[.size] as? Int ?? 0) > 0 {
                    #if DEBUG
                    print("Using cached audio: \(targetURL.lastPathComponent)")
                    #endif
                    DispatchQueue.main.async { completionHandler(targetURL, nil) }
                    return
                }
                try FileManager.default.removeItem(at: targetURL)
            } catch {
                DispatchQueue.main.async { completionHandler(nil, error) }
                return
            }
        }

        guard let request = makeMediaRequest(fileID: fileID) else {
            DispatchQueue.main.async { completionHandler(nil, URLError(.badURL)) }
            return
        }

        // downloadTask speichert die Datei direkt auf der Festplatte
        urlSession.downloadTask(with: request) { temporaryURL, response, error in
            if let error {
                DispatchQueue.main.async { completionHandler(nil, error) }
                return
            }
            do {
                let errorData: Data?
                if let httpResponse = response as? HTTPURLResponse,
                   !(200..<300).contains(httpResponse.statusCode), let temporaryURL {
                    errorData = try? Data(contentsOf: temporaryURL)
                } else {
                    errorData = nil
                }
                try Self.checkResponse(response, errorData: errorData, label: "Audio")
                guard let temporaryURL else { throw URLError(.cannotCreateFile) }

                // Die temporäre Download-Datei muss vor Ende des Callbacks verschoben werden.
                try FileManager.default.moveItem(at: temporaryURL, to: targetURL)
                #if DEBUG
                print("Saved at:", targetURL.path)
                #endif
                DispatchQueue.main.async { completionHandler(targetURL, nil) }
            } catch {
                DispatchQueue.main.async { completionHandler(nil, error) }
            }
        }.resume()
    }

    // MARK: - Gemeinsame REST-Methoden

    // Egal ob Kategorien, Songs oder lyrics.json: Die Dateiliste kommt vom selben Endpoint.
    private func fetchFileList(query: String, extraItems: [URLQueryItem] = [],
                               completionHandler: @escaping ([DriveFile]?, Error?) -> Void) {
        let items = [URLQueryItem(name: "q", value: query),
                     URLQueryItem(name: "fields", value: "files(id,name,mimeType)")] + extraItems
        guard let request = makeRequest(path: baseURL, items: items) else {
            DispatchQueue.main.async { completionHandler(nil, URLError(.badURL)) }
            return
        }

        urlSession.dataTask(with: request) { data, response, error in
            if let error {
                DispatchQueue.main.async { completionHandler(nil, error) }
                return
            }
            do {
                try Self.checkResponse(response, errorData: data, label: "Files")
                guard let data else { throw URLError(.badServerResponse) }
                let files = try JSONDecoder().decode(DriveFileListResponse.self, from: data).files
                // SwiftUI-State wird später im Callback geändert, deshalb zurück zum Main Thread.
                DispatchQueue.main.async { completionHandler(files, nil) }
            } catch {
                DispatchQueue.main.async { completionHandler(nil, error) }
            }
        }.resume()
    }

    private func makeMediaRequest(fileID: String) -> URLRequest? {
        makeRequest(path: "\(baseURL)/\(fileID)", items: [URLQueryItem(name: "alt", value: "media")]) // Gibt Dateiinhalt zurück
    }

    private func makeRequest(path: String, items: [URLQueryItem]) -> URLRequest? {
        // URL zusammenabauen (standard get)
        var components = URLComponents(string: path)
        components?.queryItems = items
        guard let url = components?.url else { return nil }

        var request = URLRequest(url: url)
        request.setValue(apiKey, forHTTPHeaderField: "x-goog-api-key")
        if let bundleID = Bundle.main.bundleIdentifier {
            request.setValue(bundleID, forHTTPHeaderField: "X-Ios-Bundle-Identifier")
        }
        return request
    }

    // 2xx ist erfolgreich. Alles andere soll als Fehler zurückkommen.
    private nonisolated static func checkResponse(_ response: URLResponse?, errorData: Data?, label: String) throws {
        guard let httpResponse = response as? HTTPURLResponse else { throw URLError(.badServerResponse) }
        #if DEBUG
        print("\(label) HTTP status:", httpResponse.statusCode)
        if label == "Audio" {
            print("Content-Type:", httpResponse.value(forHTTPHeaderField: "Content-Type") ?? "unknown")
        }
        #endif
        guard (200..<300).contains(httpResponse.statusCode) else {
            #if DEBUG
            if let errorData, let text = String(data: errorData, encoding: .utf8) {
                print("Google response:", text)
            }
            #endif
            throw URLError(.badServerResponse)
        }
    }
}
