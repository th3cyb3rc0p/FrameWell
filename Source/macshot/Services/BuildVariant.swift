enum BuildVariant {
    #if OFFLINE
    static let isOffline = true
    static let displayName = "Framewell Offline"
    #else
    static let isOffline = false
    static let displayName = "Framewell"
    #endif
}
