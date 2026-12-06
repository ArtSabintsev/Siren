import XCTest
@testable import Siren

final class LocalizationTests: XCTestCase {

    func testAllLanguagesResolveAndFormatMessage() {
        XCTAssertEqual(Localization.Language.allCases.count, 43)

        for language in Localization.Language.allCases {
            let localization = Localization(appName: "TestApp", andForceLanguageLocalization: language)

            let title = localization.alertTitle()
            let update = localization.updateButtonTitle()
            let nextTime = localization.nextTimeButtonTitle()
            let skip = localization.skipButtonTitle()
            let message = localization.alertMessage(forCurrentAppStoreVersion: "2.0.0")

            XCTAssertFalse(title.isEmpty, "Empty title for \(language)")
            XCTAssertFalse(update.isEmpty, "Empty update button for \(language)")
            XCTAssertFalse(nextTime.isEmpty, "Empty next time button for \(language)")
            XCTAssertFalse(skip.isEmpty, "Empty skip button for \(language)")
            XCTAssertTrue(message.contains("TestApp"), "Message missing app name for \(language): \(message)")
            XCTAssertTrue(message.contains("2.0.0"), "Message missing version for \(language): \(message)")
        }
    }

    private struct ExpectedLocalization {
        let language: Localization.Language
        let title: String
        let nextTime: String
        let skip: String
        let update: String
    }

    private static let expectedLocalizations: [ExpectedLocalization] = [
        .init(language: .arabic, title: "التحديث متوفر", nextTime: "المرة التالية", skip: "تخطى عن هذه النسخة", update: "تحديث"),
        .init(language: .armenian, title: "Թարմացումը հասանելի Է", nextTime: "Հաջորդ անգամ", skip: "Բաց թողնել այս տարբերակը", update: "Թարմացնել"),
        .init(language: .basque, title: "Eguneratzea erabilgarri", nextTime: "Hurrengo batean", skip: "Bertsio honetatik jauzi egin", update: "Eguneratu"),
        .init(language: .chineseSimplified, title: "更新可用", nextTime: "下一次", skip: "跳过此版本", update: "更新"),
        .init(language: .chineseTraditional, title: "有更新可用", nextTime: "下次", skip: "跳過此版本", update: "更新"),
        .init(language: .croatian, title: "Novo ažuriranje je dostupno", nextTime: "Sljedeći put", skip: "Preskoči ovu verziju", update: "Ažuriraj"),
        .init(language: .czech, title: "Aktualizace dostupná", nextTime: "Příště", skip: "Přeskočit tuto verzi", update: "Aktualizovat"),
        .init(language: .danish, title: "Tilgængelig opdatering", nextTime: "Næste gang", skip: "Spring denne version over", update: "Opdater"),
        .init(language: .dutch, title: "Update beschikbaar", nextTime: "Volgende keer", skip: "Sla deze versie over", update: "Updaten"),
        .init(language: .english, title: "Update Available", nextTime: "Next time", skip: "Skip this version", update: "Update"),
        .init(language: .estonian, title: "Uuendus saadaval", nextTime: "Järgmisel korral", skip: "Jäta see version vahele", update: "Uuenda"),
        .init(language: .finnish, title: "Päivitys saatavilla", nextTime: "Ensi kerralla", skip: "Jätä tämä versio väliin", update: "Päivitys"),
        .init(language: .french, title: "Mise à jour disponible", nextTime: "La prochaine fois", skip: "Sauter cette version", update: "Mettre à jour"),
        .init(language: .german, title: "Update erhältlich", nextTime: "Später", skip: "Diese Version überspringen", update: "Update"),
        .init(language: .greek, title: "Διαθέσιμη Ενημέρωση", nextTime: "Άλλη φορά", skip: "Αγνόησε αυτήν την έκδοση", update: "Αναβάθμιση"),
        .init(language: .hebrew, title: "עדכון זמין", nextTime: "בפעם הבאה", skip: "דלג על גרסה זו", update: "עדכן"),
        .init(language: .hungarian, title: "Új frissítés érhető el", nextTime: "Később", skip: "Ennél a verziónál ne figyelmeztessen", update: "Frissítés"),
        .init(language: .indonesian, title: "Pembaruan Tersedia", nextTime: "Lain kali", skip: "Lewati versi ini", update: "Perbarui"),
        .init(language: .italian, title: "Aggiornamento disponibile", nextTime: "La prossima volta", skip: "Salta questa versione", update: "Aggiorna"),
        .init(language: .japanese, title: "アップデートのお知らせ", nextTime: "次回", skip: "このバージョンをスキップ", update: "アップデート"),
        .init(language: .korean, title: "업데이트 가능", nextTime: "다음에", skip: "이 버전 건너뜀", update: "업데이트"),
        .init(language: .latvian, title: "Atjauninājums pieejams", nextTime: "Nākamreiz", skip: "Izlaist šo versiju", update: "Atjaunināt"),
        .init(language: .lithuanian, title: "Atnaujinimas", nextTime: "Kitą kartą", skip: "Praleisti šią versiją", update: "Atnaujinti"),
        .init(language: .malay, title: "Versi Terkini", nextTime: "Lain kali", skip: "Langkau versi ini", update: "Muat turun"),
        .init(language: .norwegian, title: "Oppdatering tilgjengelig", nextTime: "Neste gang", skip: "Hopp over denne versjonen", update: "Oppdater"),
        .init(language: .persian, title: "بروزرسانی در دسترس", nextTime: "دفعه بعد", skip: "رد این نسخه", update: "بروزرسانی"),
        .init(language: .persianAfghanistan, title: "بروزرسانی در دسترس", nextTime: "دگر بار", skip: "رد این نسخه", update: "بروزرسانی"),
        .init(language: .persianIran, title: "بروزرسانی در دسترس", nextTime: "دفعه بعد", skip: "رد این نسخه", update: "بروزرسانی"),
        .init(language: .polish, title: "Aktualizacja dostępna", nextTime: "Następnym razem", skip: "Pomiń wersję", update: "Zaktualizuj"),
        .init(language: .portugueseBrazil, title: "Atualização disponível", nextTime: "Próxima vez", skip: "Ignorar esta versão", update: "Atualizar"),
        .init(language: .portuguesePortugal, title: "Nova actualização disponível", nextTime: "Próxima vez", skip: "Ignorar esta versão", update: "Actualizar"),
        .init(language: .romanian, title: "Actualizare disponibilă", nextTime: "Data viitoare", skip: "Ignor această versiune", update: "Actualizare"),
        .init(language: .russian, title: "Доступно обновление", nextTime: "В следующий раз", skip: "Пропустить эту версию", update: "Обновить"),
        .init(language: .serbianCyrillic, title: "Ажурирање доступно", nextTime: "Следећи пут", skip: "Прескочи ову верзију", update: "Ажурирај"),
        .init(language: .serbianLatin, title: "Ažuriranje dostupno", nextTime: "Sledeći put", skip: "Preskoči ovu verziju", update: "Ažuriraj"),
        .init(language: .slovenian, title: "Posodobitev aplikacije", nextTime: "Naslednjič", skip: "Ne želim", update: "Namesti"),
        .init(language: .spanish, title: "Actualización disponible", nextTime: "La próxima vez", skip: "Saltar esta versión", update: "Actualizar"),
        .init(language: .swedish, title: "Tillgänglig uppdatering", nextTime: "Nästa gång", skip: "Hoppa över den här versionen", update: "Uppdatera"),
        .init(language: .thai, title: "มีการอัพเดท", nextTime: "ไว้คราวหน้า", skip: "ข้ามเวอร์ชั่นนี้", update: "อัพเดท"),
        .init(language: .turkish, title: "Güncelleme Mevcut", nextTime: "Daha sonra", skip: "Boşver", update: "Güncelle"),
        .init(language: .ukrainian, title: "Доступне Оновлення", nextTime: "Наступного разу", skip: "Пропустити версію", update: "Оновити"),
        .init(language: .urdu, title: "نیا اپڈیٹ", nextTime: "اگلی مرتبہ", skip: "اس ورزن کو چھوڑ دیں", update: "اپڈیٹ کریں"),
        .init(language: .vietnamese, title: "Cập nhật mới", nextTime: "Lần tới", skip: "Bỏ qua phiên bản này", update: "Cập nhật")
    ]

    func testAllLocalizationTablesMatchExpectedStrings() {
        XCTAssertEqual(Set(Self.expectedLocalizations.map(\.language)), Set(Localization.Language.allCases))

        for entry in Self.expectedLocalizations {
            XCTAssertEqual(
                Bundle.localizedString(forKey: "Update Available", andForceLocalization: entry.language),
                entry.title,
                "Title mismatch for \(entry.language)"
            )
            XCTAssertEqual(
                Bundle.localizedString(forKey: "Next time", andForceLocalization: entry.language),
                entry.nextTime,
                "Next time mismatch for \(entry.language)"
            )
            XCTAssertEqual(
                Bundle.localizedString(forKey: "Skip this version", andForceLocalization: entry.language),
                entry.skip,
                "Skip mismatch for \(entry.language)"
            )
            XCTAssertEqual(
                Bundle.localizedString(forKey: "Update", andForceLocalization: entry.language),
                entry.update,
                "Update mismatch for \(entry.language)"
            )
        }
    }
}
