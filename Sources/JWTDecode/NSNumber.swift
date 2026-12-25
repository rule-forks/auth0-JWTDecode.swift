internal import Foundation

extension NSNumber {
    /// Whether the number is a boolean: a JSON `true` or `false`, or a Swift `Bool`.
    var isBoolean: Bool {
        #if canImport(Darwin)
            CFGetTypeID(self) == CFBooleanGetTypeID()
        #else
            // Foundation on Linux does not offer the type of a number; a boolean is its only `char`.
            unsafe String(cString: self.objCType) == "c"
        #endif
    }
}
