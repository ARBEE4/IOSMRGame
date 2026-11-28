//
//  PetARView.swift
//  AR with 3D cat model + hand-tracking pinch-and-drag control + Food Recognition & Dex
//

import SwiftUI
import RealityKit
import ARKit
import Combine
import simd
import CoreLocation  // 拍照時記下位置（LocationTracker 給的 CLLocation）

// AR 全螢幕畫面：顯示相機畫面，疊加可用手勢抓取移動的 3D 貓咪，並疊加手指追蹤視覺化圖層與食物投餵互動
struct PetARView: View {
    @Environment(\.dismiss) var dismiss  // 用於關閉此全螢幕畫面
    @State private var isLoading = true  // 是否顯示載入中畫面
    @State private var arSession = ARSession()  // 此畫面專用的 AR Session

    // build handtracker call HandTracking.swift
    private let tuning = HandTrackingTuning.standard
    @State private var tracker = HandTracker(tuning: .standard)
    // 重置用的計數器。用計數器而不是 Bool，就不需要在畫面更新中把旗標寫回 false。
    @State private var resetCounter = 0
    // 拍照用的計數器（和 resetCounter 同樣的做法）：數字一變，CatController 就拍一張 AR 畫面存進相簿
    @State private var photoCounter = 0
    // 餵食反應計數器：投餵食物時數字 +1，通知 CatController 讓 3D 貓咪做出開心坐下歪頭反應
    @State private var feedCounter = 0
    // 拍照時白色閃光的透明度：0 = 看不見，1 = 全白
    @State private var flashOpacity: Double = 0

    // 食物辨識與圖鑑視窗開關
    @State private var showFoodSheet = false
    // 目前正在 AR 畫面中飛向貓咪的食物（有值時會播放拋物線與愛心特效）
    @State private var activeFeedingFood: FoodDexEntry?
    // 觀察圖鑑狀態，在按鈕上顯示目前解鎖進度
    @ObservedObject private var dexStore = FoodDexStore.shared

    var body: some View {
        ZStack {
            // 第一層：AR 相機畫面 + 可用手勢抓取移動的 3D 貓咪
            ARViewWithCat(
                arSession: arSession,
                tracker: tracker,
                tuning: tuning,
                resetCounter: resetCounter,
                photoCounter: photoCounter,
                feedCounter: feedCounter
            )
            .ignoresSafeArea()
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .onAppear {
                // 顯示載入畫面 2.5 秒後自動隱藏（給模型載入時間）
                DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
                    isLoading = false
                }
            }
            .onDisappear {
                // 畫面關閉時暫停 AR Session、停止手部追蹤，釋放相機資源、避免背景繼續耗電
                arSession.pause()
                tracker.stop()
            }

            // 第二層：手指圓點視覺化（拇指／食指／捏合連線），獨立成一層避免拖慢 AR 畫面重繪
            GeometryReader { geo in
                FingerOverlay(tracker: tracker) // call function from handtracking
                    .onAppear { tracker.viewportSize = geo.size }
                    .onChange(of: geo.size) { _, newSize in tracker.viewportSize = newSize }
            }
            .ignoresSafeArea()

            // 第三層：AR 食物觸發動畫（辨識並投餵食物時，食物飛向貓咪並爆出愛心與能量橫幅）
            if let feedingFood = activeFeedingFood {
                ARFoodTriggerOverlay(food: feedingFood) {
                    activeFeedingFood = nil
                }
            }

            // 第四層：載入中畫面：顯示轉圈動畫與文字
            if isLoading {
                VStack(spacing: 20) {
                    ProgressView()
                        .scaleEffect(1.5)
                        .tint(.white)

                    Text("Loading AR with Cat...")
                        .foregroundColor(.white)
                        .font(.system(.body, design: .rounded))
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color.black)
            }

            // 第五層：頂部關閉／食物圖鑑按鈕列 ＋ 底部 Reset Cat／拍照按鈕列
            VStack {
                HStack {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.largeTitle)
                            .foregroundColor(.white)
                            .padding()
                            .shadow(radius: 3)
                    }

                    Spacer()

                    // 右上角：開啟「食物辨識 & 美食收集圖鑑」按鈕
                    Button {
                        showFoodSheet = true
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "fork.knife.circle.fill")
                                .font(.title3)
                            Text("食物圖鑑 (\(dexStore.unlockedTotalCount)/\(dexStore.entries.count))")
                                .font(.subheadline.bold())
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(.ultraThinMaterial, in: Capsule())
                        .foregroundColor(.primary)
                        .shadow(radius: 3)
                    }
                    .padding(.trailing, 16)
                }

                Spacer()

                // 底部按鈕列：Reset Cat、投餵辨識、拍照
                HStack(spacing: 12) {
                    // 捏合抓不到貓咪、或貓咪被拖到畫面外時，用這顆按鈕把牠放回鏡頭正前方
                    Button("Reset Cat") {
                        resetCounter += 1   // 數字一變，CatController 就會把貓咪放回鏡頭正前方
                    }
                    .padding(.horizontal, 22)
                    .padding(.vertical, 14)
                    .background(Color.orange)
                    .foregroundColor(.white)
                    .cornerRadius(14)
                    .font(.headline)

                    // 中間：快速開啟食物辨識與投餵
                    Button {
                        showFoodSheet = true
                    } label: {
                        Label("餵食", systemImage: "takeoutbag.and.cup.and.straw.fill")
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 14)
                    .background(Color.green)
                    .foregroundColor(.white)
                    .cornerRadius(14)
                    .font(.headline)

                    // 拍照按鈕：把現在的 AR 畫面（相機畫面＋貓咪）存進相簿
                    Button {
                        takePhoto()
                    } label: {
                        Image(systemName: "camera.fill")   // 相機圖示
                    }
                    .padding(.horizontal, 18)
                    .padding(.vertical, 14)
                    .background(Color.orange)
                    .foregroundColor(.white)
                    .cornerRadius(14)
                    .font(.headline)
                }
                .padding(.bottom, 30)
            }

            // 第六層：拍照時的白色閃光，蓋住整個畫面一下下。
            Color.white
                .ignoresSafeArea()
                .opacity(flashOpacity)
                .allowsHitTesting(false)   // 閃光不擋觸控
        }
        // 彈出「食物辨識 + 食物圖鑑」雙分頁視窗
        .sheet(isPresented: $showFoodSheet) {
            FoodRecognitionSheet { recognizedFood in
                // 1. 播放 AR 食物飛入與愛心特效
                activeFeedingFood = recognizedFood
                // 2. 延遲 0.5 秒（剛好食物飛到貓咪面前時），讓 3D 貓咪坐下歪頭冒愛心！
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                    feedCounter += 1
                }
            }
        }
    }

    /// 按下拍照：通知 CatController 拍照，同時讓畫面白閃一下
    private func takePhoto() {
        photoCounter += 1
        flashOpacity = 1
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
            withAnimation(.easeOut(duration: 0.35)) {
                flashOpacity = 0
            }
        }
    }
}

// MARK: - AR 容器

/// 包裝 RealityKit 的 ARView，並串接手部追蹤 + 貓咪抓取控制器。
struct ARViewWithCat: UIViewRepresentable {
    var arSession: ARSession        // 由外部（PetARView）傳入並管理生命週期的 AR Session
    let tracker: HandTracker        // 手部追蹤器，狀態由 HandTracking.swift 提供
    let tuning: HandTrackingTuning  // 追蹤與抓取相關的可調參數
    var resetCounter: Int           // 數字變動時，CatController 會把貓咪重新放回鏡頭正前方
    var photoCounter: Int           // 數字變動時，CatController 會拍一張 AR 畫面存進相簿
    var feedCounter: Int            // 數字變動時，CatController 會讓貓咪做出開心坐下反應

    func makeUIView(context: Context) -> ARView {
        let arView = ARView(frame: .zero)
        arView.session = arSession

        guard ARWorldTrackingConfiguration.isSupported else {
            return arView
        }

        if tuning.disableExpensiveRenderEffects {
            arView.renderOptions = [.disableMotionBlur,
                                    .disableDepthOfField,
                                    .disableCameraGrain,
                                    .disableHDR,
                                    .disableGroundingShadows,
                                    .disablePersonOcclusion]
        }

        context.coordinator.attach(to: arView, tracker: tracker, tuning: tuning)
        return arView
    }

    func updateUIView(_ uiView: ARView, context: Context) {
        context.coordinator.handleResetIfNeeded(counter: resetCounter)
        context.coordinator.takePhotoIfNeeded(counter: photoCounter)
        context.coordinator.handleFeedIfNeeded(counter: feedCounter)
    }

    func makeCoordinator() -> CatController { CatController() }
}

// MARK: - 貓咪控制器
final class CatController {

    private weak var arView: ARView?
    private var tracker: HandTracker?
    private var tuning = HandTrackingTuning.standard

    private var cat: ModelEntity?
    private var renderSubscription: Cancellable?

    private var targetWorldPosition: SIMD3<Float> = .init(repeating: 0)
    private var catScreenPosition: CGPoint?

    private var isHolding = false
    private var wasPinching = false
    private var grabScreenOffset: CGSize = .zero
    private var grabDistanceFromCamera: Float = 0.5
    private var grabStartPosition: SIMD3<Float> = .init(repeating: 0)

    // ── 水平面顯示 ──────────────────────────────────────────────

    private var planeOverlays: [UUID: AnchorEntity] = [:]
    private var timeSincePlaneOverlayUpdate: TimeInterval = 0

    private var hasPlacedCat = false
    private var lastHandledResetCounter = 0
    private var lastHandledPhotoCounter = 0
    private var lastHandledFeedCounter = 0

    // ── 撫摸／餵食反應（坐下、歪頭、冒愛心）───────────────────────────────

    private var catSwap: CatPetSwap?
    private var fallbackWalkControllers: [AnimationPlaybackController] = []
    private var petDetector = PetStrokeDetector()
    private var petClock: TimeInterval = 0
    private var timeOutsidePetZone: TimeInterval = 0
    private var timeSincePinch: TimeInterval = 999

    private var isReacting: Bool {
        let reacting: Bool = MainActor.assumeIsolated {
            if let swap = catSwap {
                return swap.isReacting
            } else {
                return false
            }
        }
        return reacting
    }

    deinit {
        renderSubscription?.cancel()
    }

    // ── 建立 ───────────────────────────────────────────────────

    func attach(to arView: ARView, tracker: HandTracker, tuning: HandTrackingTuning) {
        self.arView = arView
        self.tracker = tracker
        self.tuning = tuning

        let config = ARWorldTrackingConfiguration()
        config.planeDetection = .horizontal
        arView.session.run(config)

        tracker.start(session: arView.session)

        let turnPan = UIPanGestureRecognizer(target: self, action: #selector(handleTurnPan(_:)))
        turnPan.maximumNumberOfTouches = 1
        arView.addGestureRecognizer(turnPan)

        LocationTracker.shared.start()

        guard let catEntity = try? ModelEntity.loadModel(named: "cat.usdz") else {
            return
        }
        catEntity.scale = SIMD3<Float>(repeating: tuning.catScale)

        for animation in catEntity.availableAnimations {
            fallbackWalkControllers.append(catEntity.playAnimation(animation.repeat()))
        }

        let anchor = AnchorEntity(world: SIMD3<Float>(repeating: 0))
        anchor.addChild(catEntity)
        arView.scene.addAnchor(anchor)
        self.cat = catEntity

        loadPetReaction(for: catEntity)

        renderSubscription = arView.scene.subscribe(to: SceneEvents.Update.self) { [weak self] event in
            self?.onRender(deltaTime: event.deltaTime)
        }
    }

    private func loadPetReaction(for walkingCat: ModelEntity) {
        Task { @MainActor [weak self] in
            let swap = CatPetSwap(walkModel: walkingCat)
            do {
                try await swap.load()
                guard let self else { return }
                for controller in self.fallbackWalkControllers {
                    controller.stop()
                }
                self.fallbackWalkControllers.removeAll()
                swap.startWalking()
                self.catSwap = swap
            } catch {
                print("⚠️ 撫摸反應載入失敗，貓咪維持原本的走路動畫：\(error)")
            }
        }
    }

    // ── 每張畫面 ───────────────────────────────────────────────

    private func onRender(deltaTime: TimeInterval) {
        guard let arView, let cat, let tracker else { return }

        if !hasPlacedCat, arView.session.currentFrame != nil {
            hasPlacedCat = true
            placeCatInFrontOfCamera()
        }

        updatePlaneOverlays(arView: arView, deltaTime: deltaTime)

        if isReacting {
            isHolding = false
            wasPinching = tracker.isPinching
            petDetector.reset()
            timeOutsidePetZone = 0
            return
        }

        let currentWorld = cat.position(relativeTo: nil)
        let bounds = cat.visualBounds(relativeTo: nil)
        let centerOffset = bounds.center - currentWorld

        catScreenPosition = arView.project(currentWorld + centerOffset)

        updateGrab(arView: arView, tracker: tracker, currentWorld: currentWorld, centerOffset: centerOffset)
        updatePetting(arView: arView, tracker: tracker, bounds: bounds, deltaTime: deltaTime)

        let moveAlpha = Float(1 - exp(-deltaTime / max(tuning.catFollowTime, 0.001)))
        cat.setPosition(currentWorld + (targetWorldPosition - currentWorld) * moveAlpha, relativeTo: nil)
    }

    // ── 抓取狀態機 ─────────────────────────────────────────────

    private func updateGrab(arView: ARView, tracker: HandTracker, currentWorld: SIMD3<Float>, centerOffset: SIMD3<Float>) {
        let pinching = tracker.isPinching

        if pinching, !wasPinching {
            if let catScreen = catScreenPosition {
                let dx = catScreen.x - tracker.pinchMidpoint.x
                let dy = catScreen.y - tracker.pinchMidpoint.y
                if sqrt(dx * dx + dy * dy) < tuning.grabRadiusInPixels {
                    isHolding = true
                    grabScreenOffset = CGSize(width: dx, height: dy)
                    grabDistanceFromCamera = max(length(currentWorld + centerOffset - arView.cameraTransform.translation), 0.1)
                    grabStartPosition = targetWorldPosition
                }
            }
        }

        if !pinching {
            if isHolding {
                landOrJumpBack(arView: arView)
            }
            isHolding = false
        }

        if pinching, isHolding, tracker.canDrag {
            let targetScreen = CGPoint(x: tracker.pinchMidpoint.x + grabScreenOffset.width,
                                       y: tracker.pinchMidpoint.y + grabScreenOffset.height)

            if let ray = arView.ray(through: targetScreen) {
                let centerCandidate = ray.origin + normalize(ray.direction) * grabDistanceFromCamera
                let candidate = centerCandidate - centerOffset
                if length(candidate - targetWorldPosition) < tuning.maximumJumpInMeters {
                    targetWorldPosition = candidate
                }
            }
        }

        wasPinching = pinching
    }

    // ── 水平面落地判定 ──────────────────────────────────────────

    private func horizontalSurfacePoint(at screenPoint: CGPoint, in arView: ARView) -> SIMD3<Float>? {
        let results = arView.raycast(from: screenPoint, allowing: .existingPlaneGeometry, alignment: .horizontal)
        if let first = results.first {
            let column = first.worldTransform.columns.3
            return SIMD3<Float>(column.x, column.y, column.z)
        } else {
            return nil
        }
    }

    private func footOffset(of cat: Entity) -> Float {
        let bounds = cat.visualBounds(relativeTo: nil)
        let origin = cat.position(relativeTo: nil)
        return origin.y - bounds.min.y
    }

    private func nearestGreenPoint(touching cat: Entity, feetScreen: CGPoint, in arView: ARView) -> SIMD3<Float>? {
        let bounds = cat.visualBounds(relativeTo: nil)
        guard let catRect = screenRect(of: bounds, in: arView) else {
            return nil
        }
        let visibleRect = catRect.intersection(arView.bounds)
        if visibleRect.isEmpty {
            return nil
        }

        let samplesPerSide = 7
        var bestPoint: SIMD3<Float>? = nil
        var bestDistance: CGFloat = .greatestFiniteMagnitude

        for row in 0..<samplesPerSide {
            for column in 0..<samplesPerSide {
                let fractionX = CGFloat(column) / CGFloat(samplesPerSide - 1)
                let fractionY = CGFloat(row) / CGFloat(samplesPerSide - 1)
                let sample = CGPoint(x: visibleRect.minX + visibleRect.width * fractionX,
                                     y: visibleRect.minY + visibleRect.height * fractionY)

                if let greenPoint = horizontalSurfacePoint(at: sample, in: arView) {
                    let dx = sample.x - feetScreen.x
                    let dy = sample.y - feetScreen.y
                    let distance = sqrt(dx * dx + dy * dy)
                    if distance < bestDistance {
                        bestDistance = distance
                        bestPoint = greenPoint
                    }
                }
            }
        }

        return bestPoint
    }

    private func landOrJumpBack(arView: ARView) {
        guard let cat else { return }

        let origin = cat.position(relativeTo: nil)
        let lift = footOffset(of: cat)
        let feetWorld = SIMD3<Float>(origin.x, origin.y - lift, origin.z)

        guard let feetScreen = arView.project(feetWorld) else {
            targetWorldPosition = grabStartPosition
            return
        }

        if let surfacePoint = horizontalSurfacePoint(at: feetScreen, in: arView) {
            let landing = SIMD3<Float>(surfacePoint.x, surfacePoint.y + lift, surfacePoint.z)
            targetWorldPosition = landing
        } else if let greenPoint = nearestGreenPoint(touching: cat, feetScreen: feetScreen, in: arView) {
            let landing = SIMD3<Float>(greenPoint.x, greenPoint.y + lift, greenPoint.z)
            targetWorldPosition = landing
        } else {
            targetWorldPosition = grabStartPosition
        }
    }

    // ── 水平面顯示 ──────────────────────────────────────────────

    private func updatePlaneOverlays(arView: ARView, deltaTime: TimeInterval) {
        timeSincePlaneOverlayUpdate += deltaTime
        if timeSincePlaneOverlayUpdate < 0.2 {
            return
        }
        timeSincePlaneOverlayUpdate = 0

        guard let frame = arView.session.currentFrame else {
            return
        }

        var stillExisting = Set<UUID>()

        for anchor in frame.anchors {
            guard let planeAnchor = anchor as? ARPlaneAnchor else { continue }
            if planeAnchor.alignment != .horizontal { continue }
            stillExisting.insert(planeAnchor.identifier)

            let overlay: AnchorEntity
            if let existing = planeOverlays[planeAnchor.identifier] {
                overlay = existing
            } else {
                overlay = AnchorEntity(anchor: planeAnchor)
                arView.scene.addAnchor(overlay)
                planeOverlays[planeAnchor.identifier] = overlay
            }

            if let mesh = makePlaneMesh(from: planeAnchor.geometry) {
                if let plane = overlay.children.first as? ModelEntity {
                    plane.model?.mesh = mesh
                } else {
                    overlay.addChild(makePlaneModel(mesh: mesh))
                }
            }
        }

        for (id, overlay) in planeOverlays {
            if !stillExisting.contains(id) {
                arView.scene.removeAnchor(overlay)
                planeOverlays[id] = nil
            }
        }
    }

    private func makePlaneMesh(from geometry: ARPlaneGeometry) -> MeshResource? {
        let arkitIndices = geometry.triangleIndices
        var indices: [UInt32] = []
        var i = 0
        while i + 2 < arkitIndices.count {
            let a = UInt32(arkitIndices[i])
            let b = UInt32(arkitIndices[i + 1])
            let c = UInt32(arkitIndices[i + 2])
            indices.append(contentsOf: [a, b, c])
            indices.append(contentsOf: [a, c, b])
            i += 3
        }
        if indices.isEmpty {
            return nil
        }

        var descriptor = MeshDescriptor(name: "planeOverlay")
        descriptor.positions = MeshBuffers.Positions(geometry.vertices)
        descriptor.primitives = .triangles(indices)

        do {
            return try MeshResource.generate(from: [descriptor])
        } catch {
            return nil
        }
    }

    private func makePlaneModel(mesh: MeshResource) -> ModelEntity {
        var material = UnlitMaterial(color: .systemGreen)
        material.blending = .transparent(opacity: 0.25)
        let plane = ModelEntity(mesh: mesh, materials: [material])
        plane.position = SIMD3<Float>(0, -0.005, 0)
        return plane
    }

    // ── 撫摸（揮手）偵測 ─────────────────────────────────────────

    private func updatePetting(arView: ARView, tracker: HandTracker, bounds: BoundingBox, deltaTime: TimeInterval) {
        petClock += deltaTime

        if tracker.isPinching || isHolding {
            timeSincePinch = 0
        } else {
            timeSincePinch += deltaTime
        }

        guard catSwap != nil, tracker.isHandVisible, !tracker.isPinching, !isHolding else {
            petDetector.reset()
            timeOutsidePetZone = 0
            return
        }

        guard timeSincePinch >= tuning.petCooldownAfterPinch,
              tracker.opennessRatio >= tuning.petOpenHandRatio else {
            return
        }

        guard let catRect = screenRect(of: bounds, in: arView) else {
            petDetector.reset()
            return
        }
        let petZone = catRect.insetBy(dx: -tuning.petZonePadding, dy: -tuning.petZonePadding)

        guard petZone.contains(tracker.pinchMidpoint) || petZone.contains(tracker.palmPoint) else {
            timeOutsidePetZone += deltaTime
            if timeOutsidePetZone > tuning.petZoneLeaveGrace {
                petDetector.reset()
            }
            return
        }
        timeOutsidePetZone = 0

        let minimumStroke = min(arView.bounds.width, arView.bounds.height) * tuning.petMinimumStrokeFraction

        let petted = petDetector.feed(tracker.palmPoint,
                                      time: petClock,
                                      minimumStroke: minimumStroke,
                                      reversalsNeeded: tuning.petReversalsNeeded,
                                      window: tuning.petTimeWindow)
        guard petted else { return }

        petDetector.reset()
        MainActor.assumeIsolated { catSwap?.pet() }
    }

    private func screenRect(of bounds: BoundingBox, in arView: ARView) -> CGRect? {
        guard !bounds.isEmpty else { return nil }
        var rect = CGRect.null
        for x in [bounds.min.x, bounds.max.x] {
            for y in [bounds.min.y, bounds.max.y] {
                for z in [bounds.min.z, bounds.max.z] {
                    guard let point = arView.project(SIMD3<Float>(x, y, z)) else { return nil }
                    rect = rect.union(CGRect(origin: point, size: .zero))
                }
            }
        }
        return rect
    }

    // ── 用手指轉貓咪 ──────────────────────────────────────────

    private let turnDegreesPerPoint: Float = 0.5
    private var lastTurnTranslationX: CGFloat = 0

    @objc func handleTurnPan(_ gesture: UIPanGestureRecognizer) {
        guard let arView, let cat else { return }

        let translationX = gesture.translation(in: arView).x

        if gesture.state == .began {
            lastTurnTranslationX = translationX
            return
        }

        if gesture.state != .changed {
            return
        }

        let deltaX = translationX - lastTurnTranslationX
        lastTurnTranslationX = translationX

        if isReacting {
            return
        }

        let degrees = Float(deltaX) * turnDegreesPerPoint
        let radians = degrees * .pi / 180
        let turn = simd_quatf(angle: radians, axis: SIMD3<Float>(0, 1, 0))
        let current = cat.orientation(relativeTo: nil)
        cat.setOrientation(turn * current, relativeTo: nil)
    }

    // ── 重置 ───────────────────────────────────────────────────

    func handleResetIfNeeded(counter: Int) {
        guard counter != lastHandledResetCounter else { return }
        lastHandledResetCounter = counter
        placeCatInFrontOfCamera()
    }

    // ── 餵食開心反應 ───────────────────────────────────────────

    /// 當使用者辨識完食物並按下「在 AR 畫面投餵此食物」時，觸發貓咪坐下歪頭冒愛心動畫
    func handleFeedIfNeeded(counter: Int) {
        guard counter != lastHandledFeedCounter else { return }
        lastHandledFeedCounter = counter
        MainActor.assumeIsolated {
            catSwap?.pet()
        }
    }

    // ── 拍照 ───────────────────────────────────────────────────

    func takePhotoIfNeeded(counter: Int) {
        guard counter != lastHandledPhotoCounter else { return }
        lastHandledPhotoCounter = counter
        takePhoto()
    }

    private func takePhoto() {
        guard let arView else { return }
        let place = LocationTracker.shared.lastLocation?.coordinate

        for overlay in planeOverlays.values {
            overlay.isEnabled = false
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { [weak self] in
            arView.snapshot(saveToHDR: false) { @Sendable image in
                DispatchQueue.main.async {
                    if let self {
                        for overlay in self.planeOverlays.values {
                            overlay.isEnabled = true
                        }
                    }

                    if let image {
                        DispatchQueue.global(qos: .userInitiated).async {
                            let saved = PhotoStore.save(image, location: place)
                            if saved == false {
                                print("⚠️ 照片存檔失敗")
                            }
                        }
                    }
                }
            }
        }
    }

    private func placeCatInFrontOfCamera() {
        guard let arView, let cat else { return }

        let camera = arView.cameraTransform
        let matrix = camera.matrix
        let forward = -SIMD3<Float>(matrix.columns.2.x, matrix.columns.2.y, matrix.columns.2.z)

        let position = camera.translation + normalize(forward) * tuning.catSpawnDistance
        targetWorldPosition = position
        cat.setPosition(position, relativeTo: nil)
        isHolding = false
        grabDistanceFromCamera = tuning.catSpawnDistance

        cat.scale = SIMD3<Float>(repeating: tuning.catScale)

        MainActor.assumeIsolated { catSwap?.matchPetToWalk() }
    }
}
