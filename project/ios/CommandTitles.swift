import Foundation
import NaturalLanguage
import Translation

@objc(KRCommandTitles)
final class CommandTitles: NSObject {
    // KAG and its language patches use different captions for the same menus.
    private static let aliases: [String: String] = {
        let groups = [
            ["System", "システム", "系統", "系统"],
            ["Text", "文字表示", "文本顯示", "文本显示", "文字顯示", "文字显示", "Text Display"],
            ["Display", "画面", "畫面", "显示模式", "顯示模式", "显示", "顯示", "Display Mode"],
            ["Help", "ヘルプ", "幫助", "帮助", "說明", "说明"],
            ["Debug", "デバッグ", "除錯", "调试", "調試"],
            ["Load Bookmark", "栞をたどる", "讀取書籤", "读取书签"],
            ["Save Bookmark", "栞をはさむ", "插入書籤", "插入书签"],
            ["Save", "セーブ", "保存", "存檔", "存档"],
            ["Load", "ロード", "読込", "讀檔", "读档"],
            ["Quit", "終了", "ゲーム終了", "結束遊戲", "结束游戏", "退出"],
            ["Return to Title", "タイトルに戻る", "返回標題", "返回标题"],
            ["Text Speed", "文字速度", "文字表示速度", "文本速度"],
            ["Auto Mode", "オートモード", "自動模式", "自动模式"],
            ["Skip", "スキップ", "跳過", "跳过"],
            ["History", "履歴", "回想", "歷史", "历史"],
            ["Full Screen", "フルスクリーン", "全螢幕", "全屏"],
            ["Windowed", "ウィンドウ", "視窗模式", "窗口模式"],
            ["About", "バージョン情報", "版本資訊", "版本信息"],
            ["On", "オン", "開啟", "开启"], ["Off", "オフ", "關閉", "关闭"]
        ]
        var result: [String: String] = [:]
        for group in groups {
            for alias in group { result[alias.lowercased()] = group[0] }
        }
        return result
    }()

    @objc static func clean(_ caption: String) -> String {
        // Windows captions can contain both an accelerator and a tab-separated shortcut.
        let label = String(caption.prefix { $0 != "\t" }).precomposedStringWithCompatibilityMapping
        return label.replacingOccurrences(of: #"\s*\(&[A-Za-z0-9]\)"#, with: "", options: .regularExpression)
            .replacingOccurrences(of: #"&(&|[A-Za-z0-9])"#, with: "$1", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    @objc static func englishAlias(_ label: String) -> String? { aliases[label.lowercased()] }

    @objc(translate:completion:) static func translate(_ labels: [String], completion: @escaping ([String: String]) -> Void) {
        guard #available(iOS 26.0, *) else { completion([:]); return }
        Task { @MainActor in
            var result: [String: String] = [:]
            let target = Locale.Language(identifier: "en")
            let availability = LanguageAvailability()
            var sessions: [String: TranslationSession] = [:]
            for label in Set(labels) where !label.unicodeScalars.allSatisfy({ $0.isASCII }) {
                guard let code = NLLanguageRecognizer.dominantLanguage(for: label)?.rawValue,
                      code != "en" else { continue }
                let source = Locale.Language(identifier: code)
                guard await availability.status(from: source, to: target) == .installed else { continue }
                let session = sessions[code] ?? TranslationSession(installedSource: source, target: target)
                sessions[code] = session
                if let response = try? await session.translate(label) { result[label] = response.targetText }
            }
            completion(result)
        }
    }
}
