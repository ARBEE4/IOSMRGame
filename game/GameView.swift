//
//  GameView.swift
//  Tap cat to show CatDetailView in sheet
//

import SwiftUI

// 遊戲主畫面：顯示 3D 貓咪，點擊貓咪會彈出詳細資訊面板
struct GameView: View {
    @Environment(\.dismiss) var dismiss  // 關掉這一頁：左上角的地圖按鈕用它回到地圖（MainView）
    @State private var showCatDetail = false  // 控制 CatDetailView sheet 是否顯示
    @State private var showFoodRecognizer = false  // 控制食物辨識 sheet 是否顯示

    var body: some View {
        VStack(spacing: 0) {
            // 頂部標題列：「My Cat」在正中間；左邊是回地圖的按鈕，右邊是食物辨識按鈕
            ZStack {
                // 標題：ZStack 會把它放在正中間，不會因為左右兩顆按鈕寬度不同就被擠歪
                Text("My Cat")
                    .font(.title2)
                    .fontWeight(.bold)

                // 左右兩邊的按鈕
                HStack {
                    // 左邊：地圖按鈕（取代原本的「<」）。
                    // GameView 是從地圖的貓掌按鈕推進來的一頁，所以 dismiss() 關掉這一頁，就回到地圖（MainView）
                    Button {
                        dismiss()                             // 關掉這一頁 → 回到地圖
                    } label: {
                        Image(systemName: "map")              // 地圖圖示
                            .font(.title2)                    // 和地圖右上角的房屋、首頁的齒輪一樣大
                            .foregroundColor(.accentColor)    // 和原本的圖示同一個顏色
                    }
                    .accessibilityLabel("回到地圖")             // VoiceOver 唸出來的名字

                    Spacer()                                  // 把兩顆按鈕推到左右兩邊

                    // 右邊：食物辨識按鈕（拍照或選相簿照片辨識食物、收進食物圖鑑，見 FoodRecognizer.swift）
                    Button(action: { showFoodRecognizer = true }) {
                        Label("食物", systemImage: "fork.knife")
                            .font(.subheadline.weight(.semibold))
                    }
                }
            }
            .padding()
            .background(Color.gray.opacity(0.1))

            // 3D 貓咪畫面，含隨機移動動畫；點擊貓咪時觸發 onCatTapped 轉到CatDetailView
            Cat3DView(onCatTapped: {
                showCatDetail = true
            })
                .frame(maxWidth: .infinity, maxHeight: .infinity)

        }
        .background {                                   // 在所有東西後面放背景（Cat3DView 的背景是透明的，所以草地會出現在貓咪後面）
            GrassBackgroundView()                       // 草地背景（GrassBackgroundView.swift）
        }
        .navigationTitle("")
        .navigationBarBackButtonHidden()

        // 點擊貓咪後，以 sheet 形式彈出詳細資訊面板
        .sheet(isPresented: $showCatDetail) {
            CatDetailView()
                .presentationDetents([.height(300)])  // 300 → 380：面板多了關係稱號那兩行
                .presentationDragIndicator(.visible)
        }
        // 食物辨識面板（右上角的「食物」按鈕打開）
        .sheet(isPresented: $showFoodRecognizer) {
            FoodRecognitionSheet { recognizedFood in
                print("辨識到的食物：\(recognizedFood)")   // 這裡只辨識、收進圖鑑；要餵貓咪請到 AR 畫面
            }
        }
    }
}
