import Foundation

// Generated from FinFlow-Card-Design-Kit manifest/banks.json (plus HXB, Fubon, TD US).
// Official bank logos are not bundled; logoAssetName stays nil until licensed assets exist.

struct CardIssuer: Identifiable, Hashable {
    let id: String
    let nameZh: String
    let nameLocal: String
    let displayCode: String
    let region: String
    let suggestedCardTheme: String
    let defaultThemeID: String
    let logoAssetName: String?

    var localizedName: String {
        let zh = nameZh.trimmingCharacters(in: .whitespacesAndNewlines)
        if zh.isEmpty { return nameLocal }
        return zh
    }

    var searchText: String {
        [nameZh, nameLocal, displayCode, id, region].joined(separator: " ")
    }
}

enum CardIssuerRegistry {
    static let all: [CardIssuer] = [
        CardIssuer(
            id: "icbc",
            nameZh: "中国工商银行",
            nameLocal: "工商银行",
            displayCode: "ICBC",
            region: "中国大陆",
            suggestedCardTheme: "deep-red",
            defaultThemeID: "obsidian-premium",
            logoAssetName: nil
        ),
        CardIssuer(
            id: "ccb",
            nameZh: "中国建设银行",
            nameLocal: "建设银行",
            displayCode: "CCB",
            region: "中国大陆",
            suggestedCardTheme: "navy-blue",
            defaultThemeID: "deep-ocean-geometric",
            logoAssetName: nil
        ),
        CardIssuer(
            id: "abc",
            nameZh: "中国农业银行",
            nameLocal: "农业银行",
            displayCode: "ABC",
            region: "中国大陆",
            suggestedCardTheme: "emerald",
            defaultThemeID: "emerald-architecture",
            logoAssetName: nil
        ),
        CardIssuer(
            id: "boc",
            nameZh: "中国银行",
            nameLocal: "中国银行",
            displayCode: "BOC",
            region: "中国大陆",
            suggestedCardTheme: "red",
            defaultThemeID: "obsidian-premium",
            logoAssetName: nil
        ),
        CardIssuer(
            id: "bocom",
            nameZh: "交通银行",
            nameLocal: "交通银行",
            displayCode: "BOCOM",
            region: "中国大陆",
            suggestedCardTheme: "deep-blue",
            defaultThemeID: "deep-ocean-geometric",
            logoAssetName: nil
        ),
        CardIssuer(
            id: "cmb",
            nameZh: "招商银行",
            nameLocal: "招商银行",
            displayCode: "CMB",
            region: "中国大陆",
            suggestedCardTheme: "deep-blue",
            defaultThemeID: "deep-ocean-geometric",
            logoAssetName: nil
        ),
        CardIssuer(
            id: "citic",
            nameZh: "中信银行",
            nameLocal: "中信银行",
            displayCode: "CITIC",
            region: "中国大陆",
            suggestedCardTheme: "red",
            defaultThemeID: "obsidian-premium",
            logoAssetName: nil
        ),
        CardIssuer(
            id: "cib",
            nameZh: "兴业银行",
            nameLocal: "兴业银行",
            displayCode: "CIB",
            region: "中国大陆",
            suggestedCardTheme: "blue",
            defaultThemeID: "cobalt-orbit",
            logoAssetName: nil
        ),
        CardIssuer(
            id: "pingan",
            nameZh: "平安银行",
            nameLocal: "平安银行",
            displayCode: "PINGAN",
            region: "中国大陆",
            suggestedCardTheme: "orange",
            defaultThemeID: "titanium-platinum",
            logoAssetName: nil
        ),
        CardIssuer(
            id: "ceb",
            nameZh: "中国光大银行",
            nameLocal: "光大银行",
            displayCode: "CEB",
            region: "中国大陆",
            suggestedCardTheme: "yellow-blue",
            defaultThemeID: "titanium-platinum",
            logoAssetName: nil
        ),
        CardIssuer(
            id: "cmbc",
            nameZh: "中国民生银行",
            nameLocal: "民生银行",
            displayCode: "CMBC",
            region: "中国大陆",
            suggestedCardTheme: "blue",
            defaultThemeID: "cobalt-orbit",
            logoAssetName: nil
        ),
        CardIssuer(
            id: "cgb",
            nameZh: "广发银行",
            nameLocal: "广发银行",
            displayCode: "CGB",
            region: "中国大陆",
            suggestedCardTheme: "red",
            defaultThemeID: "obsidian-premium",
            logoAssetName: nil
        ),
        CardIssuer(
            id: "spdb",
            nameZh: "浦发银行",
            nameLocal: "浦发银行",
            displayCode: "SPDB",
            region: "中国大陆",
            suggestedCardTheme: "blue",
            defaultThemeID: "cobalt-orbit",
            logoAssetName: nil
        ),
        CardIssuer(
            id: "psbc",
            nameZh: "中国邮政储蓄银行",
            nameLocal: "邮储银行",
            displayCode: "PSBC",
            region: "中国大陆",
            suggestedCardTheme: "green",
            defaultThemeID: "emerald-architecture",
            logoAssetName: nil
        ),
        CardIssuer(
            id: "bob",
            nameZh: "北京银行",
            nameLocal: "北京银行",
            displayCode: "BOB",
            region: "中国大陆",
            suggestedCardTheme: "blue",
            defaultThemeID: "cobalt-orbit",
            logoAssetName: nil
        ),
        CardIssuer(
            id: "bos",
            nameZh: "上海银行",
            nameLocal: "上海银行",
            displayCode: "BOS",
            region: "中国大陆",
            suggestedCardTheme: "blue",
            defaultThemeID: "cobalt-orbit",
            logoAssetName: nil
        ),
        CardIssuer(
            id: "nbcb",
            nameZh: "宁波银行",
            nameLocal: "宁波银行",
            displayCode: "NBCB",
            region: "中国大陆",
            suggestedCardTheme: "blue",
            defaultThemeID: "cobalt-orbit",
            logoAssetName: nil
        ),
        CardIssuer(
            id: "bankofjiangsu",
            nameZh: "江苏银行",
            nameLocal: "江苏银行",
            displayCode: "BANKOFJIANGSU",
            region: "中国大陆",
            suggestedCardTheme: "blue",
            defaultThemeID: "cobalt-orbit",
            logoAssetName: nil
        ),
        CardIssuer(
            id: "hsbc",
            nameZh: "汇丰银行",
            nameLocal: "HSBC",
            displayCode: "HSBC",
            region: "香港",
            suggestedCardTheme: "red-white",
            defaultThemeID: "obsidian-premium",
            logoAssetName: nil
        ),
        CardIssuer(
            id: "hangseng",
            nameZh: "恒生银行",
            nameLocal: "恒生银行",
            displayCode: "HANGSENG",
            region: "香港",
            suggestedCardTheme: "green",
            defaultThemeID: "emerald-architecture",
            logoAssetName: nil
        ),
        CardIssuer(
            id: "bochk",
            nameZh: "中银香港",
            nameLocal: "中银香港",
            displayCode: "BOCHK",
            region: "香港",
            suggestedCardTheme: "red",
            defaultThemeID: "obsidian-premium",
            logoAssetName: nil
        ),
        CardIssuer(
            id: "scb-hk",
            nameZh: "渣打银行",
            nameLocal: "渣打银行",
            displayCode: "SCB-HK",
            region: "香港",
            suggestedCardTheme: "green",
            defaultThemeID: "emerald-architecture",
            logoAssetName: nil
        ),
        CardIssuer(
            id: "bea",
            nameZh: "东亚银行",
            nameLocal: "东亚银行",
            displayCode: "BEA",
            region: "香港",
            suggestedCardTheme: "red",
            defaultThemeID: "obsidian-premium",
            logoAssetName: nil
        ),
        CardIssuer(
            id: "za",
            nameZh: "众安银行",
            nameLocal: "ZA Bank",
            displayCode: "ZA",
            region: "香港",
            suggestedCardTheme: "purple",
            defaultThemeID: "polyhedral-signature",
            logoAssetName: nil
        ),
        CardIssuer(
            id: "dbs-hk",
            nameZh: "星展银行香港",
            nameLocal: "DBS",
            displayCode: "DBS-HK",
            region: "香港",
            suggestedCardTheme: "red",
            defaultThemeID: "obsidian-premium",
            logoAssetName: nil
        ),
        CardIssuer(
            id: "chase",
            nameZh: "摩根大通",
            nameLocal: "Chase",
            displayCode: "CHASE",
            region: "美国",
            suggestedCardTheme: "blue",
            defaultThemeID: "cobalt-orbit",
            logoAssetName: nil
        ),
        CardIssuer(
            id: "bofa",
            nameZh: "美国银行",
            nameLocal: "Bank of America",
            displayCode: "BOFA",
            region: "美国",
            suggestedCardTheme: "red-blue",
            defaultThemeID: "graphite-facets",
            logoAssetName: nil
        ),
        CardIssuer(
            id: "wellsfargo",
            nameZh: "富国银行",
            nameLocal: "Wells Fargo",
            displayCode: "WELLSFARGO",
            region: "美国",
            suggestedCardTheme: "red-yellow",
            defaultThemeID: "obsidian-premium",
            logoAssetName: nil
        ),
        CardIssuer(
            id: "citi",
            nameZh: "花旗银行",
            nameLocal: "Citi",
            displayCode: "CITI",
            region: "美国",
            suggestedCardTheme: "blue",
            defaultThemeID: "cobalt-orbit",
            logoAssetName: nil
        ),
        CardIssuer(
            id: "capitalone",
            nameZh: "Capital One",
            nameLocal: "Capital One",
            displayCode: "CAPITALONE",
            region: "美国",
            suggestedCardTheme: "blue-red",
            defaultThemeID: "deep-ocean-geometric",
            logoAssetName: nil
        ),
        CardIssuer(
            id: "discover",
            nameZh: "Discover",
            nameLocal: "Discover",
            displayCode: "DISCOVER",
            region: "美国",
            suggestedCardTheme: "orange",
            defaultThemeID: "titanium-platinum",
            logoAssetName: nil
        ),
        CardIssuer(
            id: "pnc",
            nameZh: "PNC",
            nameLocal: "PNC",
            displayCode: "PNC",
            region: "美国",
            suggestedCardTheme: "orange",
            defaultThemeID: "titanium-platinum",
            logoAssetName: nil
        ),
        CardIssuer(
            id: "schwab",
            nameZh: "Charles Schwab",
            nameLocal: "Schwab",
            displayCode: "SCHWAB",
            region: "美国",
            suggestedCardTheme: "blue",
            defaultThemeID: "cobalt-orbit",
            logoAssetName: nil
        ),
        CardIssuer(
            id: "hsbc-uk",
            nameZh: "汇丰银行英国",
            nameLocal: "HSBC UK",
            displayCode: "HSBC-UK",
            region: "英国",
            suggestedCardTheme: "red-white",
            defaultThemeID: "obsidian-premium",
            logoAssetName: nil
        ),
        CardIssuer(
            id: "barclays",
            nameZh: "巴克莱银行",
            nameLocal: "Barclays",
            displayCode: "BARCLAYS",
            region: "英国",
            suggestedCardTheme: "blue",
            defaultThemeID: "cobalt-orbit",
            logoAssetName: nil
        ),
        CardIssuer(
            id: "lloyds",
            nameZh: "劳埃德银行",
            nameLocal: "Lloyds",
            displayCode: "LLOYDS",
            region: "英国",
            suggestedCardTheme: "green",
            defaultThemeID: "emerald-architecture",
            logoAssetName: nil
        ),
        CardIssuer(
            id: "natwest",
            nameZh: "NatWest",
            nameLocal: "NatWest",
            displayCode: "NATWEST",
            region: "英国",
            suggestedCardTheme: "purple",
            defaultThemeID: "polyhedral-signature",
            logoAssetName: nil
        ),
        CardIssuer(
            id: "monzo",
            nameZh: "Monzo",
            nameLocal: "Monzo",
            displayCode: "MONZO",
            region: "英国",
            suggestedCardTheme: "coral",
            defaultThemeID: "obsidian-premium",
            logoAssetName: nil
        ),
        CardIssuer(
            id: "revolut",
            nameZh: "Revolut",
            nameLocal: "Revolut",
            displayCode: "REVOLUT",
            region: "英国",
            suggestedCardTheme: "black",
            defaultThemeID: "graphite-facets",
            logoAssetName: nil
        ),
        CardIssuer(
            id: "starling",
            nameZh: "Starling Bank",
            nameLocal: "Starling",
            displayCode: "STARLING",
            region: "英国",
            suggestedCardTheme: "navy",
            defaultThemeID: "deep-ocean-geometric",
            logoAssetName: nil
        ),
        CardIssuer(
            id: "bnp",
            nameZh: "法国巴黎银行",
            nameLocal: "BNP Paribas",
            displayCode: "BNP",
            region: "欧洲",
            suggestedCardTheme: "green",
            defaultThemeID: "emerald-architecture",
            logoAssetName: nil
        ),
        CardIssuer(
            id: "db",
            nameZh: "德意志银行",
            nameLocal: "Deutsche Bank",
            displayCode: "DB",
            region: "欧洲",
            suggestedCardTheme: "blue",
            defaultThemeID: "cobalt-orbit",
            logoAssetName: nil
        ),
        CardIssuer(
            id: "santander",
            nameZh: "桑坦德银行",
            nameLocal: "Santander",
            displayCode: "SANTANDER",
            region: "欧洲",
            suggestedCardTheme: "red",
            defaultThemeID: "obsidian-premium",
            logoAssetName: nil
        ),
        CardIssuer(
            id: "ing",
            nameZh: "ING",
            nameLocal: "ING",
            displayCode: "ING",
            region: "欧洲",
            suggestedCardTheme: "orange",
            defaultThemeID: "titanium-platinum",
            logoAssetName: nil
        ),
        CardIssuer(
            id: "n26",
            nameZh: "N26",
            nameLocal: "N26",
            displayCode: "N26",
            region: "欧洲",
            suggestedCardTheme: "black",
            defaultThemeID: "graphite-facets",
            logoAssetName: nil
        ),
        CardIssuer(
            id: "mufg",
            nameZh: "三菱日联银行",
            nameLocal: "MUFG",
            displayCode: "MUFG",
            region: "日本",
            suggestedCardTheme: "red",
            defaultThemeID: "obsidian-premium",
            logoAssetName: nil
        ),
        CardIssuer(
            id: "smbc",
            nameZh: "三井住友银行",
            nameLocal: "SMBC",
            displayCode: "SMBC",
            region: "日本",
            suggestedCardTheme: "green",
            defaultThemeID: "emerald-architecture",
            logoAssetName: nil
        ),
        CardIssuer(
            id: "mizuho",
            nameZh: "瑞穗银行",
            nameLocal: "Mizuho",
            displayCode: "MIZUHO",
            region: "日本",
            suggestedCardTheme: "blue",
            defaultThemeID: "cobalt-orbit",
            logoAssetName: nil
        ),
        CardIssuer(
            id: "rakuten",
            nameZh: "乐天银行",
            nameLocal: "Rakuten",
            displayCode: "RAKUTEN",
            region: "日本",
            suggestedCardTheme: "crimson",
            defaultThemeID: "obsidian-premium",
            logoAssetName: nil
        ),
        CardIssuer(
            id: "dbs",
            nameZh: "星展银行",
            nameLocal: "DBS",
            displayCode: "DBS",
            region: "新加坡",
            suggestedCardTheme: "red",
            defaultThemeID: "obsidian-premium",
            logoAssetName: nil
        ),
        CardIssuer(
            id: "ocbc",
            nameZh: "华侨银行",
            nameLocal: "OCBC",
            displayCode: "OCBC",
            region: "新加坡",
            suggestedCardTheme: "red",
            defaultThemeID: "obsidian-premium",
            logoAssetName: nil
        ),
        CardIssuer(
            id: "uob",
            nameZh: "大华银行",
            nameLocal: "UOB",
            displayCode: "UOB",
            region: "新加坡",
            suggestedCardTheme: "blue",
            defaultThemeID: "cobalt-orbit",
            logoAssetName: nil
        ),
        CardIssuer(
            id: "kb",
            nameZh: "KB国民银行",
            nameLocal: "KB",
            displayCode: "KB",
            region: "韩国",
            suggestedCardTheme: "yellow",
            defaultThemeID: "titanium-platinum",
            logoAssetName: nil
        ),
        CardIssuer(
            id: "shinhan",
            nameZh: "新韩银行",
            nameLocal: "Shinhan",
            displayCode: "SHINHAN",
            region: "韩国",
            suggestedCardTheme: "blue",
            defaultThemeID: "cobalt-orbit",
            logoAssetName: nil
        ),
        CardIssuer(
            id: "hana",
            nameZh: "韩亚银行",
            nameLocal: "Hana",
            displayCode: "HANA",
            region: "韩国",
            suggestedCardTheme: "green",
            defaultThemeID: "emerald-architecture",
            logoAssetName: nil
        ),
        CardIssuer(
            id: "woori",
            nameZh: "友利银行",
            nameLocal: "Woori",
            displayCode: "WOORI",
            region: "韩国",
            suggestedCardTheme: "blue",
            defaultThemeID: "cobalt-orbit",
            logoAssetName: nil
        ),
        CardIssuer(
            id: "taifung",
            nameZh: "大丰银行",
            nameLocal: "大丰银行",
            displayCode: "TAIFUNG",
            region: "澳门",
            suggestedCardTheme: "green",
            defaultThemeID: "emerald-architecture",
            logoAssetName: nil
        ),
        CardIssuer(
            id: "bcm",
            nameZh: "澳门商业银行",
            nameLocal: "澳门商业银行",
            displayCode: "BCM",
            region: "澳门",
            suggestedCardTheme: "blue",
            defaultThemeID: "cobalt-orbit",
            logoAssetName: nil
        ),
        CardIssuer(
            id: "bnu-macau",
            nameZh: "大西洋银行",
            nameLocal: "大西洋银行",
            displayCode: "BNU-MACAU",
            region: "澳门",
            suggestedCardTheme: "blue",
            defaultThemeID: "cobalt-orbit",
            logoAssetName: nil
        ),
        CardIssuer(
            id: "cathay",
            nameZh: "国泰世华银行",
            nameLocal: "国泰世华",
            displayCode: "CATHAY",
            region: "台湾",
            suggestedCardTheme: "green",
            defaultThemeID: "emerald-architecture",
            logoAssetName: nil
        ),
        CardIssuer(
            id: "ctbc",
            nameZh: "中国信托银行",
            nameLocal: "中国信托",
            displayCode: "CTBC",
            region: "台湾",
            suggestedCardTheme: "red",
            defaultThemeID: "obsidian-premium",
            logoAssetName: nil
        ),
        CardIssuer(
            id: "esun",
            nameZh: "玉山银行",
            nameLocal: "玉山银行",
            displayCode: "ESUN",
            region: "台湾",
            suggestedCardTheme: "green",
            defaultThemeID: "emerald-architecture",
            logoAssetName: nil
        ),
        CardIssuer(
            id: "bot-tw",
            nameZh: "台湾银行",
            nameLocal: "台湾银行",
            displayCode: "BOT-TW",
            region: "台湾",
            suggestedCardTheme: "red",
            defaultThemeID: "obsidian-premium",
            logoAssetName: nil
        ),
        CardIssuer(
            id: "megabank",
            nameZh: "兆丰银行",
            nameLocal: "兆丰银行",
            displayCode: "MEGABANK",
            region: "台湾",
            suggestedCardTheme: "blue",
            defaultThemeID: "cobalt-orbit",
            logoAssetName: nil
        ),
        CardIssuer(
            id: "rbc",
            nameZh: "加拿大皇家银行",
            nameLocal: "RBC",
            displayCode: "RBC",
            region: "加拿大",
            suggestedCardTheme: "blue",
            defaultThemeID: "cobalt-orbit",
            logoAssetName: nil
        ),
        CardIssuer(
            id: "td-canada",
            nameZh: "多伦多道明银行",
            nameLocal: "TD Canada",
            displayCode: "TD-CANADA",
            region: "加拿大",
            suggestedCardTheme: "green",
            defaultThemeID: "emerald-architecture",
            logoAssetName: nil
        ),
        CardIssuer(
            id: "scotiabank",
            nameZh: "丰业银行",
            nameLocal: "Scotiabank",
            displayCode: "SCOTIABANK",
            region: "加拿大",
            suggestedCardTheme: "red",
            defaultThemeID: "obsidian-premium",
            logoAssetName: nil
        ),
        CardIssuer(
            id: "bmo",
            nameZh: "蒙特利尔银行",
            nameLocal: "BMO",
            displayCode: "BMO",
            region: "加拿大",
            suggestedCardTheme: "blue",
            defaultThemeID: "cobalt-orbit",
            logoAssetName: nil
        ),
        CardIssuer(
            id: "cibc",
            nameZh: "加拿大帝国商业银行",
            nameLocal: "CIBC",
            displayCode: "CIBC",
            region: "加拿大",
            suggestedCardTheme: "red",
            defaultThemeID: "obsidian-premium",
            logoAssetName: nil
        ),
        CardIssuer(
            id: "comm-bank",
            nameZh: "澳大利亚联邦银行",
            nameLocal: "CommBank",
            displayCode: "COMM_BANK",
            region: "澳大利亚",
            suggestedCardTheme: "yellow",
            defaultThemeID: "titanium-platinum",
            logoAssetName: nil
        ),
        CardIssuer(
            id: "anz",
            nameZh: "澳新银行",
            nameLocal: "ANZ",
            displayCode: "ANZ",
            region: "澳大利亚",
            suggestedCardTheme: "blue",
            defaultThemeID: "cobalt-orbit",
            logoAssetName: nil
        ),
        CardIssuer(
            id: "westpac",
            nameZh: "西太平洋银行",
            nameLocal: "Westpac",
            displayCode: "WESTPAC",
            region: "澳大利亚",
            suggestedCardTheme: "red",
            defaultThemeID: "obsidian-premium",
            logoAssetName: nil
        ),
        CardIssuer(
            id: "nab",
            nameZh: "澳大利亚国民银行",
            nameLocal: "NAB",
            displayCode: "NAB",
            region: "澳大利亚",
            suggestedCardTheme: "red",
            defaultThemeID: "obsidian-premium",
            logoAssetName: nil
        ),
        CardIssuer(
            id: "bangkok-bank",
            nameZh: "盘谷银行",
            nameLocal: "Bangkok Bank",
            displayCode: "BANGKOK_BANK",
            region: "泰国",
            suggestedCardTheme: "blue",
            defaultThemeID: "cobalt-orbit",
            logoAssetName: nil
        ),
        CardIssuer(
            id: "kasikorn",
            nameZh: "开泰银行",
            nameLocal: "Kasikorn",
            displayCode: "KASIKORN",
            region: "泰国",
            suggestedCardTheme: "green",
            defaultThemeID: "emerald-architecture",
            logoAssetName: nil
        ),
        CardIssuer(
            id: "scb-th",
            nameZh: "暹罗商业银行",
            nameLocal: "SCB",
            displayCode: "SCB-TH",
            region: "泰国",
            suggestedCardTheme: "purple",
            defaultThemeID: "polyhedral-signature",
            logoAssetName: nil
        ),
        CardIssuer(
            id: "maybank",
            nameZh: "马来亚银行",
            nameLocal: "Maybank",
            displayCode: "MAYBANK",
            region: "马来西亚",
            suggestedCardTheme: "yellow",
            defaultThemeID: "titanium-platinum",
            logoAssetName: nil
        ),
        CardIssuer(
            id: "cimb",
            nameZh: "联昌国际银行",
            nameLocal: "CIMB",
            displayCode: "CIMB",
            region: "马来西亚",
            suggestedCardTheme: "red",
            defaultThemeID: "obsidian-premium",
            logoAssetName: nil
        ),
        CardIssuer(
            id: "public-bank",
            nameZh: "大众银行",
            nameLocal: "Public Bank",
            displayCode: "PUBLIC_BANK",
            region: "马来西亚",
            suggestedCardTheme: "red",
            defaultThemeID: "obsidian-premium",
            logoAssetName: nil
        ),
        CardIssuer(
            id: "bdo",
            nameZh: "BDO",
            nameLocal: "BDO",
            displayCode: "BDO",
            region: "菲律宾",
            suggestedCardTheme: "blue",
            defaultThemeID: "cobalt-orbit",
            logoAssetName: nil
        ),
        CardIssuer(
            id: "bpi",
            nameZh: "菲律宾群岛银行",
            nameLocal: "BPI",
            displayCode: "BPI",
            region: "菲律宾",
            suggestedCardTheme: "red",
            defaultThemeID: "obsidian-premium",
            logoAssetName: nil
        ),
        CardIssuer(
            id: "metrobank",
            nameZh: "大都会银行",
            nameLocal: "Metrobank",
            displayCode: "METROBANK",
            region: "菲律宾",
            suggestedCardTheme: "blue",
            defaultThemeID: "cobalt-orbit",
            logoAssetName: nil
        ),
        CardIssuer(
            id: "bca",
            nameZh: "中亚银行",
            nameLocal: "BCA",
            displayCode: "BCA",
            region: "印度尼西亚",
            suggestedCardTheme: "blue",
            defaultThemeID: "cobalt-orbit",
            logoAssetName: nil
        ),
        CardIssuer(
            id: "mandiri",
            nameZh: "曼迪利银行",
            nameLocal: "Mandiri",
            displayCode: "MANDIRI",
            region: "印度尼西亚",
            suggestedCardTheme: "blue",
            defaultThemeID: "cobalt-orbit",
            logoAssetName: nil
        ),
        CardIssuer(
            id: "bri",
            nameZh: "印尼人民银行",
            nameLocal: "BRI",
            displayCode: "BRI",
            region: "印度尼西亚",
            suggestedCardTheme: "blue",
            defaultThemeID: "cobalt-orbit",
            logoAssetName: nil
        ),
        CardIssuer(
            id: "sbi",
            nameZh: "印度国家银行",
            nameLocal: "SBI",
            displayCode: "SBI",
            region: "印度",
            suggestedCardTheme: "blue",
            defaultThemeID: "cobalt-orbit",
            logoAssetName: nil
        ),
        CardIssuer(
            id: "hdfc",
            nameZh: "HDFC银行",
            nameLocal: "HDFC",
            displayCode: "HDFC",
            region: "印度",
            suggestedCardTheme: "blue",
            defaultThemeID: "cobalt-orbit",
            logoAssetName: nil
        ),
        CardIssuer(
            id: "icici",
            nameZh: "ICICI银行",
            nameLocal: "ICICI",
            displayCode: "ICICI",
            region: "印度",
            suggestedCardTheme: "orange",
            defaultThemeID: "titanium-platinum",
            logoAssetName: nil
        ),
        CardIssuer(
            id: "hxb",
            nameZh: "华夏银行",
            nameLocal: "华夏银行",
            displayCode: "HXB",
            region: "中国大陆",
            suggestedCardTheme: "red",
            defaultThemeID: "obsidian-premium",
            logoAssetName: nil
        ),
        CardIssuer(
            id: "fubon",
            nameZh: "台北富邦银行",
            nameLocal: "台北富邦",
            displayCode: "FUBON",
            region: "台湾",
            suggestedCardTheme: "blue",
            defaultThemeID: "cobalt-orbit",
            logoAssetName: nil
        ),
        CardIssuer(
            id: "td-us",
            nameZh: "TD Bank",
            nameLocal: "TD Bank",
            displayCode: "TD",
            region: "美国",
            suggestedCardTheme: "green",
            defaultThemeID: "emerald-architecture",
            logoAssetName: nil
        ),
    ]

    static let regions: [String] = [
        "中国大陆",
        "香港",
        "澳门",
        "台湾",
        "美国",
        "加拿大",
        "英国",
        "欧洲",
        "澳大利亚",
        "日本",
        "韩国",
        "新加坡",
        "泰国",
        "马来西亚",
        "菲律宾",
        "印度尼西亚",
        "印度",
    ]

    static let aliases: [String: [String]] = [
        "icbc": ["工行"],
        "ccb": ["建行"],
        "abc": ["农行"],
        "boc": ["中行"],
        "bocom": ["交行"],
        "cmb": ["招行"],
        "citic": ["中信"],
        "cib": ["兴业"],
        "pingan": ["平安"],
        "ceb": ["光大"],
        "cmbc": ["民生"],
        "cgb": ["广发"],
        "spdb": ["浦发"],
        "psbc": ["邮储", "邮政"],
        "bob": ["北京银行"],
        "bos": ["上海银行"],
        "nbcb": ["宁波"],
        "bankofjiangsu": ["江苏银行"],
        "hsbc": ["汇丰"],
        "hangseng": ["恒生"],
        "bochk": ["中银香港"],
        "scb-hk": ["渣打"],
        "bea": ["东亚"],
        "za": ["众安"],
        "dbs-hk": ["星展香港"],
        "chase": ["摩根大通", "小摩"],
        "bofa": ["美国银行", "美银"],
        "wellsfargo": ["富国"],
        "citi": ["花旗"],
        "capitalone": ["第一资本"],
        "discover": ["发现卡"],
        "schwab": ["嘉信"],
        "hsbc-uk": ["汇丰英国"],
        "barclays": ["巴克莱"],
        "lloyds": ["劳埃德"],
        "natwest": ["国民西敏"],
        "bnp": ["巴黎银行"],
        "db": ["德意志"],
        "santander": ["桑坦德"],
        "mufg": ["三菱日联"],
        "smbc": ["三井住友"],
        "mizuho": ["瑞穗"],
        "rakuten": ["乐天"],
        "dbs": ["星展"],
        "ocbc": ["华侨"],
        "uob": ["大华"],
        "kb": ["国民银行"],
        "shinhan": ["新韩"],
        "hana": ["韩亚"],
        "woori": ["友利"],
        "taifung": ["大丰"],
        "bcm": ["澳门商业"],
        "bnu-macau": ["大西洋"],
        "cathay": ["国泰世华"],
        "ctbc": ["中国信托"],
        "esun": ["玉山"],
        "bot-tw": ["台湾银行"],
        "megabank": ["兆丰"],
        "rbc": ["加拿大皇家"],
        "td-canada": ["道明"],
        "scotiabank": ["丰业"],
        "bmo": ["蒙特利尔"],
        "cibc": ["帝国商业"],
        "comm-bank": ["联邦", "CommBank"],
        "anz": ["澳新"],
        "westpac": ["西太平洋"],
        "nab": ["国民"],
        "bangkok-bank": ["盘谷"],
        "kasikorn": ["开泰"],
        "scb-th": ["暹罗"],
        "maybank": ["马来亚"],
        "cimb": ["联昌"],
        "public-bank": ["大众银行"],
        "bdo": ["金融银行"],
        "bpi": ["群岛"],
        "metrobank": ["都会"],
        "bca": ["中亚"],
        "mandiri": ["曼迪利"],
        "bri": ["印尼人民"],
        "sbi": ["印度国家"],
        "hdfc": ["HDFC"],
        "icici": ["ICICI"],
        "hxb": ["华夏"],
        "fubon": ["富邦"],
        "td-us": ["TD"],
    ]

    private static let byID: [String: CardIssuer] = Dictionary(uniqueKeysWithValues: all.map { ($0.id, $0) })

    static func issuer(id: String?) -> CardIssuer? {
        guard let id, !id.isEmpty else { return nil }
        return byID[id]
    }

    static func issuers(in region: String) -> [CardIssuer] {
        all.filter { $0.region == region }
    }

    static func search(_ query: String, region: String? = nil) -> [CardIssuer] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let base = all.filter { item in
            guard region == nil || item.region == region else { return false }
            if trimmed.isEmpty { return true }
            if item.searchText.lowercased().contains(trimmed) { return true }
            return aliases[item.id]?.contains(where: { $0.lowercased().contains(trimmed) }) ?? false
        }
        return base
    }

    /// Infers an issuer from a manually typed account name (for data created
    /// before the issuer picker existed). Only Chinese/brand names and
    /// explicit abbreviations are used so short codes cannot collide.
    static func match(name: String) -> CardIssuer? {
        let normalized = name
            .lowercased()
            .replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: "　", with: "")
        guard !normalized.isEmpty else { return nil }
        for item in all {
            let names = [item.nameZh, item.nameLocal] + (aliases[item.id] ?? [])
            if names.contains(where: { candidate in
                let term = candidate.lowercased().replacingOccurrences(of: " ", with: "")
                return term.count >= 2 && normalized.contains(term)
            }) {
                return item
            }
        }
        return nil
    }
}
