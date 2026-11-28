//
//  PhotoStore.swift
//  game
//
//  Saves, loads and deletes the photos taken in AR.
//  They live in the app's own folder (Documents/Photos), not the iPhone Photos app:
//  no permission popup, and the photos stay inside the game.
//  File name = the moment the photo was taken, in milliseconds (e.g. "1761315065123.jpg");
//  loadAll() reads the date back from that name.
//

import UIKit        // UIImage (the photo) and jpegData (turns it into file bytes)
import Foundation   // FileManager, URL, Date, Data
import CoreLocation // CLLocationCoordinate2D: where a photo was taken (Go World map)

// One photo in the album
struct AlbumPhoto: Identifiable {
    let url: URL          // where the photo file is on the iPhone
    let dateTaken: Date   // when it was taken (read back from the file name)
    var place: CLLocationCoordinate2D? = nil  // where it was taken (nil = unknown, e.g. photos from before the map)
    var id: URL { url }   // each file has its own path, so the path works as the id
}

// Where a photo was taken, saved next to the photo as "<same name>.json"
private struct PhotoPlaceFile: Codable {
    let latitude: Double   // north / south
    let longitude: Double  // east / west
}

// Saves, loads and deletes photos in the app's own folder (not the iPhone Photos app)
enum PhotoStore {
    // <the app's Documents folder>/Photos
    static let folderURL = URL.documentsDirectory.appending(path: "Photos", directoryHint: .isDirectory)

    // 1. Save one photo (and where it was taken, if known); returns true if the photo was saved
    static func save(_ image: UIImage, location: CLLocationCoordinate2D? = nil) -> Bool {
        // a. make sure the Photos folder exists (created on the first photo)
        do {                                                                                           // try something that can fail
            try FileManager.default.createDirectory(at: folderURL, withIntermediateDirectories: true)  // create the folder (no error if it's already there)
        } catch {                                                                                      // creating it failed
            return false                                                                               // no folder → can't save
        }

        // b. turn the picture into JPEG bytes
        let jpegData = image.jpegData(compressionQuality: 0.9)              // Data?: nil if it can't be converted
        if let data = jpegData {                                            // got the bytes?
            // c. file name = this moment in milliseconds, e.g. "1761315065123.jpg"
            let milliseconds = Int(Date.now.timeIntervalSince1970 * 1000)   // seconds since 1970 × 1000, no decimals
            let fileURL = folderURL.appending(path: "\(milliseconds).jpg")  // folder path + file name = the new file's path

            // d. write the bytes into that file
            do {                                                // try something that can fail
                try data.write(to: fileURL, options: .atomic)   // write the photo file in one piece
                savePlace(location, nextTo: fileURL)            // where it was taken → "<name>.json" (a spot on the Go World map)
                BondProgress.addMemory()                        // one more memory for the bond missions (BondProgress.swift)
                return true                                     // runs only if the write worked → saved
            } catch {                                           // the write failed
                return false                                    // e.g. iPhone storage is full
            }
        } else {                                                // no bytes
            return false                                        // couldn't turn the picture into JPEG
        }
    }

    // 2. Load every saved photo, newest first
    static func loadAll() -> [AlbumPhoto] {
        var photos: [AlbumPhoto] = []                                                                               // the list we fill and return

        // a. ask for every file in the Photos folder
        var fileURLs: [URL] = []                                                                                    // paths of the files found
        do {                                                                                                        // try something that can fail
            fileURLs = try FileManager.default.contentsOfDirectory(at: folderURL, includingPropertiesForKeys: nil)  // list the folder
        } catch {                                                                                                   // it failed
            return photos                                                                                           // no folder yet (no photo taken) → empty album
        }

        // b. turn each photo file into an AlbumPhoto
        for fileURL in fileURLs {                                                // one file at a time
            if fileURL.pathExtension == "jpg" {                                  // only our photo files
                let name = fileURL.deletingPathExtension().lastPathComponent     // "1761315065123.jpg" → "1761315065123"
                if let milliseconds = Double(name) {                             // is the name a number?
                    let date = Date(timeIntervalSince1970: milliseconds / 1000)  // milliseconds → seconds → Date
                    var photo = AlbumPhoto(url: fileURL, dateTaken: date)        // one album entry
                    photo.place = loadPlace(for: fileURL)                         // where it was taken (nil if unknown)
                    photos.append(photo)                                         // add it to the list
                }
            }
        }

        // c. newest first
        photos.sort { first, second in                  // "should first come before second?"
            return first.dateTaken > second.dateTaken   // yes, if first was taken later
        }
        return photos                                   // the finished list
    }

    // 3. Delete one photo file (for the album's delete button in Step 4)
    static func delete(_ photo: AlbumPhoto) {
        do {                                                   // try something that can fail
            try FileManager.default.removeItem(at: photo.url)  // delete the photo's file
        } catch {                                              // it failed
            // the file was already gone → nothing to do
        }
        let placeURL = photo.url.deletingPathExtension().appendingPathExtension("json")  // its place file "<name>.json"
        do {                                                   // delete the place file too
            try FileManager.default.removeItem(at: placeURL)
        } catch {
            // no place file (the photo had no location) → nothing to do
        }
    }

    // Save where a photo was taken as "<photo name>.json" next to the photo (nothing if unknown)
    private static func savePlace(_ location: CLLocationCoordinate2D?, nextTo photoURL: URL) {
        guard let location else {                                                  // place unknown (location not allowed, no GPS yet)
            return                                                                 // → this photo just won't be on the map
        }
        let placeFile = PhotoPlaceFile(latitude: location.latitude, longitude: location.longitude)  // the two numbers to save
        let placeURL = photoURL.deletingPathExtension().appendingPathExtension("json")             // "123.jpg" → "123.json"
        do {                                                                       // try something that can fail
            let data = try JSONEncoder().encode(placeFile)                         // → {"latitude":24.17,"longitude":120.64}
            try data.write(to: placeURL, options: .atomic)                         // write the small file
        } catch {
            print("⚠️ Couldn't save the photo's place: \(error.localizedDescription)")  // the photo itself is still saved
        }
    }

    // Read "<photo name>.json" back (nil = no place saved)
    private static func loadPlace(for photoURL: URL) -> CLLocationCoordinate2D? {
        let placeURL = photoURL.deletingPathExtension().appendingPathExtension("json")  // "123.jpg" → "123.json"
        do {                                                                       // try something that can fail
            let data = try Data(contentsOf: placeURL)                              // read the small file
            let placeFile = try JSONDecoder().decode(PhotoPlaceFile.self, from: data)  // turn it back into two numbers
            return CLLocationCoordinate2D(latitude: placeFile.latitude, longitude: placeFile.longitude)
        } catch {
            return nil                                                             // no file (or a broken one) → no place
        }
    }
}
