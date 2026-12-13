import Foundation

enum Respring {
    // killall SpringBoard when exec is allowed (no-sandbox build);
    // otherwise crash backboardd's TouchDeliveryPolicyServer (sandbox-safe path).
    static func perform() {
        do_respring()
    }
}
