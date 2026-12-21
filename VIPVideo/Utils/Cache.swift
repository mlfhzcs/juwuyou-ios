import UIKit

enum ImageCache {
    static let shared = NSCache<NSString, UIImage>()
}
