// 배포 게이트: 매년 반복 디데이는 어떤 날에 봐도 D+ 가 나오면 안 된다.
// 실행: sh scripts/predeploy.sh (공유 모델 파일과 함께 swiftc 로 컴파일한다)
import Foundation

let cal = Calendar.current
let start = cal.date(from: DateComponents(year: 2026, month: 1, day: 1))!
var originals: [Date] = []
for y in stride(from: 1950, through: 2030, by: 7) {
    for m in 1...12 {
        for d in [1, 15, 29, 30] {
            if let date = cal.date(from: DateComponents(year: y, month: m, day: d)) { originals.append(date) }
        }
    }
}

var failures = 0
/// 반복이 꺼진 채 저장된 옛 날을 읽는다 (고른 표시 yearlyChosen 이 없다)
func readOld(_ item: DDayItem) -> DDayItem {
    var json = try! JSONSerialization.jsonObject(with: JSONEncoder().encode(item)) as! [String: Any]
    json["yearlyChosen"] = nil
    return try! JSONDecoder().decode(DDayItem.self, from: JSONSerialization.data(withJSONObject: json))
}

// 매년 반복을 켠 날과, 반복이 꺼진 채 저장된 옛 생일
for (isLunar, old) in [(false, false), (true, false), (false, true), (true, true)] {
    for original in originals {
        let made = DDayItem(title: "생일", date: original, repeatsYearly: !old, isLunar: isLunar)
        let item = old ? readOld(made) : made
        for offset in stride(from: 0, to: 365 * 3, by: 3) {
            let ref = cal.date(byAdding: .day, value: offset, to: start)!.addingTimeInterval(13 * 3600)
            let diff = item.dayDifference(reference: ref)
            if diff < 0 || diff > 400 || item.countText(reference: ref).hasPrefix("D+") {
                failures += 1
                if failures <= 5 { print("❌ 음력=\(isLunar) 원래=\(original) 기준=\(ref) 차이=\(diff)") }
            }
        }
    }
}

// 설날은 한국 음력으로. 중국력은 2027 · 2028년 설날을 하루 이르게 낸다.
for (year, month, day) in [(2026, 2, 17), (2027, 2, 7), (2028, 1, 27)] {
    let seollal = KoreanLunar.occurrence(month: 1, day: 1, isLeap: false, inGregorianYear: year)
    if seollal.map({ cal.dateComponents([.year, .month, .day], from: $0) }) != DateComponents(year: year, month: month, day: day) {
        print("❌ \(year)년 설날이 \(month)월 \(day)일이 아니다: \(String(describing: seollal))")
        exit(1)
    }
}
print("✅ 설날: 한국 음력과 같음")

if failures > 0 {
    print("❌ 매년 반복 디데이에서 D+ 또는 이상한 값 \(failures)건")
    exit(1)
}
print("✅ 매년 반복 디데이: D+ 없음")
