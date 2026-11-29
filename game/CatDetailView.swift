//
//  CatDetailView.swift
//  game
//  點小貓後的bar + button -> PetARView
//  Your original style + buttons, simplified
//  走路（公里）、回憶（拍過幾張照片）、美食（食物圖鑑收集了幾種）三條進度條；三邊都完成同一關，才解鎖新的關係稱號（BondProgress.swift）
//  美食只有最高的「不可缺失」需要：要收集食物圖鑑裡全部的食物（目前 24 種）
//

import SwiftUI

// 點擊貓咪後彈出的詳細資訊面板（關係稱號、走路、回憶、美食、功能按鈕）
struct CatDetailView: View {
    @State var ARMode = false  // 是否進入 AR 全螢幕模式
    @State private var Album = false // 預設相簿 false
    @State private var bond = BondProgress()    // 走路公里、回憶張數、美食種類、關係稱號（BondProgress.swift）
    @State private var showUnlock = false       // true = 跳出「解鎖新稱號！」
    @State private var unlockedNickname = ""    // 剛解鎖的稱號，例如「有好感」
    var body: some View {

        ZStack {
            Color.gray.opacity(0.7).ignoresSafeArea()  // 半透明灰色背景
            VStack(spacing: 8) {   // 每一列之間的距離（20 → 8，三條進度條＋按鈕才放得進 370 高的面板）

                // 關係稱號：目前的稱號 + 下一個稱號需要什麼
                VStack(spacing: 4) {
                    Text("關係：\(bond.nickname)")       // 例如「關係：陌生」
                        .font(.title2.bold())
                        .foregroundStyle(.white)
                    Text(nextNicknameText)               // 例如「下一個：有好感（10 km + 10 張回憶）」
                        .font(.subheadline)
                        .foregroundStyle(.white)
                }
                .padding(.top,25)

                // 走路（walking）進度條：總共走了幾公里 / 走路這邊的下一個目標
                VStack(alignment: .leading){

                    ProgressView(value: walkingFraction, label: {
                        Label("旅程", systemImage:"figure.walk")},currentValueLabel:{Text(walkingText)})
                            .progressViewStyle(BarProgessStyle(color:.green,height: 26.0))  // 進度條厚度 50 → 26
                            .padding(.horizontal, 20)  // 只留左右的空間（上下各 20 拿掉）

                }
                // 回憶（memories）進度條：總共拍過幾張照片 / 回憶這邊的下一個目標
                VStack(alignment: .leading){

                    ProgressView(value: memoriesFraction, label: {
                        Label("回憶", systemImage:"photo.on.rectangle")},currentValueLabel:{Text(memoriesText)})
                            .progressViewStyle(BarProgessStyle(height: 26.0))  // 進度條厚度 50 → 26
                            .padding(.horizontal, 20)  // 只留左右的空間（上下各 20 拿掉）

                }
                // 美食（food）進度條：食物圖鑑收集了幾種 / 美食這邊的下一個目標（只有最高的「不可缺失」要收集全部）
                VStack(alignment: .leading){

                    ProgressView(value: foodsFraction, label: {
                        Label("美食", systemImage:"fork.knife")},currentValueLabel:{Text(foodsText)})
                            .progressViewStyle(BarProgessStyle(color:.orange,height: 26.0))  // 橘色：和旅程（綠）、回憶（黃）分得出來
                            .padding(.horizontal, 20)  // 只留左右的空間（和上面兩條一樣）

                }

                HStack{

                    // ARView 按鈕：點擊後開啟 AR 攝影機畫面
                    Button("ARView") {
                        ARMode = true
                    }
                    .padding(.horizontal, 40)
                    .padding(.vertical, 14)
                    .background(Color.white)
                    .foregroundColor(.orange)
                    .cornerRadius(14)
                    .font(.title3.bold())


                    // TripWith 按鈕：尚未實作功能（預留位置）
                    Button("Album"){
                        Album = true // 開相簿 true
                    }
                    .padding(.horizontal, 40)
                    .padding(.vertical, 14)
                    .background(Color.white)
                    .foregroundColor(.orange)
                    .cornerRadius(14)
                    .font(.title3.bold())

                }// HStack end


            } // VStack end

        } //Zstack end
        .presentationBackground(.clear)  // sheet 背景透明，顯示底層內容
        .onAppear {                                  // 面板打開時
            bond.refresh()                           // 重新讀回憶張數、問 iPhone 新走的距離
            checkUnlock()                            // 有沒有新解鎖的稱號
        }
        .onChange(of: bond.bondStage) {              // 關係階段變了（例如走路距離剛讀回來）
            checkUnlock()                            // 有沒有新解鎖的稱號
        }
        .alert("解鎖新稱號！", isPresented: $showUnlock) {        // 解鎖時跳出的提示
            Button("好", role: .cancel) { }                       // 關閉提示
        } message: {
            Text("你和貓咪的關係變成「\(unlockedNickname)」了")   // 提示內容
        }

        // ARMode 為 true 時，全螢幕彈出 AR 畫面
        .fullScreenCover(isPresented: $ARMode, onDismiss: {   // 關掉 AR 時（剛剛可能拍了照片）
            bond.refresh()                                     // 重新計算回憶和走路
            checkUnlock()                                      // 有沒有新解鎖的稱號
        }){
            PetARView()
        }
        
        // if Album true
        .sheet(isPresented: $Album){
            AlbumView()
        }
    }//body end

    // 走路進度條的比例（0 ~ 1）：總公里 ÷ 走路這邊的下一個目標；全部完成 → 1（滿）
    private var walkingFraction: Double {
        if let target = bond.nextWalkingTarget {      // 還有下一個目標？
            let fraction = bond.walkedKm / target     // 走了目標的幾成
            return min(fraction, 1)                   // 最多 1（滿）
        } else {
            return 1                                  // 全部完成 → 滿
        }
    }

    // 走路進度條上的字，例如「12.3 / 20 km」；全部完成 →「75.2 km ✓」
    private var walkingText: String {
        let walked = bond.walkedKm.formatted(.number.precision(.fractionLength(1)))  // 小數點後一位，例如 12.3
        if let target = bond.nextWalkingTarget {      // 還有下一個目標？
            return "\(walked) / \(target.formatted()) km"
        } else {
            return "\(walked) km ✓"
        }
    }

    // 回憶進度條的比例（0 ~ 1）：拍過的張數 ÷ 回憶這邊的下一個目標；全部完成 → 1（滿）
    private var memoriesFraction: Double {
        if let target = bond.nextMemoriesTarget {                 // 還有下一個目標？
            let fraction = Double(bond.memories) / Double(target) // 拍了目標的幾成
            return min(fraction, 1)                               // 最多 1（滿）
        } else {
            return 1                                              // 全部完成 → 滿
        }
    }

    // 回憶進度條上的字，例如「5 / 10」；全部完成 →「52 ✓」
    private var memoriesText: String {
        if let target = bond.nextMemoriesTarget {     // 還有下一個目標？
            return "\(bond.memories) / \(target)"
        } else {
            return "\(bond.memories) ✓"
        }
    }

    // 美食進度條的比例（0 ~ 1）：收集了幾種 ÷ 美食這邊的下一個目標；全部收集 → 1（滿）
    private var foodsFraction: Double {
        if let target = bond.nextFoodsTarget {                    // 還有下一個目標？
            let fraction = Double(bond.foods) / Double(target)    // 收集了目標的幾成
            return min(fraction, 1)                               // 最多 1（滿）
        } else {
            return 1                                              // 全部收集 → 滿
        }
    }

    // 美食進度條上的字，例如「5 / 24」；全部收集 →「24 ✓」
    private var foodsText: String {
        if let target = bond.nextFoodsTarget {        // 還有下一個目標？
            return "\(bond.foods) / \(target)"
        } else {
            return "\(bond.foods) ✓"
        }
    }

    // 稱號下面那行字：下一個稱號需要什麼；已經是最高的 → 恭喜
    private var nextNicknameText: String {
        if let next = bond.nextStage {                // 還有下一個稱號？
            var needs = "\(next.walkingKm.formatted()) km + \(next.memories) 張回憶"   // 每一關都要：走路 + 回憶
            if next.foods >= BondTuning.allFoods {    // 這一關要收集全部美食？（目前只有最高的「不可缺失」）
                needs += " + 全部美食"                // 收集了幾種：看下面「美食」那條（例如 5 / 24）
            } else if next.foods > 0 {                // 這一關要收集一部分美食？（目前沒有，以後改 BondTuning 才會用到）
                needs += " + \(next.foods) 種美食"
            }
            return "下一個：\(next.nickname)（\(needs)）"
        } else {
            return "已經是最高的關係了！"
        }
    }

    // 剛達到更高的關係階段 → 跳出「解鎖新稱號！」（每個稱號只跳一次）
    private func checkUnlock() {
        if let newNickname = bond.takeNewUnlock() {   // 有新解鎖的稱號？
            unlockedNickname = newNickname            // 記住是哪一個
            showUnlock = true                         // 跳出提示
        }
    }


} //View end

// 進度條樣式：可自訂顏色、高度，並在整條進度條的正中間疊加數值標籤
struct BarProgessStyle: ProgressViewStyle {

    var color:  Color = .yellow  // 進度條填充顏色
    var height: Double =  20.0  // 進度條高度
    var labelFontStyle: Font = .body  // 標籤文字字型

    // 建構自訂進度條外觀
    func makeBody(configuration: Configuration)-> some View{
        let progess = configuration.fractionCompleted ?? 0.0  // 完成比例（0.0~1.0）
        GeometryReader{ geometry in
            VStack(alignment: .leading, spacing: 4){  // 標籤和進度條之間只隔 4 點
                configuration.label.font(labelFontStyle)  // 標籤（如 "旅程"）
                    .labelStyle(FixedIconLabelStyle())     // 圖示放在一樣寬的格子裡 → 「旅程」「回憶」的字對齊
                RoundedRectangle(cornerRadius: 10.0)
                    .fill(Color(uiColor:.systemGray5))  // 背景軌道顏色
                    .frame(height: height)
                    .frame(width: geometry.size.width)
                    .overlay(alignment: .leading){
                        RoundedRectangle(cornerRadius: 10.0)
                            .fill(color)  // 填充顏色
                            .frame(width: geometry.size.width*progess)  // 依比例填充寬度
                    }
                    .overlay{  // 數值文字放在整條進度條的正中間（進度是 0 的時候也看得到）
                        if let currentValueLabel = configuration.currentValueLabel{
                            currentValueLabel
                                .font(.headline)
                                .foregroundStyle(.primary)  // 系統主要文字顏色：淺色模式黑字、深色模式白字
                        }
                    }
            }
        }
        .frame(minHeight: height + 26)  // 最少要放得下標籤＋進度條，不會被壓扁、蓋到下面的按鈕
    }
}

// 標籤樣式：圖示放在固定寬度的格子裡 → 不同圖示一樣寬，後面的字就會對齊
struct FixedIconLabelStyle: LabelStyle {
    var iconWidth: CGFloat = 28  // 圖示格子的寬度（點）：要放得下最寬的圖示（photo.on.rectangle）

    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 8) {                    // 圖示和字之間隔 8 點
            configuration.icon                  // 圖示（例如 figure.walk）
                .frame(width: iconWidth)        // 固定寬度，圖示放在格子正中間
            configuration.title                 // 字（例如「旅程」）
        }
    }
}
