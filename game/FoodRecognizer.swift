//
//  FoodRecognizer.swift
//  高靈敏度食物辨識（支援相機現拍 + 相簿選圖）+ 台灣美食組合特徵規則 + 食物圖鑑系統 + AR 食物觸發動畫
//

import SwiftUI
import PhotosUI
import Vision
import UIKit

// MARK: - 食物圖鑑資料模型
struct FoodDexEntry: Identifiable, Codable, Equatable {
    let id: String          // 食物唯一鍵值（例如 "braised_pork_rice", "beef_noodle"）
    let name: String        // 中文名稱
    let emoji: String       // 代表圖示
    let category: String    // 分類（台灣美食、主食、甜點、飲品、蔬果、肉類）
    let energyBonus: Int    // AR 寵物互動增加的能量／好感度
    var unlockedCount: Int  // 累計收集次數
    var lastUnlockedAt: Date?

    var isUnlocked: Bool { unlockedCount > 0 }
}

// MARK: - 食物圖鑑管理器（自動儲存至 UserDefaults）
final class FoodDexStore: ObservableObject {
    static let shared = FoodDexStore()

    @Published private(set) var entries: [FoodDexEntry] = []

    private let storageKey = "com.eric.game.food_dex_v2"

    // 預設圖鑑全集（包含台灣美食與常見餐點）
    static let catalog: [FoodDexEntry] = [
        // 台灣在地美食
        FoodDexEntry(id: "braised_pork_rice", name: "台式滷肉飯", emoji: "🍚", category: "台灣美食", energyBonus: 30, unlockedCount: 0, lastUnlockedAt: nil),
        FoodDexEntry(id: "beef_noodle", name: "紅燒牛肉麵", emoji: "🍜", category: "台灣美食", energyBonus: 35, unlockedCount: 0, lastUnlockedAt: nil),
        FoodDexEntry(id: "bubble_tea", name: "珍珠奶茶", emoji: "🧋", category: "台灣美食", energyBonus: 30, unlockedCount: 0, lastUnlockedAt: nil),
        FoodDexEntry(id: "fried_chicken_cutlet", name: "夜市大雞排／鹽酥雞", emoji: "🍗", category: "台灣美食", energyBonus: 30, unlockedCount: 0, lastUnlockedAt: nil),
        FoodDexEntry(id: "stinky_tofu", name: "香酥臭豆腐", emoji: "🧈", category: "台灣美食", energyBonus: 25, unlockedCount: 0, lastUnlockedAt: nil),
        FoodDexEntry(id: "xiaolongbao", name: "爆汁小籠包", emoji: "🥟", category: "台灣美食", energyBonus: 30, unlockedCount: 0, lastUnlockedAt: nil),

        // 常見主食與各國料理
        FoodDexEntry(id: "fried_rice", name: "黃金炒飯", emoji: "🍛", category: "主食", energyBonus: 25, unlockedCount: 0, lastUnlockedAt: nil),
        FoodDexEntry(id: "ramen", name: "日式濃厚拉麵", emoji: "🍥", category: "主食", energyBonus: 30, unlockedCount: 0, lastUnlockedAt: nil),
        FoodDexEntry(id: "noodle", name: "招牌麵食", emoji: "🍝", category: "主食", energyBonus: 20, unlockedCount: 0, lastUnlockedAt: nil),
        FoodDexEntry(id: "rice", name: "香噴噴米飯／便當", emoji: "🍱", category: "主食", energyBonus: 20, unlockedCount: 0, lastUnlockedAt: nil),
        FoodDexEntry(id: "sushi", name: "鮮味壽司", emoji: "🍣", category: "主食", energyBonus: 25, unlockedCount: 0, lastUnlockedAt: nil),
        FoodDexEntry(id: "pizza", name: "起司披薩", emoji: "🍕", category: "主食", energyBonus: 30, unlockedCount: 0, lastUnlockedAt: nil),
        FoodDexEntry(id: "burger", name: "經典漢堡", emoji: "🍔", category: "主食", energyBonus: 25, unlockedCount: 0, lastUnlockedAt: nil),
        FoodDexEntry(id: "soup", name: "暖心湯品", emoji: "🍲", category: "主食", energyBonus: 15, unlockedCount: 0, lastUnlockedAt: nil),

        // 肉類與海鮮
        FoodDexEntry(id: "meat", name: "精選肉料理", emoji: "🥩", category: "肉類", energyBonus: 25, unlockedCount: 0, lastUnlockedAt: nil),
        FoodDexEntry(id: "seafood", name: "鮮美海鮮", emoji: "🍤", category: "肉類", energyBonus: 25, unlockedCount: 0, lastUnlockedAt: nil),

        // 甜點與烘焙
        FoodDexEntry(id: "bread", name: "烘焙麵包／吐司", emoji: "🥐", category: "甜點", energyBonus: 15, unlockedCount: 0, lastUnlockedAt: nil),
        FoodDexEntry(id: "dessert", name: "甜蜜蛋糕／甜點", emoji: "🍰", category: "甜點", energyBonus: 30, unlockedCount: 0, lastUnlockedAt: nil),
        FoodDexEntry(id: "ice_cream", name: "沁涼冰淇淋", emoji: "🍨", category: "甜點", energyBonus: 25, unlockedCount: 0, lastUnlockedAt: nil),

        // 蔬果與飲品
        FoodDexEntry(id: "fruit", name: "新鮮水果", emoji: "🍎", category: "蔬果", energyBonus: 15, unlockedCount: 0, lastUnlockedAt: nil),
        FoodDexEntry(id: "vegetable", name: "健康時蔬／沙拉", emoji: "🥗", category: "蔬果", energyBonus: 15, unlockedCount: 0, lastUnlockedAt: nil),
        FoodDexEntry(id: "coffee", name: "香醇咖啡", emoji: "☕️", category: "飲品", energyBonus: 20, unlockedCount: 0, lastUnlockedAt: nil),
        FoodDexEntry(id: "drink", name: "特調茶飲／飲料", emoji: "🥤", category: "飲品", energyBonus: 20, unlockedCount: 0, lastUnlockedAt: nil),

        // 通用兜底料理
        FoodDexEntry(id: "general_food", name: "美味特色料理", emoji: "🍽️", category: "主食", energyBonus: 15, unlockedCount: 0, lastUnlockedAt: nil)
    ]

    init() {
        load()
    }

    var unlockedTotalCount: Int {
        entries.filter(\.isUnlocked).count
    }

    /// 記錄解鎖並回傳更新後的圖鑑項目與是否為「首次解鎖」
    @discardableResult
    func unlock(foodId: String) -> (entry: FoodDexEntry, isNew: Bool) {
        let targetId = entries.contains(where: { $0.id == foodId }) ? foodId : "general_food"
        guard let idx = entries.firstIndex(where: { $0.id == targetId }) else {
            return (Self.catalog.last!, false)
        }
        let isNew = entries[idx].unlockedCount == 0
        entries[idx].unlockedCount += 1
        entries[idx].lastUnlockedAt = Date()
        save()
        return (entries[idx], isNew)
    }

    func resetAll() {
        entries = Self.catalog
        save()
    }

    private func load() {
        guard let data = UserDefaults.standard.data(forKey: storageKey),
              let saved = try? JSONDecoder().decode([FoodDexEntry].self, from: data) else {
            entries = Self.catalog
            return
        }
        var merged = Self.catalog
        for i in merged.indices {
            if let existing = saved.first(where: { $0.id == merged[i].id }) {
                merged[i].unlockedCount = existing.unlockedCount
                merged[i].lastUnlockedAt = existing.lastUnlockedAt
            }
        }
        entries = merged
    }

    private func save() {
        if let data = try? JSONEncoder().encode(entries) {
            UserDefaults.standard.set(data, forKey: storageKey)
        }
    }
}

// MARK: - 改良版高靈敏度食物辨識器（支援台灣美食組合規則）
final class FoodRecognizer: ObservableObject {
    @Published var isAnalyzing = false
    @Published var recognizedEntry: FoodDexEntry?
    @Published var isNewlyUnlocked = false
    @Published var confidenceText: String?
    @Published var statusMessage: String?
    @Published var topCandidates: [String] = []

    // 1. 台灣美食「組合特徵規則」
    private let comboFoodRules: [(requiredSets: [[String]], foodId: String, bonusScore: Float)] = [
        ([["noodle", "ramen", "spaghetti"], ["beef", "meat", "soup", "broth", "stew"]], "beef_noodle", 2.5),
        ([["rice", "bowl"], ["pork", "meat", "stew", "gravy", "sauce"]], "braised_pork_rice", 2.5),
        ([["tea", "milk", "beverage", "drink", "coffee", "smoothie"], ["cup", "plastic", "straw", "dessert", "tapioca", "bubble"]], "bubble_tea", 2.5),
        ([["fried", "fried food", "tempura", "nugget"], ["chicken", "poultry", "meat"]], "fried_chicken_cutlet", 2.2),
        ([["tofu", "bean curd", "fried"], ["vegetable", "cabbage", "salad", "sauce"]], "stinky_tofu", 2.2)
    ]

    // 2. 單一關鍵字映射與權重
    private let keywordToFoodId: [(keywords: [String], foodId: String, priority: Int)] = [
        (["bubble tea", "milk tea", "boba"], "bubble_tea", 12),
        (["beef noodle", "pho"], "beef_noodle", 11),
        (["xiaolongbao", "dumpling", "gyoza", "dim sum", "bun"], "xiaolongbao", 11),
        (["fried rice", "fried_rice"], "fried_rice", 10),
        (["ramen", "udon"], "ramen", 10),
        (["spaghetti", "pasta", "noodle", "macaroni"], "noodle", 9),
        (["sushi", "sashimi", "maki"], "sushi", 10),
        (["pizza"], "pizza", 10),
        (["hamburger", "burger", "cheeseburger"], "burger", 10),
        (["ice cream", "ice_cream", "gelato", "sundae"], "ice_cream", 9),
        (["cake", "cupcake", "pastry", "cookie", "donut", "pie", "dessert", "chocolate", "waffle", "pancake"], "dessert", 8),
        (["bread", "toast", "croissant", "bagel", "sandwich"], "bread", 8),
        (["fried chicken", "fried_chicken", "french fries", "french_fries", "fried food", "fried_food", "tempura", "nugget"], "fried_chicken_cutlet", 8),
        (["seafood", "shrimp", "fish", "crab", "lobster", "salmon", "oyster"], "seafood", 8),
        (["steak", "beef", "pork", "chicken", "bacon", "sausage", "ham", "bbq", "barbecue", "meat", "hot dog", "hot_dog"], "meat", 7),
        (["soup", "stew", "broth", "hotpot", "hot_pot"], "soup", 7),
        (["rice", "bento", "curry", "risotto", "porridge"], "rice", 7),
        (["coffee", "espresso", "latte", "cappuccino", "mocha"], "coffee", 9),
        (["tea", "juice", "smoothie", "beverage", "drink", "soda", "milk"], "drink", 7),
        (["strawberry", "banana", "apple", "orange", "grape", "watermelon", "mango", "pineapple", "berry", "fruit"], "fruit", 7),
        (["salad", "vegetable", "broccoli", "carrot", "tomato", "corn", "mushroom", "lettuce", "tofu"], "vegetable", 7),
        (["food", "meal", "dish", "cuisine", "gastronomy", "snack", "fast food", "fast_food", "breakfast", "lunch", "dinner", "plate", "bowl"], "general_food", 3)
    ]

    private let strictNonFoodKeywords: [String] = [
        "computer", "laptop", "keyboard", "monitor", "television",
        "car", "vehicle", "automobile", "landscape", "sky", "cloud", "architecture", "building"
    ]

    func classify(image: UIImage) {
        isAnalyzing = true
        recognizedEntry = nil
        isNewlyUnlocked = false
        confidenceText = nil
        statusMessage = "正在分析餐點特徵…"
        topCandidates = []

        let preparedImage = makePreparedImage(from: image, maxDimension: 640)
        guard let cgImage = preparedImage.cgImage else {
            isAnalyzing = false
            statusMessage = "無法讀取圖片內容，請換一張照片再試"
            return
        }

        let request = VNClassifyImageRequest { [weak self] request, error in
            guard let self else { return }

            DispatchQueue.main.async {
                self.isAnalyzing = false

                if let error {
                    let nsError = error as NSError
                    self.statusMessage = "辨識引擎錯誤 [\(nsError.code)]：\(nsError.localizedDescription)"
                    return
                }

                let observations = (request.results as? [VNClassificationObservation]) ?? []
                guard !observations.isEmpty else {
                    self.statusMessage = "沒有偵測到任何物體"
                    return
                }

                self.topCandidates = observations.prefix(4).map { obs in
                    let pct = Int((obs.confidence * 100).rounded())
                    return "\(obs.identifier) (\(pct)%)"
                }

                var scoreBoard: [String: (score: Float, bestObs: VNClassificationObservation)] = [:]
                let top25 = observations.prefix(25).filter { $0.confidence >= 0.03 }

                for obs in top25 {
                    let normalizedId = obs.identifier.lowercased().replacingOccurrences(of: "_", with: " ")
                    for rule in self.keywordToFoodId {
                        if rule.keywords.contains(where: { normalizedId.contains($0) }) {
                            let weighted = obs.confidence * Float(rule.priority)
                            if let current = scoreBoard[rule.foodId] {
                                scoreBoard[rule.foodId] = (
                                    current.score + weighted,
                                    obs.confidence > current.bestObs.confidence ? obs : current.bestObs
                                )
                            } else {
                                scoreBoard[rule.foodId] = (weighted, obs)
                            }
                            break
                        }
                    }
                }

                let detectedTokens = top25.map { $0.identifier.lowercased().replacingOccurrences(of: "_", with: " ") }
                for combo in self.comboFoodRules {
                    let allGroupsMatched = combo.requiredSets.allSatisfy { keywordGroup in
                        detectedTokens.contains { token in
                            keywordGroup.contains { key in token.contains(key) }
                        }
                    }
                    if allGroupsMatched, let topObs = top25.first {
                        let currentScore = scoreBoard[combo.foodId]?.score ?? 0
                        let bestObs = scoreBoard[combo.foodId]?.bestObs ?? topObs
                        scoreBoard[combo.foodId] = (currentScore + combo.bonusScore, bestObs)
                    }
                }

                if let winner = scoreBoard.max(by: { $0.value.score < $1.value.score }) {
                    let result = FoodDexStore.shared.unlock(foodId: winner.key)
                    let pct = Int((winner.value.bestObs.confidence * 100).rounded())
                    self.recognizedEntry = result.entry
                    self.isNewlyUnlocked = result.isNew
                    self.confidenceText = "匹配特徵：\(winner.value.bestObs.identifier)（信心度 \(max(pct, 1))%）"
                    self.statusMessage = result.isNew ? "🎉 解鎖新圖鑑！" : "✨ 再次收集到此餐點！"
                    return
                }

                if let top = observations.first, top.confidence >= 0.35 {
                    let topId = top.identifier.lowercased()
                    if self.strictNonFoodKeywords.contains(where: { topId.contains($0) }) {
                        self.statusMessage = "這張照片看起來不是食物（偵測為 \(top.identifier)）"
                        return
                    }
                }

                self.statusMessage = "食物特徵不明顯，請靠近餐點再拍一張試試"
            }
        }

        DispatchQueue.global(qos: .userInitiated).async {
            let handler = VNImageRequestHandler(cgImage: cgImage, orientation: .up, options: [:])
            do {
                try handler.perform([request])
            } catch {
                let nsError = error as NSError
                DispatchQueue.main.async {
                    self.isAnalyzing = false
                    self.statusMessage = "執行 Vision 失敗 [\(nsError.code)]：\(nsError.localizedDescription)"
                }
            }
        }
    }

    func useMockFood(_ foodId: String) {
        isAnalyzing = false
        topCandidates = []
        let result = FoodDexStore.shared.unlock(foodId: foodId)
        recognizedEntry = result.entry
        isNewlyUnlocked = result.isNew
        confidenceText = "快速測試解鎖"
        statusMessage = result.isNew ? "🎉 解鎖新圖鑑！" : "✨ 再次收集到此餐點！"
    }

    private func makePreparedImage(from image: UIImage, maxDimension: CGFloat) -> UIImage {
        let originalSize = image.size
        guard originalSize.width > 0, originalSize.height > 0 else { return image }
        let longest = max(originalSize.width, originalSize.height)
        let scaleRatio = longest > maxDimension ? (maxDimension / longest) : 1.0
        let targetSize = CGSize(
            width: max(round(originalSize.width * scaleRatio), 1),
            height: max(round(originalSize.height * scaleRatio), 1)
        )
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        return UIGraphicsImageRenderer(size: targetSize, format: format).image { ctx in
            UIColor.white.setFill()
            ctx.fill(CGRect(origin: .zero, size: targetSize))
            image.draw(in: CGRect(origin: .zero, size: targetSize))
        }
    }
}

// MARK: - 系統相機拍照工具（UIImagePickerController 封裝）
struct FoodCameraPicker: UIViewControllerRepresentable {
    @Environment(\.dismiss) private var dismiss
    let onImageCaptured: (UIImage) -> Void

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = UIImagePickerController.isSourceTypeAvailable(.camera) ? .camera : .photoLibrary
        picker.allowsEditing = false
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    final class Coordinator: NSObject, UINavigationControllerDelegate, UIImagePickerControllerDelegate {
        let parent: FoodCameraPicker

        init(_ parent: FoodCameraPicker) {
            self.parent = parent
        }

        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let image = info[.originalImage] as? UIImage {
                parent.onImageCaptured(image)
            }
            parent.dismiss()
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            parent.dismiss()
        }
    }
}

// MARK: - 食物辨識與圖鑑整合 Sheet
struct FoodRecognitionSheet: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var recognizer = FoodRecognizer()
    @ObservedObject private var dexStore = FoodDexStore.shared

    @State private var selectedTab: Int // 0: 辨識餐點, 1: 食物圖鑑（打開時先顯示哪一頁，由下面 init 的 startTab 決定）
    @State private var selectedItem: PhotosPickerItem?
    @State private var selectedImage: UIImage?
    @State private var showCameraPicker = false

    // 快速測試解鎖清單（12 種台灣美食與人氣料理）
    private let quickTestFoods: [(id: String, label: String)] = [
        ("braised_pork_rice", "🍚 滷肉飯"),
        ("beef_noodle", "🍜 牛肉麵"),
        ("bubble_tea", "🧋 珍奶"),
        ("fried_chicken_cutlet", "🍗 大雞排"),
        ("stinky_tofu", "🧈 臭豆腐"),
        ("xiaolongbao", "🥟 小籠包"),
        ("fried_rice", "🍛 炒飯"),
        ("ramen", "🍥 拉麵"),
        ("sushi", "🍣 壽司"),
        ("pizza", "🍕 披薩"),
        ("burger", "🍔 漢堡"),
        ("dessert", "🍰 蛋糕")
    ]

    /// 回傳辨識到的完整圖鑑項目，供外部 AR 畫面觸發動畫
    let onRecognized: (FoodDexEntry) -> Void

    /// startTab：打開時先顯示哪一頁。0 =「📸 辨識收集」（預設，AR 的「餵食」按鈕），1 =「📖 食物圖鑑」（AR 右上角的「食物圖鑑」按鈕）
    init(startTab: Int = 0, onRecognized: @escaping (FoodDexEntry) -> Void) {
        _selectedTab = State(initialValue: startTab)   // 用傳進來的頁碼當起始頁（每次打開視窗都是新的，所以每次都照這個頁碼打開）
        self.onRecognized = onRecognized               // 和原本一樣：按「在 AR 畫面投餵此食物」時要做的事
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                Picker("功能切換", selection: $selectedTab) {
                    Text("📸 辨識收集").tag(0)
                    Text("📖 食物圖鑑 (\(dexStore.unlockedTotalCount)/\(dexStore.entries.count))").tag(1)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)

                if selectedTab == 0 {
                    recognizeTabView
                } else {
                    foodDexGridView
                }
            }
            .navigationTitle(selectedTab == 0 ? "食物辨識" : "美食收集圖鑑")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("關閉") { dismiss() }
                }
            }
            // 開啟系統相機直接拍照辨識
            .fullScreenCover(isPresented: $showCameraPicker) {
                FoodCameraPicker { capturedImage in
                    selectedImage = capturedImage
                    recognizer.classify(image: capturedImage)
                }
                .ignoresSafeArea()
            }
        }
    }

    // 分頁一：辨識畫面
    private var recognizeTabView: some View {
        ScrollView {
            VStack(spacing: 16) {
                if let selectedImage {
                    Image(uiImage: selectedImage)
                        .resizable()
                        .scaledToFit()
                        .frame(maxHeight: 200)
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                } else {
                    RoundedRectangle(cornerRadius: 14)
                        .fill(Color.gray.opacity(0.12))
                        .frame(height: 160)
                        .overlay {
                            VStack(spacing: 8) {
                                Image(systemName: "camera.viewfinder")
                                    .font(.largeTitle)
                                    .foregroundStyle(.secondary)
                                Text("直接拍照或從相簿選取食物照片進行辨識")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }
                        }
                }

                // 雙入口按鈕列：左邊「相機現拍」、右邊「相簿選圖」
                HStack(spacing: 12) {
                    Button {
                        showCameraPicker = true
                    } label: {
                        Label("拍照辨識", systemImage: "camera.fill")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.orange)

                    PhotosPicker(selection: $selectedItem, matching: .images) {
                        Label("相簿選圖", systemImage: "photo.fill")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                    }
                    .buttonStyle(.borderedProminent)
                    .onChange(of: selectedItem) { _, newItem in
                        guard let newItem else { return }
                        Task {
                            if let data = try? await newItem.loadTransferable(type: Data.self),
                               let uiImage = UIImage(data: data) {
                                await MainActor.run {
                                    selectedImage = uiImage
                                    recognizer.classify(image: uiImage)
                                }
                            }
                        }
                    }
                }

                if recognizer.isAnalyzing {
                    ProgressView("正在分析餐點特徵…")
                        .padding()
                } else if let entry = recognizer.recognizedEntry {
                    VStack(spacing: 8) {
                        if recognizer.isNewlyUnlocked {
                            Text("NEW! 新圖鑑解鎖")
                                .font(.caption.bold())
                                .padding(.horizontal, 10)
                                .padding(.vertical, 4)
                                .background(Color.orange, in: Capsule())
                                .foregroundStyle(.white)
                        }

                        Text("\(entry.emoji) \(entry.name)")
                            .font(.title2.bold())

                        Text("分類：\(entry.category) ｜ 能量 +\(entry.energyBonus) ｜ 已收集 \(entry.unlockedCount) 次")
                            .font(.caption)
                            .foregroundStyle(.secondary)

                        if let confidenceText = recognizer.confidenceText {
                            Text(confidenceText)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding()
                    .frame(maxWidth: .infinity)
                    .background(Color.green.opacity(0.14), in: RoundedRectangle(cornerRadius: 14))

                    Button {
                        onRecognized(entry)
                        dismiss()
                    } label: {
                        Label("在 AR 畫面投餵此食物", systemImage: "sparkles")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.orange)
                }

                if let status = recognizer.statusMessage {
                    Text(status)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }

                if !recognizer.topCandidates.isEmpty {
                    Text("偵測特徵：\(recognizer.topCandidates.joined(separator: "、"))")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                        .multilineTextAlignment(.center)
                }

                // 擴充版：12 種美食快速測試解鎖（3 欄整齊網格）
                VStack(spacing: 8) {
                    Text("台灣美食與人氣料理快速測試解鎖")
                        .font(.caption.bold())
                        .foregroundStyle(.secondary)

                    let gridCols = [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())]
                    LazyVGrid(columns: gridCols, spacing: 8) {
                        ForEach(quickTestFoods, id: \.id) { item in
                            Button {
                                recognizer.useMockFood(item.id)
                            } label: {
                                Text(item.label)
                                    .font(.caption.bold())
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 6)
                            }
                            .buttonStyle(.bordered)
                        }
                    }
                }
                .padding(.top, 6)
            }
            .padding()
        }
    }

    // 分頁二：食物收集圖鑑（3 欄網格）
    private var foodDexGridView: some View {
        ScrollView {
            let columns = [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())]
            LazyVGrid(columns: columns, spacing: 12) {
                ForEach(dexStore.entries) { entry in
                    VStack(spacing: 6) {
                        ZStack {
                            Circle()
                                .fill(entry.isUnlocked ? Color.orange.opacity(0.18) : Color.gray.opacity(0.12))
                                .frame(width: 60, height: 60)

                            Text(entry.isUnlocked ? entry.emoji : "❓")
                                .font(.system(size: 30))
                                .opacity(entry.isUnlocked ? 1.0 : 0.4)
                        }

                        Text(entry.isUnlocked ? entry.name : "尚未發現")
                            .font(.caption.bold())
                            .lineLimit(1)
                            .foregroundStyle(entry.isUnlocked ? .primary : .secondary)

                        Text(entry.isUnlocked ? "已收集 \(entry.unlockedCount) 次" : entry.category)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 10)
                    .padding(.horizontal, 6)
                    .frame(maxWidth: .infinity)
                    .background(
                        RoundedRectangle(cornerRadius: 12)
                            .fill(entry.isUnlocked ? Color(.systemBackground) : Color.gray.opacity(0.06))
                            .shadow(color: .black.opacity(entry.isUnlocked ? 0.06 : 0), radius: 4, y: 2)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(entry.isUnlocked ? Color.orange.opacity(0.4) : Color.clear, lineWidth: 1)
                    )
                }
            }
            .padding()
        }
    }
}

// MARK: - AR 畫面食物觸發動畫覆蓋層（直接疊加在你的 PetARView 上）
struct ARFoodTriggerOverlay: View {
    let food: FoodDexEntry
    let onFinished: () -> Void

    @State private var foodOffsetY: CGFloat = 180
    @State private var foodScale: CGFloat = 1.3
    @State private var foodOpacity: Double = 1.0
    @State private var showBurst = false
    @State private var showBanner = false

    var body: some View {
        ZStack {
            Text(food.emoji)
                .font(.system(size: 76))
                .scaleEffect(foodScale)
                .offset(y: foodOffsetY)
                .opacity(foodOpacity)

            if showBurst {
                ZStack {
                    ForEach(0..<8, id: \.self) { index in
                        let angle = Double(index) * (.pi / 4.0)
                        Text(index % 2 == 0 ? "❤️" : "✨")
                            .font(.title2)
                            .offset(
                                x: CGFloat(cos(angle)) * 85,
                                y: CGFloat(sin(angle)) * 85 - 20
                            )
                    }
                }
                .transition(.scale.combined(with: .opacity))
            }

            if showBanner {
                VStack {
                    HStack(spacing: 10) {
                        Text(food.emoji)
                            .font(.title)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("投餵了「\(food.name)」！")
                                .font(.headline)
                            Text("AR 寵物能量 +\(food.energyBonus) ｜ 圖鑑已收錄")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.horizontal, 18)
                    .padding(.vertical, 12)
                    .background(.ultraThinMaterial, in: Capsule())
                    .shadow(radius: 8)
                    .padding(.top, 60)

                    Spacer()
                }
                .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .allowsHitTesting(false)
        .onAppear {
            runAnimationSequence()
        }
    }

    private func runAnimationSequence() {
        withAnimation(.spring(response: 0.55, dampingFraction: 0.68)) {
            foodOffsetY = -10
            foodScale = 1.0
            showBanner = true
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.65) {
            withAnimation(.easeOut(duration: 0.25)) {
                foodScale = 0.1
                foodOpacity = 0.0
                showBurst = true
            }
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) {
            withAnimation(.easeOut(duration: 0.3)) {
                showBanner = false
                showBurst = false
            }
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 2.55) {
            onFinished()
        }
    }
}
