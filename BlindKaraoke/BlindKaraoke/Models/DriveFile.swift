//
//  DriveFile.swift
//  BlindKaraoke
//
//  Created by Hamza Ahmad
//

import Foundation

nonisolated struct DriveFile: Decodable {
    let id: String
    let name: String
    let mimeType: String
}

nonisolated struct DriveFileListResponse: Decodable {
    let files: [DriveFile]
}
