//
//  MainView.swift
//  Main page user can play game.
//  Go World 地圖：從你的位置開始；同一個地方（30 公尺內）拍的 AR 照片變成一個圓點（點一下看這裡的所有照片）；
//  下方圓形貓咪按鈕 → 貓咪世界（GameView）；右上角房屋 → 首頁（ContentView）
//  照片點、AED、店家的「帶我去」→ 橘色走路路線 + 貓咪走在你前面帶路（CatGuide.swift）
//  左上角開關：AED、美食（只能開一個）、回憶（照片點，預設開）；貓咪帶路時，圓形貓咪按鈕先藏起來
//
//  Created by Kwan Chi Chung on 22/4/2026.
//

import SwiftUI       // 畫面
import UIKit         // UIImage（照片點的小照片）
import MapKit        // 地圖：Map、Annotation、UserAnnotation、MapCameraPosition
import CoreLocation  // CLLocationCoordinate2D（照片拍攝的位置）

// 照片點 PhotoSpot（同一個地方的照片）和點開後的照片頁 PhotoSpotSheet：在 PhotoSpots.swift

// 主畫面（Go World）：地圖 + 照片點 + 圓形貓咪按鈕
struct MainView: View {
    // 地圖鏡頭：一開始對準你的位置；還不知道位置（或不允許）→ 地圖自己決定看哪裡
    @State private var camera: MapCameraPosition = .userLocation(fallback: .automatic)
    @State private var spots: [PhotoSpot] = []          // 地圖上的照片點（30 公尺內拍的照片算同一個點）
    @State private var openedSpot: PhotoSpot?           // 點了哪個照片點 → 下方顯示這裡的所有照片（nil = 沒有）
    @State private var showAED = false                  // AED 按鈕：true = 顯示附近的 AED（預設關 → 地圖上沒有任何資訊）
    @State private var showFood = false                 // 美食按鈕：true = 顯示餐廳、咖啡廳、麵包店（預設關）
    @State private var showFoodRecognizer = false       // 食物辨識按鈕：true = 彈出食物辨識視窗
    @State private var allAEDs: [AED] = []              // 全台灣的 AED（第一次打開 AED 才讀，見 AEDStore.swift）
    @State private var aedLoadFinished = false          // AED 資料讀完了沒
    @State private var visibleRegion: MKCoordinateRegion?  // 地圖現在看到的範圍（只畫這個範圍裡的 AED）
    @State private var selectedAED: AED?                // 點了哪台 AED → 下方顯示詳細資料（nil = 沒有）
    @State private var selectedPlace: MapFeature?       // 點了哪間餐廳 / 咖啡廳 → 蘋果的店家資訊卡（nil = 沒有）
    @State private var guide = CatGuide()               // 貓咪帶路：路線、貓咪在哪、還有多遠（CatGuide.swift）
    @State private var drawAEDPins = false              // AED 圖釘要不要畫（關掉 AED 時，等淡出做完才變 false）
    @State private var aedPinsShown = false             // AED 圖釘看得見嗎（false → 淡出）
    @State private var showSpots = true                 // 回憶按鈕：true = 顯示照片點（預設開）
    @State private var drawSpotPins = true              // 照片點要不要畫（關掉回憶時，等淡出做完才變 false）
    @State private var spotPinsShown = true             // 照片點看得見嗎（false → 淡出）

    var body: some View {
        ZStack(alignment: .bottom) {                    // 地圖在下面，貓咪按鈕疊在底部
            // 地圖
            Map(position: $camera, selection: $selectedPlace) {  // 鏡頭由 camera 控制；點地圖上的店家 → selectedPlace
                UserAnnotation()                         // 你的位置（藍點）
                ForEach(shownSpots) { spot in            // 每一個照片點（回憶關掉、淡出做完後 = 一個都沒有）
                    Annotation("", coordinate: spot.coordinate) {   // 在這個地方放一個自訂的點（不顯示文字）
                        PhotoSpotView(photo: spot.cover, count: spot.photos.count, isShown: spotPinsShown)  // 封面小照片 + 右上角張數；回憶開關時淡入、淡出
                            .onTapGesture {                         // 點一下
                                openedSpot = spot                   // → 下方跳出這裡的所有照片
                            }
                    }
                }
                ForEach(visibleAEDs) { aed in            // 畫面範圍裡的 AED（打開 AED 按鈕才有）
                    Annotation("", coordinate: aed.coordinate) {
                        AEDPinView(isShown: aedPinsShown)  // 紅色 AED 圖示（AEDStore.swift）；AED 開關時淡入、淡出
                            .onTapGesture {              // 點一下
                                selectedAED = aed        // → 下方顯示這台 AED 的資料
                            }
                    }
                }
                if let line = guide.routeLine {          // 貓咪帶路中：橘色的走路路線
                    MapPolyline(line)
                        .stroke(.orange, style: StrokeStyle(lineWidth: 6, lineCap: .round, lineJoin: .round))  // 粗一點、圓頭
                }
                if let catPlace = guide.catCoordinate {  // 帶路的貓咪：走在你前面約 18 公尺
                    Annotation("", coordinate: catPlace, anchor: .center) {  // 貓咪的中心放在路線上
                        CatGuidePinView(hasArrived: guide.status == .arrived)   // 橘色圓形貓咪（到了會冒愛心）
                    }
                }
            }
            .mapControls {                               // 地圖上的小按鈕
                MapUserLocationButton()                  // 「回到我的位置」
                MapCompass()                             // 指北針（地圖轉動時出現）
                MapPitchToggle()                         // 2D / 3D 切換按鈕：點一下地圖就傾斜，3D 的山和建築才看得到
            }
            .mapStyle(currentMapStyle)                   // 3D 地圖；平常不顯示任何店家，打開「美食」才顯示吃的
            .mapFeatureSelectionAccessory(.callout)      // 點餐廳 / 咖啡廳 → 跳出蘋果的店家資訊卡（店名、營業時間、電話）
            .onMapCameraChange(frequency: .onEnd) { context in  // 地圖移動或縮放停下來時
                visibleRegion = context.region           // 記住現在看到的範圍（決定要畫哪些 AED）
            }
            .ignoresSafeArea(edges: .bottom)             // 地圖只往下延伸到螢幕最底；上面讓給導覽列（右上角房屋），地圖右上角的按鈕才不會被擋住

            // 底部（由上到下）：店家的「帶我去」、貓咪帶路的資訊、圓形貓咪按鈕
            VStack(spacing: 12) {
                if let place = selectedFoodPlace {       // 點了一間店（美食開著時）
                    CatLeadBar(title: placeName(place)) {    // 店名 +「帶我去」（CatGuide.swift）
                        startGuide(name: placeName(place), coordinate: place.coordinate)
                    }
                }
                if guide.status != .idle {               // 貓咪正在帶路（或剛到、找不到路）
                    CatGuideBar(guide: guide) {          // 還有多遠、「結束」/「好」（CatGuide.swift）
                        guide.stop()                     // 結束帶路：路線和貓咪消失
                    }
                }
                // 圓形貓咪按鈕：點了進入貓咪世界（GameView）。貓咪帶路時先藏起來；按「結束」或「好」結束帶路後再出現
                if guide.status == .idle {                   // 沒有在帶路
                    NavigationLink(destination: GameView()) {
                        Image(systemName: "pawprint.fill")            // 蘋果內建的貓咪圖示
                            .font(.system(size: 32))             // 圖示大小
                            .foregroundStyle(.white)             // 白色的貓
                            .frame(width: 72, height: 72)        // 圓的大小
                            .background(Circle().fill(Color.orange))  // 橘色圓形底（跟其他按鈕同色系）
                            .shadow(radius: 4)                   // 陰影，放在地圖上比較明顯
                    }
                }
            }
            .padding(.bottom, 20)                        // 離底部一點距離（在 Home 橫條上面）
        }
        .overlay(alignment: .topLeading) {               // 左上角：AED、美食、回憶三個開關 + 食物辨識按鈕
            VStack(alignment: .leading, spacing: 10) {
                MapToggleButton(title: "AED", systemImage: "cross.fill", color: .red, isOn: showAED) {
                    showAED.toggle()                     // 開 / 關 AED
                    if showAED {                         // AED 剛被打開
                        showFood = false                 // → 美食關掉（兩個不能同時開）
                    }
                }
                MapToggleButton(title: "美食", systemImage: "fork.knife", color: .orange, isOn: showFood) {
                    showFood.toggle()                    // 開 / 關 美食
                    if showFood {                        // 美食剛被打開
                        showAED = false                  // → AED 關掉（兩個不能同時開）
                    }
                }
                MapToggleButton(title: "回憶", systemImage: "photo.on.rectangle", color: .blue, isOn: showSpots) {
                    showSpots.toggle()                   // 開 / 關 照片點（跟 AED、美食分開，不會互相關掉）
                }
                Button {
                    showFoodRecognizer = true
                } label: {
                    Label("辨識", systemImage: "camera.viewfinder")
                        .labelStyle(FixedIconLabelStyle(iconWidth: 20))
                        .font(.subheadline.bold())
                        .frame(width: 72, alignment: .leading)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .foregroundStyle(.white)
                        .background(.green, in: Capsule())
                        .shadow(radius: 2)
                }
                if let hint = aedHint {                  // AED 開著卻畫不出來 → 告訴玩家原因
                    Text(hint)
                        .font(.footnote)
                        .padding(8)
                        .background(.thinMaterial, in: Capsule())
                }
            }
            .padding(12)
        }
        .task(id: showAED) {                             // AED 按鈕切換時執行
            if showAED && allAEDs.isEmpty {              // 打開 AED，而且還沒讀過資料
                aedLoadFinished = false
                allAEDs = await AEDStore.loadAllInBackground()  // 在背景讀全台灣的 AED（畫面不會卡）
                aedLoadFinished = true
            }
        }
        .onChange(of: showAED) { _, isOn in              // AED 按鈕開 / 關：圖釘淡入、淡出（跟美食的店家圖示一樣）
            if isOn {                                    // 打開
                drawAEDPins = true                       // 開始畫圖釘（每個圖釘出現時自己淡入，AEDStore.swift）
                aedPinsShown = true
            } else {                                     // 關掉
                aedPinsShown = false                     // 先讓圖釘淡出
                Task {
                    try? await Task.sleep(for: .seconds(AEDPinView.fadeSeconds))  // 等淡出做完（0.3 秒）
                    if showAED == false {                // 這段時間沒有又被打開
                        drawAEDPins = false              // 才真的把圖釘拿掉
                    }
                }
            }
        }
        .onChange(of: showSpots) { _, isOn in            // 回憶按鈕開 / 關：照片點淡入、淡出（跟 AED 一樣）
            if isOn {                                    // 打開
                drawSpotPins = true                      // 開始畫照片點（每個點出現時自己淡入）
                spotPinsShown = true
            } else {                                     // 關掉
                spotPinsShown = false                    // 先讓照片點淡出
                Task {
                    try? await Task.sleep(for: .seconds(AEDPinView.fadeSeconds))  // 等淡出做完（0.3 秒，跟 AED 一樣）
                    if showSpots == false {              // 這段時間沒有又被打開
                        drawSpotPins = false             // 才真的把照片點拿掉
                    }
                }
            }
        }
        .onChange(of: showFood) { _, isOn in             // 美食開 / 關
            if isOn == false {                           // 關掉了
                selectedPlace = nil                      // 店家資訊卡和「帶我去」也一起關掉
            }
        }
        .onChange(of: LocationTracker.shared.lastLocation) { _, newLocation in  // 你移動了（GPS 有新位置）
            if let newLocation {
                guide.playerMoved(to: newLocation)       // 貓咪往前走、算還有多遠、到了沒（CatGuide.swift）
            }
        }
        .sheet(item: $selectedAED) { aed in              // 點了 AED → 下方跳出詳細資料
            AEDDetailView(aed: aed, onLead: {            // （AEDStore.swift）；「帶我去」→ 貓咪帶你去這台 AED
                selectedAED = nil                        // 先關掉這個資料頁
                startGuide(name: aed.name, coordinate: aed.coordinate)  // 開始帶路
            })
                .presentationDetents([.medium])          // 半個螢幕高
        }
        .sheet(isPresented: $showFoodRecognizer) {       // 點了「辨識」→ 跳出食物辨識視窗
            FoodRecognitionSheet { recognizedFood in
                print("辨識到的食物：\(recognizedFood)")
            }
        }
        .onAppear {                                      // 這一頁出現時（第一次進來、從貓咪世界回來）
            LocationTracker.shared.start()               // 開始取得位置（第一次會問「允許取用位置？」）
            loadSpots()                                  // 讀照片點（剛剛可能在 AR 拍了新照片）
        }
        .sheet(item: $openedSpot) { spot in              // 點了照片點 → 下方跳出這裡的所有照片（PhotoSpots.swift）
            PhotoSpotSheet(spot: spot, onLead: {         // 「帶我去」→ 貓咪帶你去這個照片點
                openedSpot = nil                         // 先關掉這個頁面
                startGuide(name: spotPlaceName(spot), coordinate: spot.coordinate)  // 開始帶路
            }, onCoverChanged: {                         // 換了封面
                loadSpots()                              // → 地圖上的小照片也換
            })
                .presentationDetents([.medium, .large])  // 半個螢幕；往上拉可以變全螢幕
        }
        .navigationTitle("")                             // 不顯示標題（跟原本一樣）
        .navigationBarBackButtonHidden()                 // 不顯示返回鍵（跟原本一樣）
        // 右上角房屋圖示：點擊返回 ContentView（首頁）（跟原本一樣）
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {               // 右上角
                NavigationLink(destination: ContentView()) {        // pop up from right
                    Image(systemName: "house")                      // 房屋圖示
                        .font(.title2)
                        .foregroundColor(.accentColor)
                }
            }
        }
    }

    // 吃的店家種類（打開「美食」才顯示）
    private let foodCategories: [MKPointOfInterestCategory] = [.restaurant, .cafe, .bakery, .foodMarket]

    // 畫面上下超過這麼多緯度（約 5 公里）就不畫 AED：全台灣上萬台，拉太遠會畫不完
    private let maxAEDSpan: Double = 0.05

    // 地圖樣式：3D；美食關 → 不顯示任何店家；美食開 → 只顯示吃的
    private var currentMapStyle: MapStyle {
        if showFood {
            return .standard(elevation: .realistic, pointsOfInterest: .including(foodCategories))
        } else {
            return .standard(elevation: .realistic, pointsOfInterest: .excludingAll)
        }
    }

    // 現在要畫的照片點：回憶關掉、而且淡出做完了 → 一個都不畫
    private var shownSpots: [PhotoSpot] {
        if drawSpotPins {                                // 回憶開著（或還在淡出）
            return spots
        } else {                                         // 回憶關掉了
            return []
        }
    }

    // 現在要畫的 AED：只畫畫面範圍裡的，最多 150 台
    private var visibleAEDs: [AED] {
        if drawAEDPins == false {                                // AED 圖釘不用畫（AED 關著，而且淡出做完了）
            return []
        }
        guard let region = visibleRegion else {                  // 還不知道畫面範圍
            return []
        }
        if region.span.latitudeDelta > maxAEDSpan {              // 拉得太遠 → 不畫（左上角會提示放大）
            return []
        }
        let halfLat = region.span.latitudeDelta / 2              // 畫面中心到上、下邊的距離
        let halfLng = region.span.longitudeDelta / 2             // 畫面中心到左、右邊的距離
        var result: [AED] = []
        for aed in allAEDs {                                     // 每一台 AED
            let insideLat = abs(aed.lat - region.center.latitude) <= halfLat    // 上下在畫面裡？
            let insideLng = abs(aed.lng - region.center.longitude) <= halfLng   // 左右在畫面裡？
            if insideLat && insideLng {                          // 在畫面裡
                result.append(aed)
                if result.count >= 150 {                         // 夠多了，不再找
                    break
                }
            }
        }
        return result
    }

    // AED 開著卻畫不出來時的提示（nil = 不用提示）
    private var aedHint: String? {
        if showAED == false {                                    // AED 關著
            return nil
        }
        if aedLoadFinished == false {                            // 還在讀資料
            return "AED 資料讀取中…"
        }
        if allAEDs.isEmpty {                                     // 讀完了，但沒有資料
            return "還沒有 AED 資料（aed.json）"
        }
        if let region = visibleRegion, region.span.latitudeDelta > maxAEDSpan {  // 拉得太遠
            return "放大地圖，才會顯示附近的 AED"
        }
        return nil
    }

    // 點了哪間店（只算餐廳、咖啡廳這種「店家」；點到城市、區、山的名字不算）
    private var selectedFoodPlace: MapFeature? {
        guard let place = selectedPlace else {           // 沒有點任何東西
            return nil
        }
        if place.kind == .pointOfInterest {              // 是店家
            return place
        } else {                                         // 是城市、區、山的名字
            return nil
        }
    }

    // 店名（蘋果沒給名字 →「這間店」）
    private func placeName(_ place: MapFeature) -> String {
        if let title = place.title {                     // 有名字
            if title.isEmpty == false {
                return title
            }
        }
        return "這間店"
    }

    // 照片點的名字（用最新那張的日期），例如「2026年11月24日 拍照的地方（5 張）」
    private func spotPlaceName(_ spot: PhotoSpot) -> String {
        let day = spot.photos[0].dateTaken.formatted(date: .abbreviated, time: .omitted)   // 最新那張照片的日期
        if spot.photos.count > 1 {                       // 好幾張
            return "\(day) 拍照的地方（\(spot.photos.count) 張）"
        } else {                                         // 只有一張
            return "\(day) 拍照的地方"
        }
    }

    // 貓咪帶路：開始帶你去一個地方（照片點、AED、店家都用這個）
    private func startGuide(name: String, coordinate: CLLocationCoordinate2D) {
        selectedPlace = nil                              // 關掉蘋果的店家資訊卡
        let destination = GuideDestination(name: name, coordinate: coordinate)
        Task {
            await guide.lead(to: destination)            // 問蘋果地圖走路路線，貓咪開始帶路（CatGuide.swift）
            if let rect = guide.routeRect {              // 找到路線了
                withAnimation {
                    camera = .rect(rect)                 // 鏡頭移到看得到整條路線
                }
            }
        }
    }

    // 讀所有照片 → 30 公尺內拍的放在同一個點（PhotoSpots.swift）
    private func loadSpots() {
        let photos = PhotoStore.loadAll()                // 所有照片（新的在前面）
        spots = PhotoSpots.makeSpots(from: photos)       // 分成一個一個照片點，封面也選好（地圖會自己更新）
    }
}

// 地圖上的照片點：白框圓形小照片（封面）+ 右上角張數
struct PhotoSpotView: View {
    let photo: AlbumPhoto                                // 哪張照片（這個點的封面）
    var count: Int = 1                                   // 這個點有幾張照片（2 張以上 → 右上角顯示數字）
    var isShown: Bool = true                             // false → 淡出（回憶關掉時，MainView 等淡出做完才拿掉）
    @State private var image: UIImage?                   // 小張的照片（還沒讀好 = nil）
    @State private var hasAppeared = false               // 剛出現的那一下是 false → 淡入

    var body: some View {
        ZStack {
            Circle()
                .fill(Color.white)                       // 白色圓框
                .frame(width: 48, height: 48)
            if let image {                               // 小照片讀好了？
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()                      // 填滿圓形（多出來的切掉）
                    .frame(width: 42, height: 42)
                    .clipShape(Circle())                 // 剪成圓形
            } else {                                     // 還在讀
                Image(systemName: "camera.fill")         // 先顯示相機圖示
                    .foregroundStyle(.orange)
            }
        }
        .overlay(alignment: .topTrailing) {              // 右上角：這裡有幾張照片（2 張以上才顯示）
            if count > 1 {
                Text("\(count)")
                    .font(.caption2.bold())
                    .foregroundStyle(.white)             // 白色數字
                    .padding(.horizontal, 5)
                    .frame(minWidth: 20, minHeight: 20)  // 至少是一個小圓
                    .background(Capsule().fill(Color.orange))                // 橘色底（跟貓咪按鈕同色系）
                    .overlay(Capsule().stroke(Color.white, lineWidth: 1.5))  // 白邊，放在照片上看得清楚
                    .offset(x: 4, y: -4)                 // 往右上角外面一點
            }
        }
        .shadow(radius: 3)                               // 陰影，放在地圖上比較明顯
        .contentShape(Circle())                          // 只有圓形裡面能點（相簿那次的教訓：切掉的部分也會被點到）
        .opacity(currentOpacity)                         // 淡入、淡出時半透明
        .animation(.easeInOut(duration: AEDPinView.fadeSeconds), value: hasAppeared)  // 出現時慢慢淡入（跟 AED 一樣 0.3 秒）
        .animation(.easeInOut(duration: AEDPinView.fadeSeconds), value: isShown)      // 回憶關掉時慢慢淡出
        .onAppear {                                      // 這個點剛出現在地圖上
            hasAppeared = true                           // → 開始淡入
        }
        .task(id: photo.id) {                            // 出現時讀小照片；換了封面（photo 變了）會再讀一次
            if let full = UIImage(contentsOfFile: photo.url.path(percentEncoded: false)) {  // 讀照片檔
                let ratio = full.size.height / full.size.width                // 照片的高 ÷ 寬（直的照片 > 1）
                let smallSize = CGSize(width: 120, height: 120 * ratio)       // 寬 120，高照比例
                image = full.preparingThumbnail(of: smallSize)                // 做一張小的（省記憶體）
            }
        }
    }

    // 1 = 看得見，0 = 看不見（出現時淡入、回憶關掉時淡出）
    private var currentOpacity: Double {
        if hasAppeared && isShown {
            return 1
        } else {
            return 0
        }
    }
}

// 地圖左上角的開關按鈕（AED、美食）：開著 → 彩色底白字；關著 → 白底彩色字
struct MapToggleButton: View {
    let title: String           // 按鈕上的字，例如「AED」
    let systemImage: String     // 圖示名稱
    let color: Color            // 這個按鈕的顏色
    let isOn: Bool              // 現在是開還是關
    let action: () -> Void      // 點了要做什麼

    var body: some View {
        Button(action: action) {
            Label(title, systemImage: systemImage)
                .labelStyle(FixedIconLabelStyle(iconWidth: 20))  // 圖示放在一樣寬的格子裡（跟旅程、回憶一樣，CatDetailView.swift）
                .font(.subheadline.bold())
                .frame(width: 72, alignment: .leading)   // 每個按鈕裡面一樣寬 → AED、美食兩個按鈕一樣大
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .foregroundStyle(textColor)              // 字和圖示的顏色
                .background(backgroundColor, in: Capsule())  // 膠囊形的底
                .shadow(radius: 2)
        }
    }

    // 開著 → 白字；關著 → 彩色字
    private var textColor: Color {
        if isOn {
            return .white
        } else {
            return color
        }
    }

    // 開著 → 彩色底；關著 → 白底
    private var backgroundColor: Color {
        if isOn {
            return color
        } else {
            return .white
        }
    }
}

#Preview {
    NavigationStack {                                    // 包在 NavigationStack 裡，預覽才看得到右上角的房屋
        MainView()                                       // Go World 地圖頁
    }
}
