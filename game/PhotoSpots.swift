//
//  PhotoSpots.swift
//  game
//
//  Photo spots on the Go World map.
//    - Photos taken within PhotoSpotTuning.sameSpotMeters (30 m) of a spot's first photo belong to that spot,
//      so many photos at one place show as ONE spot instead of a pile.
//    - The spot's cover (its small photo on the map) is the newest photo, unless the player picked another one
//      with the 「選封面」 button (next to 帶我去 in the spot's sheet). The pick is saved in UserDefaults.
//    - Tapping a spot opens PhotoSpotSheet: all its photos in a grid, and the 帶我去 and 選封面 buttons.
//

import SwiftUI       // views
import CoreLocation  // CLLocation (distance in meters), CLLocationCoordinate2D

// ── The number in one place ──────────────────────────────────────────
enum PhotoSpotTuning {
    static let sameSpotMeters: Double = 30           // a photo this close to a spot's first photo joins that spot
}

// One spot on the map: all the photos taken at one place
struct PhotoSpot: Identifiable {
    let id: URL                                      // the first photo's file path (stays the same when new photos join)
    let coordinate: CLLocationCoordinate2D           // where the first photo here was taken (the spot doesn't move later)
    var photos: [AlbumPhoto]                         // every photo taken here, newest first
    var cover: AlbumPhoto                            // the photo shown on the map
}

// Builds the spots and remembers the covers the player picked
enum PhotoSpots {
    private static let pickedCoversKey = "photoSpots.pickedCovers"  // UserDefaults: file names of the photos picked as covers

    // Turn all photos into spots (photos without a saved place are left out)
    static func makeSpots(from photos: [AlbumPhoto]) -> [PhotoSpot] {
        var spots: [PhotoSpot] = []                                 // the spots we build
        for photo in photos.reversed() {                            // oldest first (PhotoStore gives newest first),
                                                                    // so the first photo at a place decides where the spot is
            guard let place = photo.place else {                    // no place saved (older photo, or location not allowed)
                continue                                            // → not on the map
            }
            let here = CLLocation(latitude: place.latitude, longitude: place.longitude)
            var joinedASpot = false
            for index in spots.indices {                            // every spot made so far
                let spotPlace = CLLocation(latitude: spots[index].coordinate.latitude,
                                           longitude: spots[index].coordinate.longitude)
                if here.distance(from: spotPlace) <= PhotoSpotTuning.sameSpotMeters {  // close enough (meters)
                    spots[index].photos.insert(photo, at: 0)        // join this spot; the newest stays first
                    joinedASpot = true
                    break                                           // one spot is enough
                }
            }
            if joinedASpot == false {                               // no spot near → a new spot here
                let newSpot = PhotoSpot(id: photo.id, coordinate: place, photos: [photo], cover: photo)
                spots.append(newSpot)
            }
        }

        // each spot's cover: the photo the player picked, or else the newest
        let picked = pickedCoverNames()
        for index in spots.indices {
            spots[index].cover = coverPhoto(of: spots[index].photos, picked: picked)
        }
        return spots
    }

    // 選封面: remember `photo` as the cover of `spot` (an older pick in the same spot is forgotten)
    static func setCover(_ photo: AlbumPhoto, in spot: PhotoSpot) {
        var picked = pickedCoverNames()
        for other in spot.photos {                                  // forget this spot's old pick
            picked.remove(other.url.lastPathComponent)
        }
        picked.insert(photo.url.lastPathComponent)                  // remember the new one, e.g. "1761315065123.jpg"
        UserDefaults.standard.set(Array(picked), forKey: pickedCoversKey)  // saved on the iPhone (stays after closing the app)
    }

    // The cover: a photo the player picked, if one is in this spot; otherwise the newest photo
    private static func coverPhoto(of photos: [AlbumPhoto], picked: Set<String>) -> AlbumPhoto {
        for photo in photos {                                       // newest first
            if picked.contains(photo.url.lastPathComponent) {       // the player picked this one
                return photo
            }
        }
        return photos[0]                                            // nothing picked → the newest
    }

    // The file names of every photo the player picked as a cover
    private static func pickedCoverNames() -> Set<String> {
        if let names = UserDefaults.standard.stringArray(forKey: pickedCoversKey) {  // saved before?
            return Set(names)
        } else {                                                    // never picked a cover
            return []
        }
    }
}

// ── The sheet when you tap a photo spot ────────────────────────────────
// All its photos (newest first), 帶我去, and 選封面 (tap 選封面, then tap a photo).
struct PhotoSpotSheet: View {
    let spot: PhotoSpot                                             // which spot
    let onLead: () -> Void                                          // 帶我去 tapped (MainView starts the cat guide)
    let onCoverChanged: () -> Void                                  // a new cover was picked (MainView reloads the map)

    @State private var pickedCoverID: URL? = nil                    // the cover picked in this sheet (nil = the spot's cover)
    @State private var viewingPhoto: AlbumPhoto?                    // the photo opened full screen (nil = none)
    @State private var isChoosingCover = false                      // true = 選封面 was tapped: the next photo tapped becomes the cover

    private let columns = [GridItem(.adaptive(minimum: 100), spacing: 4)]  // same grid as the album

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // title, dates and a hint
            VStack(alignment: .leading, spacing: 2) {
                Text("這裡的照片（\(spot.photos.count) 張）")            // e.g. 「這裡的照片（5 張）」
                    .font(.title3.bold())
                Text(dateRangeText)                                 // e.g. 「2026年11月20日 – 2026年11月24日」
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                if spot.photos.count > 1 {                          // only when there is a photo to choose
                    Text(hintText)                                  // how to change the picture on the map
                        .font(.caption)
                        .foregroundStyle(hintColor)                 // orange while choosing, grey otherwise
                }
            }
            .padding(.horizontal)
            .padding(.top, 20)

            // all the photos taken here
            ScrollView {
                LazyVGrid(columns: columns, spacing: 4) {
                    ForEach(spot.photos) { photo in                 // newest first
                        PhotoThumbnail(photo: photo, isSelected: false)  // the album's square (AlbumView.swift)
                            .overlay(alignment: .topLeading) {      // a star on the cover
                                if isCover(photo) {
                                    Image(systemName: "star.fill")
                                        .font(.caption)
                                        .foregroundStyle(.yellow)
                                        .padding(5)
                                        .background(Circle().fill(Color.black.opacity(0.45)))  // dark circle: the star shows on any photo
                                        .padding(4)
                                }
                            }
                            .overlay {                              // while choosing: an orange frame on every photo (they can be picked)
                                if isChoosingCover {
                                    Rectangle()
                                        .stroke(Color.orange, lineWidth: 3)
                                }
                            }
                            .onTapGesture {                         // a tap on a photo
                                if isChoosingCover {                // choosing a cover
                                    makeCover(photo)                // → this photo becomes the cover
                                } else {                            // normal
                                    viewingPhoto = photo            // → the photo full screen
                                }
                            }
                    }
                }
                .padding(.horizontal, 4)
            }

            HStack(spacing: 12) {                                   // the two buttons side by side
                CatLeadButton(action: onLead)                       // 帶我去 (CatGuide.swift)
                if spot.photos.count > 1 {                          // 選封面 only when there is a choice
                    Button {
                        isChoosingCover.toggle()                    // start choosing / cancel
                    } label: {
                        Label(coverButtonTitle, systemImage: "star")  // 「選封面」 or 「取消」
                            .font(.headline)
                            .foregroundStyle(.orange)               // orange text and star
                            .padding(.horizontal, 18)
                            .padding(.vertical, 10)
                            .overlay(Capsule().stroke(Color.orange, lineWidth: 2))  // orange outline (帶我去 is filled orange)
                            .contentShape(Capsule())                // the whole capsule can be tapped
                    }
                }
            }
            .frame(maxWidth: .infinity)                             // in the middle
            .padding(.bottom, 12)
        }
        .fullScreenCover(item: $viewingPhoto) { photo in            // the photo full screen
            PhotoViewer(photo: photo)                               // zoom, move, swipe down to close (PhotoViewer.swift)
        }
    }

    // Is this photo the cover?
    private func isCover(_ photo: AlbumPhoto) -> Bool {
        if let pickedCoverID {                                      // picked in this sheet just now
            return photo.id == pickedCoverID
        } else {                                                    // otherwise the spot's cover
            return photo.id == spot.cover.id
        }
    }

    // 選封面 mode: the tapped photo becomes the cover
    private func makeCover(_ photo: AlbumPhoto) {
        PhotoSpots.setCover(photo, in: spot)                        // remember it (see PhotoSpots above)
        pickedCoverID = photo.id                                    // move the star here
        isChoosingCover = false                                     // done choosing
        onCoverChanged()                                            // the map shows the new cover
    }

    // 「選封面」, or 「取消」 while choosing
    private var coverButtonTitle: String {
        if isChoosingCover {
            return "取消"
        } else {
            return "選封面"
        }
    }

    // The small hint under the dates
    private var hintText: String {
        if isChoosingCover {
            return "點一張照片，當作地圖上的封面"
        } else {
            return "按「選封面」可以換地圖上的照片"
        }
    }

    // Orange while choosing (easy to notice), grey otherwise
    private var hintColor: Color {
        if isChoosingCover {
            return .orange
        } else {
            return .secondary
        }
    }

    // 「2026年11月24日」 for one day, or 「2026年11月20日 – 2026年11月24日」
    private var dateRangeText: String {
        let newest = spot.photos[0].dateTaken.formatted(date: .long, time: .omitted)                    // the newest photo's day
        let oldest = spot.photos[spot.photos.count - 1].dateTaken.formatted(date: .long, time: .omitted)  // the oldest photo's day
        if newest == oldest {                                       // all taken on one day
            return newest
        } else {
            return "\(oldest) – \(newest)"
        }
    }
}
