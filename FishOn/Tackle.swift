//
//  Tackle.swift
//  FishOn
//
//  Created by Brian Coulter on 11/12/26.
//

import Foundation
import Combine

struct TackleField {
    let id: String
    let label: String
    let options: [String]   // empty = free text
}

enum Tackle {
    static let methods: [(id: String, label: String)] = [
        ("troll","Trolling"), ("spear","Spearfishing"),
        ("bottom","Bottom"), ("jig","Jigging"), ("fly","Fly")
    ]

    static func fields(for method: String) -> [TackleField] {
        switch method {
        case "troll":
            return [
                TackleField(id: "lure_type", label: "Lure", options: ["Skirted","Feather","Rapala","Spoon","Ballyhoo","Squid","Cedar plug","Other"]),
                TackleField(id: "color", label: "Color", options: ["Blue/white","Pink/white","Green/yellow","Black/red","Natural","Purple/black","Other"]),
                TackleField(id: "position", label: "Position", options: ["Rigger (Port)","Rigger (Stbd)","Planer (Port)","Planer (Stbd)","Shotgun"]),
                TackleField(id: "dist_back", label: "Distance", options: ["20ft","30ft","40ft","50ft","75ft","100ft","150ft+"]),
                TackleField(id: "depth", label: "Depth", options: ["Surface","5ft","10ft","15ft","20ft","30ft","40ft+"])
            ]
        case "spear":
            return [ TackleField(id: "rig", label: "Rig", options: ["Pole spear","Band spear","Hawaiian sling","Pneumatic speargun","Other"]) ]
        case "bottom":
            return [
                TackleField(id: "depth", label: "Depth", options: ["<30ft","30-60ft","60-100ft","100-150ft","150-200ft","200ft+"]),
                TackleField(id: "bait", label: "Bait", options: ["Squid","Pilchard","Ballyhoo","Crab","Shrimp","Cut fish","Live pinfish","Other"]),
                TackleField(id: "rig_style", label: "Rig", options: ["Knocker","Carolina","Chicken rig","Dropper loop","Sabiki","Jig+bait","Other"])
            ]
        case "jig":
            return [
                TackleField(id: "weight", label: "Weight", options: ["1oz","2oz","3oz","4oz","6oz","8oz","12oz+"]),
                TackleField(id: "color", label: "Color", options: ["Silver","Gold","Pink","Blue","Green","White","Mixed"])
            ]
        case "fly":
            return [
                TackleField(id: "pattern", label: "Pattern", options: []),  // free text
                TackleField(id: "size", label: "Size", options: ["#2","#1","1/0","2/0","3/0","4/0","5/0+"]),
                TackleField(id: "sink_rate", label: "Sink", options: ["Floating","Intermediate","Slow sinking","Fast sinking"])
            ]
        default: return []
        }
    }

    // Map a struck rod to the trolling position value, for pre-fill.
    static func positionForRod(_ rod: String) -> String? {
        [ "rigger_port":"Rigger (Port)","rigger_stbd":"Rigger (Stbd)",
          "planer_port":"Planer (Port)","planer_stbd":"Planer (Stbd)",
          "shotgun":"Shotgun" ][rod]
    }
}
