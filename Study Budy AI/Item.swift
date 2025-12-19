//
//  Item.swift
//  Study Budy AI
//
//  Created by Tiffanie Monplaisir on 12/18/25.
//

import Foundation
import SwiftData

@Model
final class Item {
    var timestamp: Date
    
    init(timestamp: Date) {
        self.timestamp = timestamp
    }
}
