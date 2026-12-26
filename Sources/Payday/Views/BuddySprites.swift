import SwiftUI

extension PixelArt {
    func buddy(_ buddy: Buddy, x: Int, y: Int, step: Int, sleeping: Bool, blink: Bool) {
        switch buddy {
        case .corgi: dog(x: x, y: y, step: step, sleeping: sleeping, blink: blink)
        case .deepSeek: deepSeekGirl(x: x, y: y, step: step, sleeping: sleeping, blink: blink)
        case .claude: claudeGirl(x: x, y: y, step: step, sleeping: sleeping, blink: blink)
        case .chatGPT: gptGirl(x: x, y: y, step: step, sleeping: sleeping, blink: blink)
        case .gemini: geminiGirl(x: x, y: y, step: step, sleeping: sleeping, blink: blink)
        case .miniMax: minimaxGirl(x: x, y: y, step: step, sleeping: sleeping, blink: blink)
        case .kimi: kimiGirl(x: x, y: y, step: step, sleeping: sleeping, blink: blink)
        case .grok: grokGirl(x: x, y: y, step: step, sleeping: sleeping, blink: blink)
        case .glm: glmGirl(x: x, y: y, step: step, sleeping: sleeping, blink: blink)
        }
    }

    private func deepSeekGirl(x: Int, y: Int, step: Int, sleeping: Bool, blink: Bool) {
        let pal: [Character: Int] = [
            "k": 0x181D42,                                              // 外轮廓
            "b": 0x2C4596, "h": 0x3D62C2, "a": 0x6F9BEA,                // 头发：暗/主/高光
            "i": 0x4F97D8, "j": 0x86CDF0,                               // 发梢渐变
            "w": 0xFFFFFF, "c": 0xC9D4EE,                               // 白布、米饭/阴影
            "n": 0x2A3168, "N": 0x434E92,                               // 藏青裙、耳鳍/亮部
            "t": 0x3F4591, "T": 0x727FD0, "s": 0x2D3170,                // 尾巴：主/微提亮/暗（夜景更清晰）
            "B": 0x36B6E2, "D": 0x1E7FB4, "y": 0xF0C063,                // 蝴蝶结、宝石、蓝碗/金扣
            "f": 0xFFE6D8, "p": 0xFF9DA8, "m": 0xE0606E,                // 皮肤/腮红/嘴
            "e": 0x1D2654, "E": 0x3E86F0, "l": 0x8FD6FF,                // 睫毛/虹膜/反光
            "M": 0xA3AEC6, "S": 0xE6ECF6, "d": 0x6F7B9B                 // 铁盆：主/亮/暗
        ]
        if sleeping {
            let sleepingRows = [
                "................................",
                "................................",
                "................................",
                "................................",
                ".......kkkkkkkkkkkk.............",
                "......kMSSMMMMMMSMdk............",
                ".....kMSSMMMMMMMSSMdk...........",
                ".....kMSSMMMMMMMSSMdk...........",
                ".....kMSMMMMMMMMMSMdk...........",
                "....kMMSMMMMMMMMMMMMdk..........",
                "..kkkMMMMMMMMMMMMMMddkkk........",
                "..kSSSSSSSSSSSSSSSMMMMdk........",
                "...kkkkkkkkkkkkkkkkkkkk.........",
                "..knbhhhhhhhhhhhhhhhhbnk........",
                ".knNnbhffffhhhhffffhbnNnk.......",
                "knnnckhffffffffffffhkcnnkk...kk.",
                "kncckbhfeffeffeffefhbkckTtk.kTtk",
                ".kkkbhhffeeffffeeffhhbkkTttkTtsk",
                "...kbhhppfffmmfffpphhbk.kTtttsk.",
                "..kbhhknnkkwwwwkknnkhhbk.kttsk..",
                ".khiiknnnkwwcwwwknnnkiikTttsk...",
                ".kiijkcwkwwwwwwcwkwckjiTttsk....",
                ".kijjkwfkBBBBBBBBkfwkjjttsk.....",
                "..kjjkwwwkBwBBwDkwwwkjjskk......",
                "...kkkkcwwkDDDDkwwckkkk.........",
                ".....kNNNkkkkkkkkNNNk..........."
            ]
            sprite(sleepingRows, x: x, y: y, palette: pal)
            return
        }
        var rows = [
            ".......kkkkk....................",
            "......khaahhk...................",
            ".....khkk.khk...................",
            ".....khk.kkhkkkkk...............",
            "......kkkcwhccwwckk.............",
            "......kwwcwwwwwwcwwk............",
            ".....kwcwhhhhhhhhwcwk...........",
            "....kbwwhhaahhaahhwwBDB.........",
            "....kbwhhaahaahaahhwDkD.........",
            "...kkbhhhhhhhhhhhhhhbkk.........",
            "..knnbhhfhhhhhhhhfhhbnnk........",
            ".knNnbhffffhhhhffffhbnNnk.......",
            "knnnckhffeeffffeeffhkcnnnk......",
            "knccckhfewEffffwEefhkcccnk......",
            ".kkkkbhffElffffElffhbkkkkk...kk.",
            "....kbhppfffmmfffpphbk.kTtk.kTtk",
            "....kbhkkffffffffkkhbk.kTttkTtsk",
            "...kbhhnwwkkBDkkwwnhhbk.kTtttsk.",
            "..kbhhnnkyNNNNNNyknnhhbk.kttsk..",
            "..khiinkkwwwwwwwwkkniihkkTttsk..",
            ".khiikwknwwwhhwhwnkwkiikTttsk...",
            ".kijjkfnnwwwhhhwwnnfkjjTttsk....",
            ".kkjjknnncwwccwwcnnnkjjttsk.....",
            "...kwcwwcwwcwwcwwcwwcwkskk......",
            "....kkkkkcckkkkcckkkkk..........",
            "........kNNNkkNNNk.............."
        ]
        let tailUp = (step == 1 || step == 2)
        if !tailUp {
            let tailDown = [
                ".kkkkbhffElffffElffhbkkkk.......",
                "....kbhppfffmmfffpphbk..kk...kk.",
                "....kbhkkffffffffkkhbk.kTtk.kTtk",
                "...kbhhnwwkkBDkkwwnhhbkkTttkTtsk",
                "..kbhhnnkyNNNNNNyknnhhbkkTtttsk.",
                "..khiinkkwwwwwwwwkkniihk.kttsk.."
            ]
            for i in 0..<tailDown.count { rows[14 + i] = tailDown[i] }
        }
        sprite(rows, x: x, y: y, palette: pal)
        if blink {
            for ex in [9, 15] { block(x + ex, y + 12, 2, 3, 0xFFE6D8) }
            for (ex, ey) in [(10, 13), (9, 14), (15, 13), (16, 14)] {
                block(x + ex, y + ey, 1, 1, 0x1D2654)
            }
        }
    }

    private func claudeGirl(x: Int, y: Int, step: Int, sleeping: Bool, blink: Bool) {
        let pal: [Character: Int] = [
            "k": 0x47190F, "b": 0xBE4E24, "h": 0xEC7A40, "a": 0xFFB27C, "j": 0xFF9E58,
            "w": 0xFFF7EA, "c": 0xE8CDB4, "n": 0x2D211F, "N": 0x84675A, "y": 0xF4BE55,
            "g": 0xC4832B, "O": 0xF0672A, "q": 0xFFD2A8, "W": 0xFFFFFF, "f": 0xFFE6D8,
            "p": 0xFF9F94, "m": 0xD65F50, "e": 0x4A1D13, "E": 0xE8821F, "l": 0xFFCF62,
            "r": 0x87482F, "R": 0x552A1E, "C": 0xDD8163, "D": 0xB65C43
        ]
        let rows: [String]
        if sleeping {
            rows = [
                "................................", "................................",
                "................................", "................................",
                "................................", "............kkkkkkkk............",
                "..........kkhhhhhhhhkk.kk.kk....", ".........khhhhhbbhhhhhkqqkqqk...",
                "........kbhhhhbhhbhhhkkOqkqOkk..", ".......kbhaahhhhhhhhakqqOWOqqk..",
                ".......kbaahhaahhaahhkkkWWWkkk..", "......kbhhhhaahaahaahkqqOWOqqk..",
                "......kbhhhhhhhhhhhhhkkOqkqOkk..", "......kbhhhfhhhhhhhhfhkqqkqqk...",
                "......kbhhffhffhhffhffhkkkkk....", "......kbhhffffffffffffhhbk...k..",
                "......kbhhfefeffffefefhhkNk.kNk.", "......kbhhffeffffffeffhkNnnknnNk",
                ".....kbhhhppfffmmfffpphknnkgknnk", ".....kbhhhkkkkkkkkkkkkhhkkwkykk.",
                "....kbhhkcwkRryryryrkwckkwwkywk.", "...kbhhkwwwkRrryWyrrkwwwkwckgck.",
                "...khhjkcwwkRryryryrkwwckkkhkk..", "...khjkknNnffrrrrrrffnNnkkjhk...",
                "...kjjkwcwwkkwwwwwwkkwwcwkjjk...", "....kkkkkkkkkkkkkkkkkkkkkkkk...."
            ]
        } else if step == 1 || step == 2 {
            rows = [
                "................................", "............kkkkkkkk............",
                "..........kkhhhhhhhhkk.kk.kk....", ".........khhhhhbbhhhhhkqqkqqk...",
                "........kbhhhhbhhbhhhkkOqkqOkk..", ".......kbhaahhhhhhhhakqqOWOqqk..",
                ".......kbaahhaahhaahhkkkWWWkkk..", "......kbhhhhaahaahaahkqqOWOqqk..",
                "......kbhhhhhhhhhhhhhkkOqkqOkk..", "......kbhhhfhhhhhhhhfhkqqkqqk...",
                "......kbhhffhffhhffhffhkkkkk....", "......kbhhffeeffffeeffhhbk...k..",
                "......kbhhfewEffffwEefhhkNk.kNk.", "......kbhhffElffffElffhkNnnknnNk",
                ".....kbhhhppfffmmfffpphknnkgknnk", ".....kbhhhkkffffffffkkhhkkwkykk.",
                ".....kbhhkwwwkyOOykwwwkhkwwkkywk", "....kbhhkwwwwknnnnkwwwwkhkwckgck",
                "....kbhhkwcwkNnnnnNkwcwkhhkk.kk.", "....kbhkffknnnnnnnnnnkffkhbk....",
                "...kbhhkknNkywwwwwOykNnkkhhbk...", "...khhjkngnnywwwwwObnngnkjhhk...",
                "..khjjjkwcwwcwwccwOOwwcwkjjhk...", "..kjjkkkkkkkwwkkkkwwkkkkkkjjk...",
                "...kkk.....kwrk..krwk....kkk....", "...........kkkk..kkkk..........."
            ]
        } else {
            rows = [
                "................................", "............kkkkkkkk............",
                "..........kkhhhhhhhhkk.kk.kk....", ".........khhhhhbbhhhhhkqqkqqk...",
                "........kbhhhhbhhbhhhkkOqkqOkk..", ".......kbhaahhhhhhhhakqqOWOqqk..",
                ".......kbaahhaahhaahhkkkWWWkkk..", "......kbhhhhaahaahaahkqqOWOqqk..",
                "......kbhhhhhhhhhhhhhkkOqkqOkk..", "......kbhhhfhhhhhhhhfhkqqkqqk...",
                "......kbhhffhffhhffhffhkkkkk....", "......kbhhffeeffffeeffhhbk...k..",
                "......kbhhfewEffffwEefhhkNk.kNk.", "......kbhhffElffffElffhkNnnknnNk",
                ".....kbhhhppfffmmfffpphknnkgknnk", ".....kbhhhkkffffffffkkhhkkwkykk.",
                ".....kbhhkwwwkyOOykwwwkhkwwkywk.", "....kbhhkwwwwknnnnkwwwwkkwckgck.",
                "....kbhhkwcwkNnnnnNkwcwkhkkkkk..", "....kbhkffknnnnnnnnnnkffkhbk....",
                "...kbhhkknNkywwwwwOykNnkkhhbk...", "...khhjkngnnywwwwwObnngnkjhhk...",
                "...khjjkwcwwcwwccwOOwwcwkjjhk...", "...kjjkkkkkkwwkkkkwwkkkkkkjjk...",
                "....kkk....kwrk..krwk....kkk....", "...........kkkk..kkkk..........."
            ]
        }
        sprite(rows, x: x, y: y, palette: pal)
        if blink && !sleeping {
            for ex in [11, 18] { block(x + ex, y + 11, 3, 3, 0xFFE6D8) }
            for (ex, ey) in [(11, 12), (13, 12), (18, 12), (20, 12), (12, 13), (19, 13)] { block(x + ex, y + ey, 1, 1, 0x4A1D13) }
        }
    }

    private func gptGirl(x: Int, y: Int, step: Int, sleeping: Bool, blink: Bool) {
        let pal: [Character: Int] = [
            "k": 0x3A2D5E, "w": 0xFFFFFF, "a": 0xE4D9F6, "l": 0xCDBDEC, "v": 0xAD97DC,
            "V": 0x8C74C6, "o": 0xE9E4F0, "O": 0xA094BA, "t": 0xCDBCEB, "T": 0xEDE5FA,
            "s": 0x9A84CE, "f": 0xFFE8E0, "p": 0xFFA9B8, "m": 0xD9688A, "e": 0x3F2F6B,
            "E": 0x8E6FDB, "L": 0xCDB8FF, "g": 0x8F87A6, "b": 0x9DBBF2, "B": 0xD3E1FC,
            "d": 0x5877C9
        ]
        let rows: [String]
        if sleeping {
            rows = [
                "................................", "................................",
                "................................", "................................",
                "...............kkkk.............", "......kk......kwwlk...kk........",
                "....kkwk......kwkk....kwkk......", "....kwwk...kkkkwkkk...kwwk......",
                "...kwOOk.kkwwwwwwwwkk.kOOwk.....", "...kwookkwwwwwllwwwwwkkoowk.....",
                "...kOOookwwwwlwwlwwwwkooOOk.....", "...kwoOOklwwwwwwwwwwlkOOowk.....",
                "....kwookwwaawwwwaawwkokkk......", ".....kkkkwaawaaaawaawkkwwVk.....",
                ".....kvlwlwwwwwwwwwwlkVwVwwk....", "kk...kvlwlfwwlwwlwwflkwVkVwk.kk.",
                "kVkk.kvlwffwffllffwffkwwVwVkkVk.", "kVvvkkvlwffffffffffffwkVwwkvvVk.",
                "kvVvvkvlwfefeffffefefwlkOkvvVvk.", "kvkVvkvlwffeffffffeffwlkwkvVkvk.",
                "kk.kVkvlwppfffmmbffppwlklkVk.kkk", "....kkvlkkdddkddkdddkklvkkk.kTTk",
                "....kvllkdBBBdBBdBBBdkllvkkkkkTk", "....kvlffBBBBBBBBBBBbdffvkTTTTtk",
                "....kvvkdBBddBBBBddBbdkvvkssttk.", ".....kkkkdbbBBBBBBbbdkkkk.kkkk.."
            ]
        } else if step == 1 || step == 2 {
            rows = [
                "...............kkkk.............", "......kk......kwwlk...kk........",
                "....kkwk......kwkk....kwkk......", "....kwwk...kkkkwkkk...kwwk......",
                "...kwOOk.kkwwwwwwwwkk.kOOwk.....", "...kwookkwwwwwllwwwwwkkoowk.....",
                "...kOOookwwwwlwwlwwwwkooOOk.....", "...kwoOOklwwwwwwwwwwlkOOowk.....",
                "....kwookwwaawwwwaawwkokkk......", ".....kkkkwaawaaaawaawkkwwVk.....",
                ".....kvlwlwwwwwwwwwwlkVwVwwk....", "k....kvlwlfwwlwwlwwflkwVkVwk..k.",
                "kkk..kvlwffwffllffwffkwwVwVkkkk.", "kVvkkkvlwffeeffffeeffwkVwwkkvVk.",
                "kVvvvkvlwfewEffffwEefwlkOkvvvVk.", "kvVvvkvlwffELffffLEffwlkwkvvVvk.",
                "kvkkVkvlwppfffmmfffppwlklkVkkvk.", "kk..kkvllkkffffffffkkllvkkk..kkk",
                "....kvllwwkwwwOOwwwkwwllvk...kTk", "....kvlwkfkwwwwwwwwkfkwlvk..ktTk",
                "....kvlwkfkwlwwwwlwkfkwlvk..ksTk", "...kvllkwwkgOgOOkwkkwwkllvkkstTk",
                "...kvlwkwlkvfwwwwOwklwkwlvkTtTk.", "...kvvlkkwwvfwwwwgwwwkklvvktttk.",
                "....kkkkwwlkOlwwlwwlwwkkkkkssk..", "........kkkkkkkkkkkkkk.....kk..."
            ]
        } else {
            rows = [
                "...............kkkk.............", "......kk......kwwlk...kk........",
                "....kkwk......kwkk....kwkk......", "....kwwk...kkkkwkkk...kwwk......",
                "...kwOOk.kkwwwwwwwwkk.kOOwk.....", "...kwookkwwwwwllwwwwwkkoowk.....",
                "...kOOookwwwwlwwlwwwwkooOOk.....", "...kwoOOklwwwwwwwwwwlkOOowk.....",
                "....kwookwwaawwwwaawwkokkk......", ".....kkkkwaawaaaawaawkkwwVk.....",
                ".....kvlwlwwwwwwwwwwlkVwVwwk....", ".....kvlwlfwwlwwlwwflkwVkVwk....",
                "kk...kvlwffwffllffwffkwwVwVk.kk.", "kVkk.kvlwffeeffffeeffwkVwwkkkVk.",
                "kVvvkkvlwfewEffffwEefwlkOkkvvVk.", "kvVvvkvlwffELffffLEffwlkwkvvVvk.",
                "kvkVvkvlwppfffmmfffppwlklkvVkvk.", "kk.kVkvllkkffffffffkkllvkvVk.kk.",
                "....kvllwwkwwwOOwwwkwwllvkk..kk.", "....kvlwkfkwwwwwwwwkfkwlvk..kTk.",
                "....kvlwkfkwlwwwwlwkfkwlvk..kTtk", "...kvllkwwkgOgOOkwkkwwkllvkkksTk",
                "...kvlwkwlkvfwwwwOwklwkwlvkTttTk", "...kvvlkkwwvfwwwwgwwwkklvvktttk.",
                "....kkkkwwlkOlwwlwwlwwkkkkkssk..", "........kkkkkkkkkkkkkk.....kk..."
            ]
        }
        sprite(rows, x: x, y: y, palette: pal)
        if blink && !sleeping {
            for ex in [10, 17] { block(x + ex, y + 13, 3, 3, 0xFFE8E0) }
            for (ex, ey) in [(10, 14), (12, 14), (17, 14), (19, 14), (11, 15), (18, 15)] { block(x + ex, y + ey, 1, 1, 0x3F2F6B) }
        }
    }

    private func geminiGirl(x: Int, y: Int, step: Int, sleeping: Bool, blink: Bool) {
        let pal: [Character: Int] = [
            "k": 0x2A2460, "b": 0x5A5CC8, "h": 0x7C86EC, "a": 0xB3C2FF, "u": 0xA47BEC,
            "j": 0xF08AD8, "J": 0xFFB6EA, "w": 0xFFFFFF, "c": 0xD6D4F2, "q": 0xFF9CC2,
            "n": 0x2E3278, "N": 0x5560B4, "P": 0xA24FDC, "y": 0xF6C453, "C": 0x7FE3F2,
            "f": 0xFFE8DE, "p": 0xFF9DB4, "m": 0xE0567F, "r": 0xB23A5E, "e": 0x2B2358,
            "E": 0xF0459A, "L": 0xFFA6D6, "G": 0xF2A31C, "K": 0xFFE07A, "B": 0xFFD938,
            "D": 0xD9982A, "O": 0x7A4A28
        ]
        let rows: [String]
        if sleeping {
            rows = [
                "................................", "................................",
                "................................", ".................kkkk...........",
                "........kk......khahk.....kk....", "........khkk....khkk....kkhk....",
                "........khqhkk..khk...kkhqhk....", "........khqqhhkkkkkkkkhhqqhk....",
                "........khqqwhhkhhhhkhhwqqhk....", "........kbhqwwhhhbbhhhwwqhbk....",
                "........kbhwwwhhbhhbhhwwwhkyk...", "........kbhhwhhhhhhhhhhwhhkCk...",
                ".........kbaahhaahhaahhakkCwPkk.", ".........kbhhhhaahhaahhkyCwwwPyk",
                ".........kbhhfhhhhhhhhfhkkjwPkk.", "........kbhhffhffhhffhffhhkjk...",
                "........kbhhffffffffffffhhkyk...", "........kbuhfefeffffefefhubk....",
                "........kbuhffeffffffeffhubk....", "..kkkk..kuuhppfffmmfffpkkkuk....",
                ".kJJJjk.kbuhkkffffffffkOOkbk....", "kJJjjjkkbuukwwwwwwwwwwkBBkubk...",
                "kJjjkkkkuukkkwnnwwwwnkBBBkuuk...", "kjjuuukuujkOBffkkkffkBBBDkjuuk..",
                ".kjuuukujJkKKKKKBBBBBBBDkkJjuk..", "..kkkkkkkkkkDBBBBBBBBDDkkkkkk..."
            ]
        } else if step == 1 || step == 2 {
            rows = [
                ".................kkkk...........", "........kk......khahk.....kk....",
                "........khkk....khkk....kkhk....", "........khqhkk..khk...kkhqhk....",
                "........khqqhhkkkkkkkkhhqqhk....", "........khqqwhhkhhhhkhhwqqhk....",
                "........kbhqwwhhhbbhhhwwqhbk....", "........kbhwwwhhbhhbhhwwwhkKk...",
                "........kbhhwhhhhhhhhhhwhhkCk...", ".........kbaahhaahhaahhakkwwwkk.",
                ".........kbhhhhaahhaahhkKCwwwPKk", ".........kbhhfhhhhhhhhfhkkwwwkk.",
                "........kbhhffhffhhffhffhhkjk...", ".kkkk...kbhhffeeffffeeffhhkKk...",
                "kJJJjk..kbuhfewEffffwGefhubk....", "kJJjjk..kbuhffELffffKGffhubk....",
                "kJjjuk..kuuhppffmmmmffpphuuk....", "kjjuuk.kuujukkffkrrkffkkujuuk...",
                ".kjuuk.kujjkwwknnwCnnkwwkjjuk...", ".kuuhkkujjkwwknNnCPnNnkwwkjjuk..",
                "..kuhhkjJjkcwkPPPyyPPPkwckjJjk..", "..khaakjJjkffkynnNNnnykffkjJjk..",
                "...khaakjjkkwwcwwccwwcwwkkjjk...", "....kkkkjjkkwwcwwccwwcwwkkjjk...",
                "........kkkkkkwwkkkkwwkkkkkk....", ".............kPPPkkPPPk........."
            ]
        } else {
            rows = [
                ".................kkkk...........", "........kk......khahk.....kk....",
                "........khkk....khkk....kkhk....", "........khqhkk..khk...kkhqhk....",
                "........khqqhhkkkkkkkkhhqqhk....", "........khqqwhhkhhhhkhhwqqhk....",
                "........kbhqwwhhhbbhhhwwqhbk....", "........kbhwwwhhbhhbhhwwwhkyk...",
                "........kbhhwhhhhhhhhhhwhhkCk...", ".........kbaahhaahhaahhakkCwPkk.",
                ".........kbhhhhaahhaahhkyCwwwPyk", ".........kbhhfhhhhhhhhfhkkjwPkk.",
                "........kbhhffhffhhffhffhhkjk...", "..kkkk..kbhhffeeffffeeffhhkyk...",
                ".kJJJjk.kbuhfewEffffwGefhubk....", "kJJjjjk.kbuhffELffffKGffhubk....",
                "kJjjuk..kuuhppffmmmmffpphuuk....", "kjjuk..kuujukkffkrrkffkkujuuk...",
                "kjuuk..kujjkwwknnwCnnkwwkjjuk...", ".kuuhkkujjkwwknNnCPnNnkwwkjjuk..",
                ".kuhhhkjJjkcwkPPPyyPPPkwckjJjk..", "..khaakjJjkffkynnNNnnykffkjJjk..",
                "...khaakjjkkwwcwwccwwcwwkkjjk...", "....kkkkjjkkwwcwwccwwcwwkkjjk...",
                "........kkkkkkwwkkkkwwkkkkkk....", ".............kPPPkkPPPk........."
            ]
        }
        sprite(rows, x: x, y: y, palette: pal)
        if blink && !sleeping {
            for ex in [13, 20] { block(x + ex, y + 13, 3, 3, 0xFFE8DE) }
            for (ex, ey) in [(14, 14), (21, 14), (13, 15), (15, 15), (20, 15), (22, 15)] { block(x + ex, y + ey, 1, 1, 0x2B2358) }
        }
    }

    private func minimaxGirl(x: Int, y: Int, step: Int, sleeping: Bool, blink: Bool) {
        let pal: [Character: Int] = [
            "k": 0x4A1433, "b": 0xE0644F, "h": 0xFF9A72, "a": 0xFFC79C, "j": 0xF0589A,
            "J": 0xFF92BE, "w": 0xFFF8F0, "c": 0xEBCDD0, "R": 0xE93E57, "r": 0xAE2348,
            "Q": 0xFF7E8C, "n": 0x3B5868, "N": 0x7FA3AE, "W": 0xFFFFFF, "y": 0xF5BE58,
            "f": 0xFFE7DC, "p": 0xFF98A6, "m": 0xD63F62, "M": 0x8E1F42, "e": 0x4A1834,
            "E": 0xE0405C, "L": 0xFFA79A, "K": 0x2C2433
        ]
        let rows: [String]
        if sleeping {
            rows = [
                "................................", "................................",
                "................................", "................................",
                "...........kkkkkkkkkk...........", "........kkkwwwwwwwwwwkkk........",
                ".......kwwwwwwwwwwwwwRwwk.......", "......kwwwwwwwwwwwwRwRwRwk......",
                "......kwwwwwwwwwwwwRwRwRwk......", ".kk...kkwwwwwwwwwwwwwRwwck......",
                ".kjk.kjkcccwwwwwwwwwwccckk......", ".kJjkjjknNnNnNnNNnNnNnNnk.......",
                ".kJjRjjkhhhhhhhhhhhhhhhhbk......", ".kjjkjjkhaahhaahhaahhaahbk......",
                ".kjkkkjkhhfhhhhhhhhhhfhhhbk.....", ".kk..kkkhffhhffhhffhhffhhbk.....",
                "....kbhhhhffffffffffffhhhhbk....", "....kbhhhhfefeffffefefhhhhbk....",
                "....kbhhhhffeffffffeffhhhhbk....", "...kJkjhhhppfffmmfffpphhhjkJk...",
                "...kjjjJjkkkkkkkkkkkkkkjJjjjk...", "....kjJkkkkQWQQQQQQQQkkkkJjk....",
                ".....kkRRkQkQkQQQQkQkQkRRkk.....", ".....kRRffQQkQQmmQQkQQffRRk.....",
                "....kRRNfkRQQQQQQQQQQRkfNRRk....", "....krrkkkRkRRkRRkRRkRkkkrrk...."
            ]
        } else if step == 1 || step == 2 {
            rows = [
                "................................", "..........kkkkkkkkkkk...........",
                "........kkQQRRRRkwwwwkkk........", ".......kwkKWRRKWkwwwwRwwk.......",
                "......kwwkRRRRRRkwwRwRwRwk......", "......kwwkRRkkRRkwwRwRwRwk......",
                ".kk...kkwwrrwwrrwwwwwRwwck......", ".kjk.kjkcccwwwwwwwwwwccckk......",
                ".kJjkjjknNnNnNnNNnNnNnNnk.......", ".kJjRjjkhhhhhhhhhhhhhhhhbk......",
                ".kjjkjjkhaahhaahhaahhaahbk......", ".kjkkkjkhhfhhhhhhhhhhfhhhbk.....",
                ".kk..kkkhffhhffhhffhhffhhbk.....", "....kbhhhhffeeffffeeffhhhhbk....",
                "....kbhhhhfewEffffwEefhhhhbk....", "....kbhhhhffELffffLEffhhhhbk....",
                "...kJkjhhhppffmmmmffpphhhjkJk...", "...kjjjJjkkkfffMMfffkkkjJjjjkkkk",
                "....kjJkkRRkKKwyywKKkRRkkJkkkWWk", ".....kkRRRRkwwwwwwwwkRRRkkWWKKkk",
                "......kRRRRRkwwWWwwkRRRRkKKkkk..", "......kRNNkRkwwWRwwkRkNNkkkkkkkk",
                "....kRRRffkRknnNNnnkRkffknnnnnnk", "...kRRkkkRRQknNnnNnkQRRkknWWnRnk",
                "...krrkkrrkkkkkkkkkkkkrrknnnnnnk", "....kk..kk.kwRkkkkRwk.kkkkkkkkkk"
            ]
        } else {
            rows = [
                "..........kkkkkk................", ".........kQQRRRRkkkkk...........",
                "........kkKWRRKWkwwwwkkk........", ".......kwkRRRRRRkwwwwRwwk.......",
                "......kwwRRkRRkRRwwRwRwRwk......", "......kwwrwwrrwwrwwRwRwRwk......",
                ".kk...kkwwwwwwwwwwwwwRwwck......", ".kjk.kjkcccwwwwwwwwwwccckk......",
                ".kJjkjjknNnNnNnNNnNnNnNnk.......", ".kJjRjjkhhhhhhhhhhhhhhhhbk......",
                ".kjjkjjkhaahhaahhaahhaahbk......", ".kjkkkjkhhfhhhhhhhhhhfhhhbk.....",
                ".kk..kkkhffhhffhhffhhffhhbk.....", "....kbhhhhffeeffffeeffhhhhbk....",
                "....kbhhhhfewEffffwEefhhhhbk....", "....kbhhhhffELffffLEffhhhhbk....",
                "...kJkjhhhppffmmmmffpphhhjkJk...", "...kjjjJjkkkfffMMfffkkkjJjjjk...",
                "....kjJkkRRkKKwyywKKkRRkkkkkkkkk", ".....kkRRRRkwwwwwwwwkRRRkWWKKWWk",
                "......kRRRRRkwwWWwwkRRRRkKKWWKKk", "......kRNNkRkwwWRwwkRkNNkkkkkkkk",
                ".....kRRffkRknnNNnnkRkffknnnnnnk", "....kRRkkRRQknNnnNnkQRRkknWWnRnk",
                "....krrkkrrkkkkkkkkkkrrkknnnnnnk", ".....kk..kkkwRkkkkRwkkk.kkkkkkkk"
            ]
        }
        sprite(rows, x: x, y: y, palette: pal)
        if blink && !sleeping {
            for ex in [11, 18] { block(x + ex, y + 13, 3, 3, 0xFFE7DC) }
            for (ex, ey) in [(12, 14), (19, 14), (11, 15), (13, 15), (18, 15), (20, 15)] { block(x + ex, y + ey, 1, 1, 0x4A1834) }
        }
    }

    private func kimiGirl(x: Int, y: Int, step: Int, sleeping: Bool, blink: Bool) {
        let pal: [Character: Int] = [
            "k": 0x1C1B47, "h": 0xF6F5FF, "a": 0xD9DAF2, "b": 0xA9AFDC, "i": 0xA8D6FA,
            "I": 0x78B4EE, "W": 0xFFFFFF, "s": 0xC9CEE6, "C": 0x343A80, "D": 0x262A63,
            "V": 0x6A70BC, "K": 0x0E0F26, "y": 0xF7DC8A, "f": 0xFFE9E0, "p": 0xF7B0BC,
            "m": 0xC47F93, "e": 0x1C1B47, "E": 0x5479C4, "L": 0xA9CBF2, "r": 0xF2505E,
            "Y": 0xFFE24F, "B": 0x4A9DF5, "M": 0xFFF0B8, "n": 0xE6C36E
        ]
        let rows: [String]
        if sleeping {
            rows = [
                "................................", "................................",
                "................................", "......................kkkkkk....",
                "..........kkkkkkkkkkkkWWMMMMk...", "........kkWWsWWssWWkWWMMMkkkk...",
                ".......kWWsWWsWWWWskWMMkkkk.....", "......kWsWkkkkkkkkkWMMkkskkkk...",
                "......kWkkhhhhhhhhkWMMksKskkrk..", "......kskhhhhhhhhhkMMMsKKKsYYk..",
                "......kbhhhhahhhhhkMMMssssskBk..", ".....kbahhhahhhaahkMMMMkkkkkkk..",
                ".....kbahhhhhhhhhhhkMMMMkkkMMk..", ".....kbahhhhhhhhhhhknMMMMMMMnk..",
                ".....kbahhahhahhhhahkknnnnnkk...", ".....kbahhfhhffhhffhhfkkkkkCCk..",
                ".....kbahhffffffffffffkCVssVCk..", ".....kiahhfefeffffefefkCCkkCCk..",
                "....kbiahhffeffffffeffkkkibkkk..", "....kbiahhpffffmmffffphhaibk....",
                "....kbkDffDDDDDDDDDDffrYBkbk....", "...kbakWKKWKKWsWKKWKKWKKWkabk...",
                "...kbakWKKWKKWsWKKWKKWKKWkabk...", "....kakWWsWWsWsWWsWWsWWsWkak....",
                "....kbkWWsWWsWsWWsWWsWWsWkbk....", "....kkkkkkkkkkkkkkkkkkkkkkkk...."
            ]
        } else if step == 1 || step == 2 {
            rows = [
                "......................kkkkkk....", "..........kkkkkkkkkkkkWWMMMMk...",
                "........kkWWsWWssWWkWWMMMkkkk...", ".......kWWsWWsWWWWskWMMkkkk.....",
                "......kWsWkkkkkkkkkWMMkkskkkkkkk", "......kWkkhhhhhhhhkWMMksKskkrrrk",
                "......kskhhhhhhhhhkMMMWKKKsYYYYk", "......kbhhhhahhhhhkMMMssssskBBBk",
                ".....kbahhhahhhaahkMMMMkkkkkkkkk", ".....kbahhhhhhhhhhhkMMMMkkkMMk..",
                ".....kbahhhhhhhhhhhknMMMMMMMnk..", ".....kbahhahhahhhhahkknnnnnkk...",
                ".....kbahhfhhffhhffhhfkkkkkCCk..", ".....kbahhfeeeffffeeefkCVssVCk..",
                ".....kiahhfeWEffffWEefkCCkkCCk..", "....kbiahhffELffffLEffkkkibkkk..",
                "....kbiahhpffffmmffffphhaibk....", "....kbIiakkkffffffffkkkaiIbk....",
                "...kbaikCCCCkWkyykWkCCCCkiabk...", "...kbahkCCCykWWkkWWkyCCCkhabk...",
                "...kkaikCyCCCkDDDDkCCCyCkiakk...", "....kbiksssskkDDDDkksssskibk....",
                "...kbaikkWfkCkWWWWkCkfWkkiabk...", "...kbiikkkCCCkWWWWkCCCkkkiibk...",
                "...kkkkWKWKWKkWWWWkKWKWKWkkkk...", ".......kkkkkWDkkkkDWkkkkk......."
            ]
        } else {
            rows = [
                "......................kkkkkk....", "..........kkkkkkkkkkkkWWMMMMk...",
                "........kkWWsWWssWWkWWMMMkkkk...", ".......kWWsWWsWWWWskWMMkkkk.....",
                "......kWsWkkkkkkkkkWMMkkskkkk...", "......kWkkhhhhhhhhkWMMksKskkrk..",
                "......kskhhhhhhhhhkMMMsKKKsYYk..", "......kbhhhhahhhhhkMMMssssskBk..",
                ".....kbahhhahhhaahkMMMMkkkkkkk..", ".....kbahhhhhhhhhhhkMMMMkkkMMk..",
                ".....kbahhhhhhhhhhhknMMMMMMMnk..", ".....kbahhahhahhhhahkknnnnnkk...",
                ".....kbahhfhhffhhffhhfkkkkkCCk..", ".....kbahhfeeeffffeeefkCVssVCk..",
                ".....kiahhfeWEffffWEefkCCkkCCk..", "....kbiahhffELffffLEffkkkibkkk..",
                "....kbiahhpffffmmffffphhaibk....", "....kbIiakkkffffffffkkkaiIbk....",
                "...kbaikCCCCkWkyykWkCCCCkiabk...", "...kbahkCyCCkWWkkWWkCCyCkhabk...",
                "...kkaikCCCyCkDDDDkCyCCCkiakk...", "....kbiksssskkDDDDkksssskibk....",
                "...kbaikkWfkCkWWWWkCkfWkkiabk...", "...kbiikkkkCCkWWWWkCCkkkkiibk...",
                "...kkkkkWKWKWkWssWkWKWKWkkkkk...", ".......kkkkkWDkkkkDWkkkkk......."
            ]
        }
        sprite(rows, x: x, y: y, palette: pal)
        if blink && !sleeping {
            for ex in [11, 18] { block(x + ex, y + 13, 3, 3, 0xFFE9E0) }
            for (ex, ey) in [(11, 14), (13, 14), (18, 14), (20, 14), (12, 15), (19, 15)] { block(x + ex, y + ey, 1, 1, 0x1C1B47) }
        }
    }

    private func grokGirl(x: Int, y: Int, step: Int, sleeping: Bool, blink: Bool) {
        let pal: [Character: Int] = [
            "k": 0x2C1428, "h": 0xFFD879, "a": 0xFFF0B4, "b": 0xE9AE52, "c": 0xC9803A,
            "K": 0x43374C, "D": 0x5E5068, "G": 0xD99B3A, "F": 0xFFD268, "R": 0xC22647,
            "r": 0x7E1736, "W": 0xFFFFFF, "f": 0xFFE8D8, "p": 0xFFA3A0, "m": 0xC93A50,
            "M": 0x7E1736, "e": 0x2C1428, "E": 0x2B74F2, "L": 0x8FD0FF, "v": 0x9C3B6E,
            "B": 0x2459D8
        ]
        let rows: [String]
        if sleeping {
            rows = [
                "................................", "................................",
                "................................", "..............k..kk..kkk........",
                ".............kFkkFFkkhhk......kk", "............kkGFGRRGkhkk....kkvk",
                "..........kkhkkkkkkkkkkhkkkkvvvk", ".........khhhhhhhhhhhhhhhhkvvkvk",
                "....kkkkkkkhaahhhaahhhaahkkkkkkk", "....kkDKKDkkkkkkkkkkkkkkkkDKKDkk",
                "....kkKGGKkhkBLBBkkRpRRkhkKGGKkk", "....kkDkkDkhkBBBBkkRRRRkhkDkkDkk",
                "....kkkhhkkhhkkkkhhkkkkhhkkhhkkk", "....khhhhkhhbhhhhbbhhhhbhhkhhhhk",
                "....khahbkhhhfhhhhhhhhfhhhkbhahk", "....khahbkhhffhffhhffhffhhkbhahk",
                "kkkkkkkkkkkhffffffffffffhbkbhhhk", "kFFFGGGFFFkhfefeffffefefhbkbahhk",
                "kkFFKKKFFkkhffeffffffeffhbkbahhk", "..kKFKFKkkbbpffffmmffffpbbkbhhkk",
                ".kGKKFKKGGDkkkkkkkkkkkkkkkkkkkk.", "..kKFKFKkDDGDffDDDDDDffDDDGDDDk.",
                "kkFFKKKFFkkkkffkkkkkkffkkkkkkkk.", "kFFFGGGFFFkGKKKKGFFGKKKKGKkk....",
                "kkkkkkkkkkkKKKKKKRRKKKKKKKGk....", "...........kkkkkkkkkkkkkkkkk...."
            ]
        } else if step == 1 || step == 2 {
            rows = [
                "..............k..kk..kkk........", "kkk...kkk....kFkkFFkkhhk........",
                "kFk.k.kFk...kkGFGRRGkhkk.....kkk", "kFFkGkFFk.kkhkkkkkkkkkkhkk.kkvvk",
                "kFKKGKKFkkhhhhhhhhhhhhhhhhkvvvvk", "kFFKKKFFkkkhaahhhaahhhaahkkkkkkk",
                "kGKFKFKWkDkahhhhahhahhhhakDKKDkk", "kGKKFKWWkKkhhhhhhhhhhhhhhkKGGKkk",
                "kGKFKFWGkDkhhhhhhhhhhhhhhkDkkDkk", "kFFKKKFFkkkhhhbhhhhhhbhhhkkhhkkk",
                "kFKKGKKFkkhhbhhhhbbhhhhbhhkhhhhk", "kFFkGkFFkkhhhfhhhhhhhhfhhhkbhahk",
                "kFk.G.kFkkhhffhffhhffhffhhkbhahk", "kkk.D.kkkkbhfeeeffffeeefhbkbhahk",
                "...kDkhhbkbhfeWEffffWEefhbkbhhhk", "...kDkhbkkbhffELffffLEffhbkkbhhk",
                "...kGkabkkbbpfffmmmmfffpbbkkbahk", "...kDkbkkRkkkkffWMMfffkkkkRkkbak",
                "...kkkkkkRRkKKkkkGGkkkKKkRRkkbak", "..kffWKKKrRkKKKKkFFkKKKKkRrkkbhk",
                "..kffWKKKkkKKGKKkGGkKKGKKkk.kchk", "...kkkkkkkWfkKGKKKKKKGKkfWk..kck",
                "...kDkk.kKkkKKKGGFFGGKKKkkKk.kck", "...kDk..kKKGKKKkRRRRkKKKGKKk..k.",
                "...kGk.kGKKKGKkRRrrRRkKGKKKGk...", "...kkk.kkkkkkkkrkkkkrkkkkkkkk..."
            ]
        } else {
            rows = [
                "kkk...kkk.....k..kk..kkk........", "kFk.k.kFk....kFkkFFkkhhk......kk",
                "kFFkGkFFk...kkGFGRRGkhkk....kkvk", "kFKKGKKFk.kkhkkkkkkkkkkhkkkkvvvk",
                "kFFKKKFFkkhhhhhhhhhhhhhhhhkvvkvk", "kGKFKFKGkkkhaahhhaahhhaahkkkkkkk",
                "kGKKFKKGkDkahhhhahhahhhhakDKKDkk", "kGKFKFKGkKkhhhhhhhhhhhhhhkKGGKkk",
                "kFFKKKFFkDkhhhhhhhhhhhhhhkDkkDkk", "kFKKGKKFkkkhhhbhhhhhhbhhhkkhhkkk",
                "kFFkGkFFkkhhbhhhhbbhhhhbhhkhhhhk", "kFk.G.kFkkhhhfhhhhhhhhfhhhkbhahk",
                "kkk.D.kkkkhhffhffhhffhffhhkbhahk", "...kDkahbkbhfeeeffffeeefhbkbhahk",
                "...kDkhhbkbhfeWEffffWEefhbkbhhhk", "...kGkhbkkbhffELffffLEffhbkkbhhk",
                "...kDkabkkbbpfffmmmmfffpbbkkbahk", "...kDkabkRkkkkffWMMfffkkkkRkbahk",
                "...kkkkkkRRkKKkkkGGkkkKKkRRkbhhk", "..kffWKKKrRkKKKKkFFkKKKKkRrkchhk",
                "..kffWKKKkkKKGKKkGGkKKGKKkk.kbhk", "...kkkkkkkWfkKGKKKKKKGKkfWk.kchk",
                "...kDkk.kKkkKKKGGFFGGKKKkkKk.kck", "...kDk..kKKGKKKkRRRRkKKKGKKk..k.",
                "...kGk.kGKKKGKkRRrrRRkKGKKKGk...", "...kkk.kkkkkkkkrkkkkrkkkkkkkk..."
            ]
        }
        sprite(rows, x: x, y: y, palette: pal)
        if blink && !sleeping {
            block(x + 20, y + 13, 3, 3, 0xFFE8D8)
            for (ex, ey) in [(21, 14), (20, 15), (22, 15)] { block(x + ex, y + ey, 1, 1, 0x2C1428) }
        }
    }

    private func glmGirl(x: Int, y: Int, step: Int, sleeping: Bool, blink: Bool) {
        let pal: [Character: Int] = [
            "k": 0x12142A, "h": 0x333A56, "a": 0x5B6A92, "b": 0x262B44, "i": 0x2F6BF0,
            "K": 0x23263C, "n": 0x474E6C, "W": 0xFFFFFF, "w": 0xE6EAF4, "s": 0xB4BED4,
            "f": 0xFFEBE1, "p": 0xFFB0B4, "m": 0xC4566A, "q": 0xE59AA0, "e": 0x12142A,
            "E": 0x56708F, "L": 0xBFE3F7, "y": 0xFFC98F, "Y": 0xFFE6C4, "o": 0xE39A5C
        ]
        let rows: [String]
        if sleeping {
            rows = [
                "................................", "................................",
                "................................", ".........kkkkkkkkkkkk...........",
                ".......kkhhhhhhhhhhhhkk.........", "......khhhhhhhhhhhhhhhhk........",
                "..kkkkkhhaaahhaahhaaahhkkkkk....", "kkhhhhhhaahhhahhahhhkkkkkhhhkk..",
                "kaahhhhahhhhhhhhhhhhkWWKkhhaak..", ".kkWWWhhhhhhhhhhhhhhkKWKkWWkk...",
                "...kwWWahhhhhhhhhhhhkKWWkwk.....", "....kkkhhahhahhhhahhkkkkkk......",
                ".....khWwWWwWWwwWWwWWwkWsk......", ".....kiWKKKKKKKKKKKKKKkssk......",
                ".....kiwKWKKWKKKKWKKWKkkkkkkkk..", "....khiWKKWWKKKKKKWWKKWihkWWWWk.",
                "....khiwKKKKKKKKKKKKKKwihkWWWWWk", "....khiiWwWWwWWWWwWWwWiihkWWWWWk",
                "....khiihpffffmmffffphiihkWWWWWk", "....khiikffffffffffffkiihkhWWhWk",
                "...kbhikkkkkkkkkkkkkkkkihbkWhhhk", "...kbhikkYykkkYykkkYykkihbkahhhk",
                "...kbhffWYyykWYyykWYyyffhbkhahhk", "...kbhikYyyykYyyykYyyykihbkhahhk",
                "...kbiikyyyokyyyokyyyokiibkhhhhk", "...kkkkkkkkkkkkkkkkkkkkkkkkkkkk."
            ]
        } else if step == 1 || step == 2 {
            rows = [
                ".........kkkkkkkkkkkk...........", ".......kkhhhhhhhhhhhhkk.........",
                "......khaahhhaaaahhhaahk........", "..kkkkkhWwWWwWWWWwWWwWhkkkkk....",
                "kkhhhhhWKKKKKKKKKKKKkkkkkhhhkk..", "kaahhhhwKWKKWKKKKWKKkWWKkhhaak..",
                ".kkWWWhWKKWWKKKKKKWWkKWKkWWkk...", "...kwWWwKKKKKKKKKKKKkKWWkwk.....",
                "....kkkhWwWWwWWWWwWWkkkkkkk.....", ".....khahhhhhhhhhhhhhhakWsk.....",
                ".....khahahhhahhahhhahakssk.....", ".....khhhhfhhfhhfhhfhhhkkkk.....",
                ".....khhhffhhffffhhffhhhk..kkkk.", ".....khhhfeeeffffeeefhhhk.kWWWWk",
                ".....kihhfeWEffffWEefhhikkWWWWWk", "....khihhffELfffqLEffhhihkWWWWWk",
                "....khiihpffffmmffffphiihkWWWWWk", "....khiikkkffffffffkkkiihkWhWWhk",
                "...kbhiikWWknkiiknkWWkiihbkhWhhk", "...kbhikWWWkKKkkKKkWWWkihbkahhhk",
                "...kbhikWWwWkkKKkkWwWWkihbkhahhk", "...kbhikkWWfkKKKKkfWWkkihbkhahhk",
                "...kbiikKKKkWWWWWWkKKKkiibkhhhhk", "...kkikKKKkWWwWWwWWkKKKkikkhhhk.",
                "....kkkWkWWWwWWWWwWWWkWkkkhhkk..", "......kkkkkWKkkkkKWkkkkkkkkk...."
            ]
        } else {
            rows = [
                ".........kkkkkkkkkkkk...........", ".......kkhhhhhhhhhhhhkk.........",
                "kkk...khaahhhaaaahhhaahk...kkk..", "khhkkkkhWwWWwWWWWwWWwWhkkkkhhk..",
                "kahhhhhWKKKKKKKKKKKKkkkkkhhhak..", ".kaWWhhwKWKKWKKKKWKKkWWKkWWak...",
                "..kWWWhWKKWWKKKKKKWWkKWKkWWk....", "...kwWWwKKKKKKKKKKKKkKWWkwk.....",
                "....kkkhWwWWwWWWWwWWkkkkkk......", ".....khahhhhhhhhhhhhhhkWsk......",
                ".....khahahhhahhahhhahkssk......", ".....khhhhfhhfhhfhhfhhkkkk......",
                ".....khhhffhhffffhhffhhhk.kkkk..", ".....khhhfeeeffffeeefhhhkkWWWWk.",
                ".....kihhfeWEffffWEefhhikWWWWWWk", "....khihhffELfffqLEffhhihkWWWWWk",
                "....khiihpffffmmffffphiihkWWWWWk", "....khiikkkffffffffkkkiihkhWWhWk",
                "...kbhiikWWknkiiknkWWkiihbkWhhhk", "...kbhikWWWkKKkkKKkWWWkihbkahhhk",
                "...kbhikWWwWkkKKkkWwWWkihbkhahhk", "...kbhikkWWfkKKKKkfWWkkihbkhahhk",
                "...kbiikKKKkWWWWWWkKKKkiibkhhhhk", "...kkikKKKkWWwWWwWWkKKKkikkhhhk.",
                "....kkkWkWWWwWWWWwWWWkWkkkhhkk..", "......kkkkkWKkkkkKWkkkkkkkkk...."
            ]
        }
        sprite(rows, x: x, y: y, palette: pal)
        if blink && !sleeping {
            for ex in [10, 17] { block(x + ex, y + 13, 3, 3, 0xFFEBE1) }
            for (ex, ey) in [(11, 14), (18, 14), (10, 15), (12, 15), (17, 15), (19, 15)] { block(x + ex, y + ey, 1, 1, 0x12142A) }
        }
    }
}
