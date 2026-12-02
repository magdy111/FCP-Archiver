// Copyright © 2026 Magdy Matbooly

import Foundation

// Maps status lines printed by the engine (archive.sh) to app strings, so any
// engine text shown in the UI follows the app language, even after it is switched.
// The "en"/"ar" values here must match what archive.sh prints, exactly.
// The matching Strings.swift entries (same keys) hold what the app shows instead.
enum EngineText {
    private struct Entry {
        let key: String
        let en: String
        let ar: String
    }

    private static let table: [Entry] = [
        Entry(key: "emTitle",       en: "Project Archive",                                            ar: "أرشيف المشروع"),
        Entry(key: "emLib",         en: "Library",                                                    ar: "المكتبة"),
        Entry(key: "emDest",        en: "Save location",                                              ar: "مكان الحفظ"),
        Entry(key: "emSize",        en: "Expected size",                                              ar: "الحجم المتوقع"),
        Entry(key: "emFree",        en: "Free space",                                                 ar: "المساحة الفاضية"),
        Entry(key: "emFiles",       en: "Files",                                                      ar: "عدد الملفات"),
        Entry(key: "emLinks",       en: "Linked media to be copied into the library",                 ar: "ميديا مربوطة هتتنسخ جوا المكتبة"),
        Entry(key: "emMissing",     en: "Missing media",                                              ar: "ميديا ناقصة (Missing)"),
        Entry(key: "emNomiss",      en: "No missing media",                                           ar: "مفيش ميديا ناقصة"),
        Entry(key: "emFonts",       en: "Custom fonts",                                               ar: "الخطوط المخصصة"),
        Entry(key: "emTempl",       en: "Motion templates",                                           ar: "قوالب Motion"),
        Entry(key: "emUsedt",       en: "Motion templates used by the project",                       ar: "قوالب Motion اللي المشروع بيستخدمها"),
        Entry(key: "emSkipped",     en: "Skipped (render, proxy and optimized files, Final Cut rebuilds them)", ar: "اللي بيتساب (ريندر وبروكسي وأوبتيمايزد، بيتعملوا تاني)"),
        Entry(key: "emNospace",     en: "Not enough free space. Pick another location.",              ar: "المساحة مش كفاية. اختار مكان تاني."),
        Entry(key: "emDry",         en: "This was a check only. Nothing was copied.",                 ar: "ده فحص بس، ما اتنسخش حاجة."),
        Entry(key: "emDone",        en: "Archive finished",                                           ar: "خلص الأرشيف"),
        Entry(key: "emResuming",    en: "Resuming from where it stopped (files already copied are skipped)", ar: "بيكمل الأرشفة من حيث وقفت (الملفات اللي اتنسخت قبل كده بتتخطى)"),
        Entry(key: "emInterrupted", en: "The copy stopped before it finished (drive unplugged or out of space?). The partial archive is kept. Open the app and press Resume.", ar: "النسخ وقف قبل ما يخلص (الهارد اتفصل أو المساحة خلصت؟). الأرشيف الجزئي محفوظ. شغّل التطبيق واضغط استكمال."),
        Entry(key: "emNoresume",    en: "The partial archive to resume from was not found",           ar: "ما لقيتش الأرشيف الجزئي عشان أكمل منه"),
        Entry(key: "emVerify",      en: "Verification: every file copied with the same size",         ar: "التحقق: كل الملفات اتنسخت بنفس الحجم"),
        Entry(key: "emVerifybad",   en: "Warning: some files differ in size or are missing",          ar: "تحذير: ملفات حجمها مختلف أو ناقصة"),
        Entry(key: "emFolder",      en: "Folder",                                                     ar: "الفولدر"),
        Entry(key: "emNolib",       en: "Library not found. It must be a .fcpbundle file.",           ar: "مش لاقي المكتبة. لازم تكون ملف بامتداد fcpbundle."),
        Entry(key: "emDestin",      en: "The save location is inside the library itself. Pick another one.", ar: "مكان الحفظ جوا المكتبة نفسها. اختار مكان تاني."),
        Entry(key: "emNote",        en: "Note",                                                       ar: "ملاحظة"),
        Entry(key: "emPacked",      en: "Packed into one file",                                       ar: "اتجمع في ملف واحد"),
        Entry(key: "emPackfail",    en: "Packing failed, plain folder kept",                          ar: "التجميع فشل، الفولدر العادي اتساب"),
        Entry(key: "emUnpacked",    en: "Unpacked to",                                                ar: "اتفك في"),
        Entry(key: "emBadopen",     en: "Could not open the image (wrong password?)",                 ar: "مقدرتش أفتح الملف (كلمة السر غلط؟)"),
        Entry(key: "emNomac",       en: "Needs macOS",                                                ar: "محتاج macOS"),
    ]

    // Prefix pass needs longest variants first ("Library not found..." before "Library",
    // "Motion templates used by the project" before "Motion templates").
    private static let byLength: [Entry] = table.sorted {
        max($0.en.count, $0.ar.count) > max($1.en.count, $1.ar.count)
    }

    // One engine line in the app language. Unknown lines are returned unchanged.
    static func localize(_ line: String) -> String {
        let s = line.trimmingCharacters(in: .whitespaces)
        for e in table where s == e.en || s == e.ar {
            return tr(e.key)
        }
        for e in byLength {
            for v in [e.en, e.ar] where s.hasPrefix(v) && s.count > v.count {
                let next = s[s.index(s.startIndex, offsetBy: v.count)]
                if next == ":" || next == " " || next == "(" {
                    return tr(e.key) + s.dropFirst(v.count)
                }
            }
        }
        return line
    }

    // A joined status line ("a · b · c") with each part localized.
    static func localizeBlock(_ text: String) -> String {
        text.split(separator: "·", omittingEmptySubsequences: false)
            .map { localize(String($0)) }
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .joined(separator: " · ")
    }
}
