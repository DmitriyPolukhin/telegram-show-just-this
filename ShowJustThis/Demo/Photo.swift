import UIKit

struct Photo {
    let id: String
    let file: String
    let author: String
    let time: String
    let caption: String?
    let description: String
    var album: String?

    var image: UIImage { UIImage(named: file)! }

    static let demo: [Photo] = {
        let friend = String(localized: "chat.friend")
        let walk = String(localized: "chat.album")
        return [
            Photo(id: "tulip", file: "dog-tulip.jpg", author: friend, time: "14:20", caption: nil, description: String(localized: "photo.tulip")),
            Photo(id: "sea", file: "dog-sea.jpg", author: friend, time: "14:22", caption: walk, description: String(localized: "photo.sea"), album: "walk"),
            Photo(id: "beach", file: "dog-beach.jpg", author: friend, time: "14:22", caption: walk, description: String(localized: "photo.beach"), album: "walk"),
            Photo(id: "ring", file: "ring.jpg", author: String(localized: "chat.you"), time: "14:31", caption: String(localized: "chat.ring"), description: String(localized: "photo.ring")),
        ]
    }()
}
