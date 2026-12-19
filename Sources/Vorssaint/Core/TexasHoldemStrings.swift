// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Foundation

struct TexasHoldemStrings {
    let title: String
    let hubDescription: String
    let panelCaption: String
    let hero: String
    let session: String
    let handFormat: String
    let pot: String
    let preflop: String
    let flop: String
    let turn: String
    let river: String
    let showdown: String
    let fold: String
    let check: String
    let callFormat: String
    let betFormat: String
    let raiseFormat: String
    let allIn: String
    let allInFormat: String
    let minimum: String
    let thirdPot: String
    let halfPot: String
    let twoThirdsPot: String
    let betSize: String
    let thinkingFormat: String
    let nextHand: String
    let rebuyFormat: String
    let rankings: String
    let mute: String
    let unmute: String
    let newTable: String
    let dealer: String
    let winFormat: String
    let settlement: String
    let mainPot: String
    let sidePotFormat: String
    let splitPot: String
    let faceDown: String
    private let hands: [String]
    private let personas: [String]

    func handName(_ category: HandCategory) -> String { hands[category.rawValue] }
    func personaName(_ persona: PokerPersona) -> String { personas[persona.rawValue] }

    func streetName(_ street: PokerStreet) -> String {
        switch street {
        case .preflop: return preflop
        case .flop: return flop
        case .turn: return turn
        case .river: return river
        case .showdown: return showdown
        }
    }

    func actionName(_ action: PokerActionRecord) -> String {
        switch action {
        case .fold: return fold
        case .check: return check
        case .call(let amount): return String(format: callFormat, chips(amount))
        case .bet(let amount): return String(format: betFormat, chips(amount))
        case .raise(let amount): return String(format: raiseFormat, chips(amount))
        }
    }

    func chips(_ amount: Int) -> String {
        "$" + amount.formatted(.number.locale(Locale(identifier: "en_US")))
    }

    fileprivate static let en = Self(
        title: "Texas Hold’em",
        hubDescription: "Play six-max no-limit Hold’em against five computer opponents.",
        panelCaption: "Six-max no-limit Hold’em",
        hero: "You",
        session: "Session profit",
        handFormat: "Hand %d",
        pot: "Pot",
        preflop: "Preflop",
        flop: "Flop",
        turn: "Turn",
        river: "River",
        showdown: "Showdown",
        fold: "Fold",
        check: "Check",
        callFormat: "Call %@",
        betFormat: "Bet %@",
        raiseFormat: "Raise to %@",
        allIn: "All in",
        allInFormat: "All in %@",
        minimum: "Min",
        thirdPot: "⅓ Pot",
        halfPot: "½ Pot",
        twoThirdsPot: "⅔ Pot",
        betSize: "Bet size",
        thinkingFormat: "%@ is thinking…",
        nextHand: "Next Hand",
        rebuyFormat: "Rebuy %@",
        rankings: "Hand Rankings",
        mute: "Mute sound",
        unmute: "Enable sound",
        newTable: "New Table",
        dealer: "Dealer",
        winFormat: "%1$@ won %2$@",
        settlement: "Hand Result",
        mainPot: "Main pot",
        sidePotFormat: "Side pot %d",
        splitPot: "Split pot",
        faceDown: "Face-down card",
        hands: ["High Card", "One Pair", "Two Pair", "Three of a Kind", "Straight",
                "Flush", "Full House", "Four of a Kind", "Straight Flush", "Royal Flush"],
        personas: ["Balanced", "TAG", "LAG", "Station", "Rock", "Maniac"]
    )

    fileprivate static let zhHans = Self(
        title: "德州扑克",
        hubDescription: "与五位电脑对手同桌，畅玩六人无限注德州扑克。",
        panelCaption: "六人无限注牌桌",
        hero: "你",
        session: "本桌盈亏",
        handFormat: "第 %d 手",
        pot: "底池",
        preflop: "翻前",
        flop: "翻牌",
        turn: "转牌",
        river: "河牌",
        showdown: "摊牌",
        fold: "弃牌",
        check: "过牌",
        callFormat: "跟注 %@",
        betFormat: "下注 %@",
        raiseFormat: "加注到 %@",
        allIn: "全下",
        allInFormat: "全下 %@",
        minimum: "最小",
        thirdPot: "1/3 池",
        halfPot: "1/2 池",
        twoThirdsPot: "2/3 池",
        betSize: "下注金额",
        thinkingFormat: "%@ 正在思考…",
        nextHand: "下一手",
        rebuyFormat: "补充筹码 %@",
        rankings: "牌型大小",
        mute: "静音",
        unmute: "开启音效",
        newTable: "新开一桌",
        dealer: "庄家",
        winFormat: "%1$@赢了 %2$@",
        settlement: "本手结算",
        mainPot: "主池",
        sidePotFormat: "边池 %d",
        splitPot: "平分底池",
        faceDown: "牌背",
        hands: ["高牌", "一对", "两对", "三条", "顺子",
                "同花", "葫芦", "四条", "同花顺", "皇家同花顺"],
        personas: ["平衡", "紧凶", "松凶", "跟注站", "岩石", "疯子"]
    )

    fileprivate static let zhHant = Self(
        title: "德州撲克",
        hubDescription: "與五位電腦對手同桌，暢玩六人無限注德州撲克。",
        panelCaption: "六人無限注牌桌",
        hero: "你",
        session: "本桌盈虧",
        handFormat: "第 %d 手",
        pot: "底池",
        preflop: "翻前",
        flop: "翻牌",
        turn: "轉牌",
        river: "河牌",
        showdown: "攤牌",
        fold: "棄牌",
        check: "過牌",
        callFormat: "跟注 %@",
        betFormat: "下注 %@",
        raiseFormat: "加注到 %@",
        allIn: "全下",
        allInFormat: "全下 %@",
        minimum: "最小",
        thirdPot: "1/3 池",
        halfPot: "1/2 池",
        twoThirdsPot: "2/3 池",
        betSize: "下注金額",
        thinkingFormat: "%@ 正在思考…",
        nextHand: "下一手",
        rebuyFormat: "補充籌碼 %@",
        rankings: "牌型大小",
        mute: "靜音",
        unmute: "開啟音效",
        newTable: "新開一桌",
        dealer: "莊家",
        winFormat: "%1$@贏了 %2$@",
        settlement: "本手結算",
        mainPot: "主池",
        sidePotFormat: "邊池 %d",
        splitPot: "平分底池",
        faceDown: "牌背",
        hands: ["高牌", "一對", "兩對", "三條", "順子",
                "同花", "葫蘆", "四條", "同花順", "皇家同花順"],
        personas: ["平衡", "緊兇", "鬆兇", "跟注站", "岩石", "瘋子"]
    )
}

extension FeatureStrings {
    static func texasHoldem(_ language: AppLanguage) -> TexasHoldemStrings {
        switch language {
        case .zhHans: return .zhHans
        case .zhTW, .zhHK: return .zhHant
        default: return .en
        }
    }
}
