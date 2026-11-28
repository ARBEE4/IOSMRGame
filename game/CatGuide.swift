//
//  CatGuide.swift
//  game
//
//  The cat leads the player to a spot on the Go World map (a photo spot, an AED or a food place).
//    1. lead(to:) asks Apple Maps for a walking route (MKDirections, .walking); MainView draws it as an orange line.
//    2. Every time the player moves, playerMoved(to:) finds how far along the line the player is and puts the cat
//       CatGuideTuning.leadMeters further along. The cat never walks back, so it waits when the player stops.
//    3. Close to the spot (or to the end of the walkable route) → arrived: the cat sits on the spot with a heart.
//    4. Walked far away from the line → asks Apple for a new route (not too often: Apple limits how often apps can ask).
//  Also in this file: the cat on the map (CatGuidePinView), the bottom bar (CatGuideBar),
//  the 帶我去 button (CatLeadButton) and the bar for a tapped food place (CatLeadBar).
//

import SwiftUI       // views and colors
import MapKit        // MKDirections, MKRoute, MKPolyline, MKMapPoint, MKMapRect
import CoreLocation  // CLLocation, CLLocationCoordinate2D
import Observation   // @Observable

// ── All the numbers in one place (tune them after testing outside) ─────────────
enum CatGuideTuning {
    static let leadMeters: Double = 18               // how far ahead of you the cat walks
    static let arriveMeters: Double = 20             // this close to the spot (or the end of the route) = arrived
    static let offRouteMeters: Double = 40           // farther than this from the line = you walked away → new route
    static let rerouteWaitSeconds: Double = 30       // ask Apple for a new route at most once in this many seconds
    static let badAccuracyMeters: Double = 50        // GPS worse than this → don't decide "walked away" (it may be a GPS jump)
    static let walkingMetersPerSecond: Double = 1.3  // walking speed for "time left" if Apple gives no time (about 4.7 km/h)
}

// Where the cat should take you
struct GuideDestination {
    let name: String                                 // shown in the bottom bar, e.g. the AED place name
    let coordinate: CLLocationCoordinate2D           // where the spot is
}

// What the cat is doing now
enum GuideStatus: Equatable {
    case idle                                        // not leading
    case findingRoute                                // asking Apple Maps for the walking route
    case leading                                     // walking ahead of you
    case arrived                                     // you reached the spot
    case failed(String)                              // couldn't lead; the text tells the player why
}

// The cat's brain while it leads. MainView keeps one: @State private var guide = CatGuide()
@MainActor
@Observable
final class CatGuide {
    // ── Shown on the screen (SwiftUI redraws when these change) ──
    private(set) var status: GuideStatus = .idle                      // what the cat is doing
    private(set) var destination: GuideDestination? = nil             // where it is going (nil = nowhere)
    private(set) var routeLine: MKPolyline? = nil                     // the orange line on the map (nil = no line)
    private(set) var catCoordinate: CLLocationCoordinate2D? = nil     // where the cat is drawn (nil = no cat)
    private(set) var metersLeft: Double = 0                           // walking distance still to go
    private(set) var secondsLeft: Double = 0                          // walking time still to go

    // ── Only used inside (not on the screen, so SwiftUI doesn't need to watch them) ──
    @ObservationIgnored private var pathPoints: [MKMapPoint] = []     // the line as flat map points (easy to measure)
    @ObservationIgnored private var metersAtPoint: [Double] = []      // walking distance from the start of the line to each point
    @ObservationIgnored private var routeEnd: MKMapPoint? = nil       // where Apple's walking route ends (the nearest path to the spot)
    @ObservationIgnored private var catProgress: Double = 0           // how far along the line the cat is (m); never goes back
    @ObservationIgnored private var secondsPerMeter: Double = 1 / CatGuideTuning.walkingMetersPerSecond  // walking pace of this route
    @ObservationIgnored private var lastRouteRequest: Date = .distantPast  // when we last asked Apple for a route
    @ObservationIgnored private var isAskingForRoute: Bool = false    // waiting for Apple's answer right now?
    @ObservationIgnored private var requestNumber: Int = 0            // goes up on every request and on stop → old answers are ignored

    // The whole route with some space around it, so MainView can show all of it (nil = no route yet)
    var routeRect: MKMapRect? {
        if pathPoints.isEmpty {                                      // no route
            return nil
        }
        var minX = pathPoints[0].x                                   // start the box at the first point
        var maxX = pathPoints[0].x
        var minY = pathPoints[0].y
        var maxY = pathPoints[0].y
        for point in pathPoints {                                    // grow the box until it holds every point
            if point.x < minX {
                minX = point.x
            }
            if point.x > maxX {
                maxX = point.x
            }
            if point.y < minY {
                minY = point.y
            }
            if point.y > maxY {
                maxY = point.y
            }
        }
        let box = MKMapRect(x: minX, y: minY, width: maxX - minX, height: maxY - minY)
        // space around it: 30% of the route's size, but at least about 80 m (a short route is not zoomed in too much)
        let pointsFor80Meters = MKMapPointsPerMeterAtLatitude(pathPoints[0].coordinate.latitude) * 80
        var padX = box.size.width * 0.3
        var padY = box.size.height * 0.3
        if padX < pointsFor80Meters {
            padX = pointsFor80Meters
        }
        if padY < pointsFor80Meters {
            padY = pointsFor80Meters
        }
        return box.insetBy(dx: -padX, dy: -padY)                     // a negative inset makes the box bigger
    }

    // ── Start / stop ────────────────────────────────────────────────

    // Start leading you to a spot (MainView calls this from the 帶我去 buttons)
    func lead(to newDestination: GuideDestination) async {
        requestNumber += 1                                           // forget any older route request
        isAskingForRoute = false
        destination = newDestination                                 // where to go
        status = .findingRoute                                       // the bar shows 「貓咪在找路…」
        clearRoute()                                                 // remove an old line and cat
        LocationTracker.shared.setGuiding(true)                      // more exact GPS while the cat leads

        guard let here = LocationTracker.shared.lastLocation else {  // no position yet (no GPS, or location not allowed)
            fail("還不知道你在哪裡。請允許定位，或到戶外再試一次")
            return
        }

        let spot = CLLocation(latitude: newDestination.coordinate.latitude,
                              longitude: newDestination.coordinate.longitude)
        if here.distance(from: spot) <= CatGuideTuning.arriveMeters {  // you are already there
            arrive()
            return
        }

        await askForRoute(from: here)                                // ask Apple Maps for the walking route
    }

    // Stop leading (the 結束 / 好 button)
    func stop() {
        requestNumber += 1                                           // an answer still on its way will be ignored
        isAskingForRoute = false
        status = .idle                                               // the bar disappears
        destination = nil
        clearRoute()                                                 // the line and the cat disappear
        LocationTracker.shared.setGuiding(false)                     // back to battery-saving GPS
    }

    // ── Every GPS update ────────────────────────────────────────────

    // You moved (MainView calls this for every new GPS position)
    func playerMoved(to location: CLLocation) {
        if status != .leading {                                      // only while the cat is walking ahead
            return
        }
        guard let destination else {                                 // no destination
            return
        }
        guard let routeEnd else {                                    // no route yet
            return
        }
        if pathPoints.count < 2 {                                    // a line needs at least 2 points
            return
        }

        let player = MKMapPoint(location.coordinate)                 // you, as a flat map point

        // 1. Arrived? Close to the spot itself, or to the end of the walkable route
        let metersToSpot = player.distance(to: MKMapPoint(destination.coordinate))
        let metersToRouteEnd = player.distance(to: routeEnd)
        if metersToSpot <= CatGuideTuning.arriveMeters || metersToRouteEnd <= CatGuideTuning.arriveMeters {
            arrive()
            return
        }

        // 2. Where are you along the line, and how far are you from it?
        let nearest = nearestPointOnLine(to: player)
        let progress = nearest.meters                                // how far along the line you are
        let metersFromLine = nearest.distance                        // how far you are from the line

        // 3. Walked away from the line → ask for a new route (only with good GPS, and not too often)
        if metersFromLine > CatGuideTuning.offRouteMeters {
            var gpsIsGood = false
            if location.horizontalAccuracy >= 0 && location.horizontalAccuracy <= CatGuideTuning.badAccuracyMeters {
                gpsIsGood = true                                     // (a negative accuracy means the position is invalid)
            }
            let secondsSinceLastAsk = Date().timeIntervalSince(lastRouteRequest)
            if gpsIsGood && secondsSinceLastAsk >= CatGuideTuning.rerouteWaitSeconds && isAskingForRoute == false {
                Task {
                    await self.askForRoute(from: location)           // the old line stays until the new one arrives
                }
            }
        }

        // 4. The cat walks leadMeters ahead of you, but never back toward you (so it waits when you stop)
        let lineLength = metersAtPoint[metersAtPoint.count - 1]
        var wanted = progress + CatGuideTuning.leadMeters
        if wanted > lineLength {                                     // not past the end of the line
            wanted = lineLength
        }
        if wanted > catProgress {                                    // only forward
            catProgress = wanted
        }
        catCoordinate = coordinate(atMeters: catProgress)            // MainView moves the cat icon here

        // 5. What is left
        var left = lineLength - progress
        if left < 0 {
            left = 0
        }
        metersLeft = left
        secondsLeft = left * secondsPerMeter
    }

    // ── Asking Apple Maps ───────────────────────────────────────────

    // Ask Apple Maps for a walking route from `start` to the destination (needs internet)
    private func askForRoute(from start: CLLocation) async {
        guard let destination else {
            return
        }
        requestNumber += 1                                           // this request's number
        let myNumber = requestNumber
        isAskingForRoute = true
        lastRouteRequest = Date()

        let request = MKDirections.Request()
        request.source = mapItem(at: start.coordinate)               // from you
        request.destination = mapItem(at: destination.coordinate)    // to the spot
        request.transportType = .walking                             // a walking route (paths, crossings)

        do {
            let response = try await MKDirections(request: request).calculate()  // ask Apple and wait for the answer
            if myNumber != requestNumber {                           // stopped, or a newer request started meanwhile
                return                                               // → this answer is old, ignore it
            }
            isAskingForRoute = false
            if let route = response.routes.first {                   // Apple's best walking route
                use(route)                                           // turn it into the cat's line
                status = .leading                                    // the cat starts walking
                if let here = LocationTracker.shared.lastLocation {  // put the cat on the new line right away
                    playerMoved(to: here)
                } else {
                    playerMoved(to: start)
                }
            } else if status == .findingRoute {                      // no route at all on the first try
                fail("找不到走路過去的路線")
            }
        } catch {
            if myNumber != requestNumber {                           // old request → ignore
                return
            }
            isAskingForRoute = false
            print("⚠️ Route error: \(error.localizedDescription)")    // see Xcode's console
            if status == .findingRoute {                             // the first route failed → tell the player
                fail("找不到走路的路線（要有網路，或目的地太遠）")
            }
            // if a new route failed while leading, the old line stays and we try again later
        }
    }

    // Turn Apple's route into the line the cat walks on
    private func use(_ route: MKRoute) {
        guard let destination else {
            return
        }
        var points: [MKMapPoint] = []
        let polyline = route.polyline                                // Apple's line
        let routePoints = polyline.points()                          // its points (a C array)
        for index in 0..<polyline.pointCount {
            points.append(routePoints[index])
        }

        let spot = MKMapPoint(destination.coordinate)
        if let last = points.last {
            routeEnd = last                                          // the end of the walkable route
            if last.distance(to: spot) > 3 {                         // the route stops a bit away from the spot (e.g. inside a park)
                points.append(spot)                                  // → the last bit goes straight to the spot
            }
        } else {                                                     // (Apple always gives points; just in case)
            routeEnd = spot
            points.append(spot)
        }

        // walking distance from the start of the line to each point
        var meters: [Double] = []
        var total: Double = 0
        for index in 0..<points.count {
            if index > 0 {
                total += points[index - 1].distance(to: points[index])
            }
            meters.append(total)
        }

        pathPoints = points
        metersAtPoint = meters
        routeLine = MKPolyline(points: points, count: points.count)  // the orange line MainView draws
        catProgress = 0                                              // the cat starts again at the start of the new line

        if route.distance > 0 && route.expectedTravelTime > 0 {
            secondsPerMeter = route.expectedTravelTime / route.distance   // Apple's walking pace for this route
        } else {
            secondsPerMeter = 1 / CatGuideTuning.walkingMetersPerSecond
        }
    }

    // ── Line math (map points are flat, so this is simple geometry) ─────────

    // The point on the line nearest to you: how far along the line it is, and how far you are from it (both in meters)
    private func nearestPointOnLine(to player: MKMapPoint) -> (meters: Double, distance: Double) {
        var bestMeters: Double = 0
        var bestDistance = Double.greatestFiniteMagnitude
        for index in 0..<(pathPoints.count - 1) {                    // every piece of the line: a → b
            let a = pathPoints[index]
            let b = pathPoints[index + 1]
            let dx = b.x - a.x
            let dy = b.y - a.y
            let lengthSquared = dx * dx + dy * dy
            var t: Double = 0                                        // 0 = at a, 1 = at b
            if lengthSquared > 0 {
                t = ((player.x - a.x) * dx + (player.y - a.y) * dy) / lengthSquared  // project you onto this piece
                if t < 0 {                                           // stay on this piece
                    t = 0
                }
                if t > 1 {
                    t = 1
                }
            }
            let nearest = MKMapPoint(x: a.x + dx * t, y: a.y + dy * t)
            let distance = player.distance(to: nearest)
            if distance < bestDistance {                             // nearer than the pieces before
                bestDistance = distance
                bestMeters = metersAtPoint[index] + a.distance(to: nearest)
            }
        }
        return (bestMeters, bestDistance)
    }

    // The place that is `meters` along the line
    private func coordinate(atMeters meters: Double) -> CLLocationCoordinate2D {
        for index in 0..<(pathPoints.count - 1) {
            let startMeters = metersAtPoint[index]
            let endMeters = metersAtPoint[index + 1]
            if meters <= endMeters {                                 // it is on this piece
                let pieceLength = endMeters - startMeters
                var t: Double = 0
                if pieceLength > 0 {
                    t = (meters - startMeters) / pieceLength
                }
                if t < 0 {
                    t = 0
                }
                if t > 1 {
                    t = 1
                }
                let a = pathPoints[index]
                let b = pathPoints[index + 1]
                let point = MKMapPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t)
                return point.coordinate
            }
        }
        return pathPoints[pathPoints.count - 1].coordinate           // past the end → at the spot
    }

    // ── Small helpers ───────────────────────────────────────────────

    // You reached the spot
    private func arrive() {
        status = .arrived                                            // the bar shows 「到了！喵～」
        if let destination {
            catCoordinate = destination.coordinate                   // the cat sits on the spot (with a heart)
        }
        metersLeft = 0
        secondsLeft = 0
        LocationTracker.shared.setGuiding(false)                     // back to battery-saving GPS
    }

    // Couldn't lead; `reason` is shown to the player
    private func fail(_ reason: String) {
        status = .failed(reason)
        clearRoute()
        LocationTracker.shared.setGuiding(false)
    }

    // Remove the line and the cat
    private func clearRoute() {
        routeLine = nil
        catCoordinate = nil
        pathPoints = []
        metersAtPoint = []
        routeEnd = nil
        catProgress = 0
        metersLeft = 0
        secondsLeft = 0
    }

    // A map item for a place. MKPlacemark works on every iOS version this app supports (iOS 18+);
    // iOS 26 marks it as old, and MKMapItem(location:address:) can replace it once the app needs iOS 26.
    private func mapItem(at coordinate: CLLocationCoordinate2D) -> MKMapItem {
        let placemark = MKPlacemark(coordinate: coordinate)
        return MKMapItem(placemark: placemark)
    }
}

// ── The cat on the map ──────────────────────────────────────────────
struct CatGuidePinView: View {
    let hasArrived: Bool                                             // true → a heart pops up (you reached the spot)
    @State private var isHopping = false                             // flips once when the cat appears → the hop repeats forever

    var body: some View {
        Image(systemName: "cat.fill")                                // Apple's built-in cat icon
            .font(.system(size: 20, weight: .bold))
            .foregroundStyle(.white)                                 // white cat
            .frame(width: 40, height: 40)
            .background(Circle().fill(Color.orange))                 // on an orange circle (same color as the route line)
            .overlay(Circle().stroke(Color.white, lineWidth: 3))     // white ring, easy to see on the map
            .shadow(radius: 3)
            .overlay(alignment: .top) {                              // the heart above the cat
                if hasArrived {
                    Image(systemName: "heart.fill")
                        .font(.system(size: 16))
                        .foregroundStyle(.red)
                        .offset(y: -18)                              // a little above the circle
                }
            }
            .offset(y: hopOffset)                                    // hop up and down
            .animation(.easeInOut(duration: 0.4).repeatForever(autoreverses: true), value: isHopping)
            .onAppear {                                              // the cat just appeared
                isHopping = true                                     // → start hopping
            }
    }

    // 4 points up while hopping
    private var hopOffset: CGFloat {
        if isHopping {
            return -4
        } else {
            return 0
        }
    }
}

// ── The bar at the bottom while the cat leads ─────────────────────────
struct CatGuideBar: View {
    let guide: CatGuide                                              // what the cat is doing (SwiftUI redraws when it changes)
    let onClose: () -> Void                                          // the 結束 / 好 button

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "cat.fill")                            // small cat on the left
                .font(.title2)
                .foregroundStyle(.orange)
            VStack(alignment: .leading, spacing: 2) {
                Text(placeText)                                      // 「貓咪帶你去：○○」
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Text(mainText)                                       // 「還有 350 公尺・約 5 分鐘」
                    .font(.headline)
                if guide.status == .leading {                        // safety reminder while walking
                    Text("注意路況，過馬路時別看手機")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 0)                                     // push the button to the right
            Button(buttonTitle, action: onClose)                     // 結束 (while leading) or 好 (after)
                .buttonStyle(.borderedProminent)
                .tint(.orange)
        }
        .padding(12)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))  // frosted card on top of the map
        .shadow(radius: 3)
        .padding(.horizontal, 16)                                    // a little space from the screen edges
    }

    // Top line: where the cat is taking you
    private var placeText: String {
        var name = "目的地"
        if let destination = guide.destination {
            if destination.name.isEmpty == false {
                name = destination.name
            }
        }
        return "貓咪帶你去：\(name)"
    }

    // Main line: what is happening now
    private var mainText: String {
        switch guide.status {
        case .idle:
            return ""
        case .findingRoute:
            return "貓咪在找路…"
        case .leading:
            return "還有 \(distanceText)・約 \(minutesLeft) 分鐘"
        case .arrived:
            return "到了！喵～"
        case .failed(let reason):
            return reason
        }
    }

    // 「350 公尺」 or 「1.2 公里」
    private var distanceText: String {
        let meters = guide.metersLeft
        if meters >= 1000 {
            return String(format: "%.1f 公里", meters / 1000)
        } else {
            return "\(Int(meters.rounded())) 公尺"
        }
    }

    // Minutes left, at least 1
    private var minutesLeft: Int {
        let minutes = Int((guide.secondsLeft / 60).rounded())
        if minutes < 1 {
            return 1
        } else {
            return minutes
        }
    }

    // 結束 while finding the route or leading; 好 after arriving or failing
    private var buttonTitle: String {
        if guide.status == .findingRoute || guide.status == .leading {
            return "結束"
        } else {
            return "好"
        }
    }
}

// ── The 帶我去 button (AED sheet, photo viewer, food bar) ─────────────────
struct CatLeadButton: View {
    let action: () -> Void                                           // what to do when tapped (MainView starts the guide)

    var body: some View {
        Button(action: action) {
            Label("帶我去", systemImage: "cat.fill")
                .font(.headline)
                .foregroundStyle(.white)
                .padding(.horizontal, 18)
                .padding(.vertical, 10)
                .background(Color.orange, in: Capsule())             // orange capsule, same color as the route
                .shadow(radius: 2)
        }
    }
}

// ── The bar for a food place you tapped (Apple's own place card can't hold our button) ─────
struct CatLeadBar: View {
    let title: String                                                // the place name
    let onLead: () -> Void                                           // 帶我去 tapped

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "fork.knife")                          // food icon
                .foregroundStyle(.orange)
            Text(title)
                .font(.headline)
                .lineLimit(1)
            Spacer(minLength: 0)                                     // push the button to the right
            CatLeadButton(action: onLead)
        }
        .padding(12)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
        .shadow(radius: 3)
        .padding(.horizontal, 16)
    }
}
