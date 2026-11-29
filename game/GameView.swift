//
//  GameView.swift
//  Tap cat to show CatDetailView in sheet
//

import SwiftUI

// 遊戲主畫面：顯示 3D 貓咪，點擊貓咪會彈出詳細資訊面板
struct GameView: View {
    @Environment(\.dismiss) var dismiss  // 關掉這一頁：左上角的地圖按鈕用它回到地圖（MainView）
    @State private var showCatDetail = false  // 控制 CatDetailView sheet 是否顯示

    var body: some View {
        VStack(spacing: 0) {
            // 頂部標題列：「My Cat」在正中間，左邊是回地圖的按鈕（食物辨識只能在 AR 畫面打開）
            ZStack {
                // 標題：ZStack 會把它放在正中間，不會因為左邊有按鈕就被擠歪
                Text("My Cat")
                    .font(.title2)
                    .fontWeight(.bold)

                // 左邊的地圖按鈕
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

                    Spacer()                                  // 把地圖按鈕推到最左邊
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
                .presentationDetents([.height(370)])  // 300 → 370：多了「美食」進度條（BondProgress 的第三個任務）
                .presentationDragIndicator(.visible)
        }
    }
}
