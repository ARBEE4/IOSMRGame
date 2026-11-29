//
//  ARTipsView.swift
//  game
//
//  The notice that covers the AR screen (PetARView) every time it opens.
//    - One tip per page, in this order: light → floor → grab → pet → turn → feed → buttons (the list is ARTips.pages).
//    - Each page: big icon, title, one line saying why, then numbered steps ① ② ③ … with the details.
//    - Swipe left / right, or tap 「下一步」, to change page. The dots under the pages show which page is open.
//    - Close it with the last page's button 「我知道了，開始玩！」, or right away with the ✕ at the card's top-right.
//      Both call onClose, and PetARView fades the notice out.
//    - The ? button at the top-right of PetARView opens it again, from the first page.
//

import SwiftUI   // views, TabView (swipeable pages), animations

// ── One page of the notice ───────────────────────────────────────────
struct ARTip: Identifiable {
    let id: Int                // page number, 0 = first page (also the page's tag in the TabView and its dot)
    let systemImage: String    // SF Symbol name of the big icon at the top of the page
    let color: Color           // the icon's color
    let title: String          // big title, e.g. 光線要夠亮
    let intro: String          // one short line under the title: why this page matters
    let steps: [String]        // the numbered steps, shown as ① ② ③ … (at most 50: SF Symbols has 1.circle.fill to 50.circle.fill)
}

// ── All pages, in the order they are shown ───────────────────────────
// To change a sentence, or add / remove / reorder a tip or a step, only edit this list.
// Keep the ids 0, 1, 2 … in order: the 下一步 button and the dots count pages by these numbers.
enum ARTips {
    static let pages: [ARTip] = [
        ARTip(id: 0,
              systemImage: "sun.max.fill",             // sun
              color: .yellow,
              title: "光線要夠亮",
              intro: "AR 要靠相機看清楚地板和你的手。",
              steps: [
                  "在明亮的地方玩：白天靠近窗戶，晚上把燈打開。",
                  "不要對著窗戶或燈光拍：逆光時手會變暗，相機認不出手指。",
                  "綠色地板一直出不來，或手指上的圓點一閃一閃，通常就是太暗了。",
              ]),
        ARTip(id: 1,
              systemImage: "viewfinder",               // camera-scan corners
              color: .green,                           // same color as the floor the AR screen draws
              title: "先找地板",
              intro: "放下貓咪時，牠只能站在找到的水平面上（地板、桌面）。",
              steps: [
                  "手機鏡頭朝下，對著地板或桌面。",
                  "慢慢左右移動手機幾秒鐘，出現淡綠色的區域就是找到了。",
                  "繼續慢慢移動，綠色會越來越大，貓咪能站的地方也越多。",
                  "有花紋、有東西的地面比較好找；一整片純色的地面比較難。",
              ]),
        ARTip(id: 2,
              systemImage: "hand.pinch.fill",          // thumb and index finger pinching
              color: .blue,                            // same color as the index-finger dot
              title: "抓貓咪",
              intro: "用拇指和食指把貓咪捏起來。",
              steps: [
                  "把手伸到鏡頭前，讓手指在畫面裡：拇指會出現紅點，食指會出現藍點。",
                  "把兩個點移到貓咪的身上，拇指和食指捏在一起，藍點變綠就抓到了。",
                  "捏著不要放開，慢慢移動手，貓咪會跟著走；手動太快可能會抓丟。",
                  "手指張開就放下：碰到綠色會站上去，沒碰到就跳回你拿起牠的地方。",
              ]),
        ARTip(id: 3,
              systemImage: "hand.wave.fill",           // waving hand
              color: .pink,                            // like the hearts the cat shows
              title: "摸摸貓咪",
              intro: "像摸貓一樣，在牠上方揮揮手。",
              steps: [
                  "手掌張開、五指打開，不要捏著。",
                  "手放在貓咪上方左右揮：2 秒內換方向 3 次（例如 右→左→右→左）。",
                  "貓咪會坐下、歪頭、冒出愛心，大約 5 秒後起來繼續走。",
                  "剛放下貓咪時，先等半秒再揮；牠坐著的時候不能抓、也不能轉。",
              ]),
        ARTip(id: 4,
              systemImage: "hand.draw.fill",           // finger sliding on the screen
              color: .purple,
              title: "幫貓咪轉方向",
              intro: "用手指滑螢幕，不是用鏡頭前的手。",
              steps: [
                  "一根手指按在螢幕上沒有按鈕的地方。",
                  "左右滑動，貓咪會在原地轉身；從螢幕最左邊滑到最右邊，大約轉半圈。",
                  "只看左右：上下滑不會轉。",
              ]),
        ARTip(id: 5,
              systemImage: "takeoutbag.and.cup.and.straw.fill",  // same icon as the 餵食 button
              color: .green,                           // same color as the 餵食 button
              title: "餵貓咪",
              intro: "拍下食物給貓咪吃，還能收集食物圖鑑。",
              steps: [
                  "按下面綠色的「餵食」。",
                  "選「拍照辨識」拍下食物，或用「相簿選圖」選一張食物照片。",
                  "辨識成功就會收進圖鑑；認不出來時，靠近食物一點再拍一張。",
                  "按「在 AR 畫面投餵此食物」：食物飛過來，貓咪坐下、歪頭、冒愛心。",
                  "按右上角「食物圖鑑」看收集成果。",
              ]),
        ARTip(id: 6,
              systemImage: "hand.tap.fill",            // finger tapping a button
              color: .orange,                          // same color as the buttons
              title: "畫面上的按鈕",
              intro: "找不到貓咪、想拍照、想再看一次說明。",
              steps: [
                  "Reset Cat：貓咪不見或抓不到時按一下，牠會回到鏡頭前約 50 公分。",
                  "相機：把畫面拍進相簿，拍得到貓咪，拍不到按鈕和綠色地板。",
                  "有開定位的話，照片也會出現在地圖的「回憶」上。",
                  "右上角的 ? 可以再看一次說明；左上角的 ✕ 會離開 AR。",
              ]),
    ]
}

// ── The notice: dark background + card (pages, dots, button, ✕) ─────
struct ARTipsView: View {
    let onClose: () -> Void      // what to do when the notice closes (the last page's button or the ✕). PetARView: hide it
    @State private var page = 0  // the page showing now (0 = first). Each time the notice opens, it starts again at 0.

    var body: some View {
        ZStack {
            // Dark see-through layer over the whole screen. The card is easier to read,
            // and this layer catches every touch, so nothing behind it reacts while the notice is open
            // (the Reset Cat / camera buttons, turning the cat with one finger).
            Color.black.opacity(0.55)
                .ignoresSafeArea()

            // The card
            VStack(spacing: 18) {
                // Swipeable pages: swiping changes `page`, and changing `page` (下一步) turns the page
                TabView(selection: $page) {
                    ForEach(ARTips.pages) { tip in          // one page per tip
                        ARTipPage(tip: tip)                 // icon + title + intro + steps
                            .tag(tip.id)                    // the value of `page` that shows this page
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))  // page style. Hide the built-in white dots (hard to see on the light card); our own dots are below
                .frame(height: 400)                         // a paged TabView doesn't take its pages' height, so it gets a fixed one (fits the longest page; longer ones scroll)

                // Page dots: the open page is orange, the others gray
                HStack(spacing: 8) {
                    ForEach(ARTips.pages) { tip in          // one dot per page
                        Circle()
                            .fill(dotColor(for: tip.id))    // orange or gray
                            .frame(width: 8, height: 8)     // small dot
                    }
                }

                // 「下一步」 on every page except the last; 「我知道了，開始玩！」 on the last
                Button {
                    buttonTapped()
                } label: {
                    Text(buttonTitle)
                        .font(.title3.bold())                                            // same font as Reset Cat
                        .foregroundStyle(.white)                                         // white text
                        .frame(maxWidth: .infinity)                                      // as wide as the card
                        .padding(.vertical, 14)                                          // same height as Reset Cat
                        .background(Color.orange, in: RoundedRectangle(cornerRadius: 14)) // same orange and corners as Reset Cat / camera
                }
            }
            .padding(24)                                                                 // space inside the card
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 24))        // frosted card (same material as the map's cards)
            .overlay(alignment: .topTrailing) {                                          // on top of the card, in its top-right corner
                closeButton                                                              // the ✕ (below)
            }
            .shadow(radius: 10)                                                          // soft shadow so the card stands out
            .padding(.horizontal, 24)                                                    // space between the card and the screen edges
        }
    }

    // ✕ at the card's top-right: closes the notice right away, from any page (same as 「我知道了，開始玩！」)
    private var closeButton: some View {
        Button {
            onClose()                                // PetARView fades the notice out
        } label: {
            Image(systemName: "xmark.circle.fill")   // round ✕ icon
                .font(.title)                        // about 28 pt
                .symbolRenderingMode(.hierarchical)  // light circle with a darker ✕, like iOS's own close buttons
                .foregroundStyle(.secondary)         // gray: easy to see, but quieter than the orange button
                .padding(10)                         // space from the card's corner, and a bigger area to tap (about 48 × 48 pt)
                .contentShape(Rectangle())           // the padding counts as part of the button too, so a near-miss still works
        }
        .accessibilityLabel("關閉說明")                // what VoiceOver reads for this button
    }

    // True when the last page is open
    private var isLastPage: Bool {
        if page >= ARTips.pages.count - 1 {         // last page number = number of pages − 1
            return true
        } else {
            return false
        }
    }

    // The button's text
    private var buttonTitle: String {
        if isLastPage {
            return "我知道了，開始玩！"               // last page → start playing
        } else {
            return "下一步"                         // other pages → next page
        }
    }

    // A page dot's color
    private func dotColor(for pageNumber: Int) -> Color {
        if pageNumber == page {
            return Color.orange                     // the page that's open
        } else {
            return Color.gray.opacity(0.4)          // the other pages
        }
    }

    // The button was tapped
    private func buttonTapped() {
        if isLastPage {
            onClose()                               // last page → close the notice (PetARView fades it out)
        } else {
            withAnimation(.easeInOut(duration: 0.3)) {
                page += 1                           // other pages → slide to the next page
            }
        }
    }
}

// ── One page: icon, title, intro, numbered steps ─────────────────────
private struct ARTipPage: View {
    let tip: ARTip                                  // what this page shows

    var body: some View {
        // Scrolls only when the page doesn't fit (a small iPhone, or a very large text size)
        ScrollView {
            VStack(spacing: 12) {
                Image(systemName: tip.systemImage)
                    .font(.system(size: 50))        // big icon
                    .foregroundStyle(tip.color)     // the tip's color
                    .frame(height: 60)              // same height on every page, so the titles line up when swiping
                Text(tip.title)
                    .font(.title2.bold())           // big bold title
                Text(tip.intro)
                    .font(.subheadline)             // a bit smaller than the steps
                    .foregroundStyle(.secondary)    // lighter: the intro is the "why", the steps are the "how"
                    .multilineTextAlignment(.center) // centered, like the title

                // The numbered steps ① ② ③ …
                VStack(alignment: .leading, spacing: 10) {                     // steps lined up on the left, 10 pt apart
                    ForEach(tip.steps.indices, id: \.self) { index in          // index = 0, 1, 2 … (one per step)
                        HStack(alignment: .firstTextBaseline, spacing: 8) {    // number and the first line of text sit on the same line
                            Image(systemName: "\(index + 1).circle.fill")      // the step number in a circle (step 1 → "1.circle.fill")
                                .foregroundStyle(.orange)                      // orange, like the buttons
                            Text(tip.steps[index])                             // the step's text
                                .lineSpacing(2)                                // a little space between wrapped lines
                                .fixedSize(horizontal: false, vertical: true)  // always wrap onto more lines, never cut off with "…"
                        }
                    }
                }
                .font(.callout)                                    // text size of the steps (the number circles follow it)
                .frame(maxWidth: .infinity, alignment: .leading)   // the list uses the full width and starts at the left
                .padding(.top, 4)                                  // a bit more space between the intro and step 1
            }
            .frame(maxWidth: .infinity)             // use the full width, so the icon, title and intro are centered
            .padding(.top, 8)                       // small space above the icon
        }
        .scrollBounceBehavior(.basedOnSize)         // pages that fit don't bounce when touched
    }
}

// Xcode preview: look at every page without opening the AR camera
#Preview {
    ZStack {
        Color.gray                                  // stand-in for the camera picture
        ARTipsView(onClose: {})                     // the buttons do nothing in the preview
    }
}
