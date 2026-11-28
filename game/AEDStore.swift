//
//  AEDStore.swift
//  game
//
//  AEDs (automated external defibrillators) for the Go World map's AED button.
//  The data is Taiwan's government open data「AED location information」(衛生福利部, data.gov.tw dataset 12063),
//  converted once into aed.json inside the app (all of Taiwan). Update it by downloading a new file.
//  License: 政府資料開放授權條款 (Open Government Data License) – free, but the source must be shown (see AEDDetailView).
//

import SwiftUI       // views (AEDPinView, AEDDetailView)
import CoreLocation  // CLLocationCoordinate2D

// One AED. The names match the keys inside aed.json.
struct AED: Identifiable, Decodable {
    let id: String        // the AED's number (each one is different)
    let name: String      // 場所名稱, e.g. 逢甲大學
    let address: String   // 地址
    let place: String     // where it is inside, e.g. 一樓大廳服務台旁
    let hours: String     // when it can be used (open hours)
    let phone: String     // emergency contact phone
    let lat: Double       // latitude (north / south)
    let lng: Double       // longitude (east / west)

    // The position as MapKit wants it
    var coordinate: CLLocationCoordinate2D {
        return CLLocationCoordinate2D(latitude: lat, longitude: lng)
    }
}

// Reads aed.json from the app
enum AEDStore {
    // Read every AED (all of Taiwan). Empty list if the file isn't in the app yet or is broken.
    static func loadAll() -> [AED] {
        guard let url = Bundle.main.url(forResource: "aed", withExtension: "json") else {  // find aed.json inside the app
            print("⚠️ aed.json is not in the app yet")
            return []
        }
        do {                                                      // try something that can fail
            let data = try Data(contentsOf: url)                  // read the file
            let list = try JSONDecoder().decode([AED].self, from: data)  // turn it into [AED]
            return list
        } catch {
            print("⚠️ Couldn't read aed.json: \(error.localizedDescription)")
            return []
        }
    }

    // The same, but on a background thread, so the map doesn't freeze while reading a big file
    static func loadAllInBackground() async -> [AED] {
        let task = Task.detached(priority: .userInitiated) {     // work away from the main thread
            return loadAll()
        }
        return await task.value                                   // wait for the result
    }
}

// The red AED pin on the map
struct AEDPinView: View {
    static let fadeSeconds: Double = 0.3                          // how long fading in / out takes (about like Apple's food icons)
    var isShown: Bool = true                                      // false → fade out (MainView removes the pin after the fade)
    @State private var hasAppeared = false                        // false for a moment when the pin first appears → fade in

    var body: some View {
        Image(systemName: "cross.fill")                           // medical cross「+」
            .font(.system(size: 15, weight: .bold))
            .foregroundStyle(.white)                              // white icon
            .frame(width: 32, height: 32)
            .background(Circle().fill(Color.red))                 // on a red circle
            .overlay(Circle().stroke(Color.white, lineWidth: 2))  // white ring, easy to see on the map
            .shadow(radius: 2)
            .contentShape(Circle())                               // only the circle can be tapped
            .opacity(currentOpacity)                              // see-through while fading
            .animation(.easeInOut(duration: AEDPinView.fadeSeconds), value: hasAppeared)  // fade in smoothly
            .animation(.easeInOut(duration: AEDPinView.fadeSeconds), value: isShown)      // fade out (or back in) smoothly
            .onAppear {                                           // the pin just appeared on the map
                hasAppeared = true                                // → fade in
            }
    }

    // 1 = fully visible, 0 = invisible (fades in when the pin appears, fades out when AED is switched off)
    private var currentOpacity: Double {
        if hasAppeared && isShown {
            return 1
        } else {
            return 0
        }
    }
}

// The info sheet when you tap an AED
struct AEDDetailView: View {
    let aed: AED                                                  // which AED
    var onLead: (() -> Void)? = nil                               // 帶我去 button: what to do when tapped (nil = no button)

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(aed.name, systemImage: "cross.fill")       // place name with the AED icon
                .font(.title3.bold())
                .foregroundStyle(.red)
            infoRow(title: "放置位置", text: aed.place)             // where inside the place
            infoRow(title: "地址", text: aed.address)
            infoRow(title: "開放時間", text: aed.hours)
            infoRow(title: "電話", text: aed.phone)
            if let onLead {                                       // MainView gave a 帶我去 action (the Go World map)
                CatLeadButton(action: onLead)                     // the cat leads you to this AED (CatGuide.swift)
            }
            Spacer()
            Text("緊急時請先撥打 119。AED 資料可能不是最新的。")
                .font(.footnote.bold())
            Text("資料來源：衛生福利部「AED 位置資訊」（政府資料開放平臺，政府資料開放授權條款）")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // One line of info: grey title + text (an empty value shows 「—」)
    private func infoRow(title: String, text: String) -> some View {
        var shown = text                                          // what to show
        if text.isEmpty {                                         // no data?
            shown = "—"
        }
        return VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(shown)
                .font(.body)
        }
    }
}
