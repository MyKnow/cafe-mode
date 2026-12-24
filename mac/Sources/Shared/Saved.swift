import Foundation

/// 앱을 껐다 켜도 남는 값. 저장한 적이 없거나 읽을 수 없으면 처음 값을 쓴다.
@propertyWrapper
struct Saved<Value> {
    private let key: String
    private let first: Value
    private let decode: (Any) -> Value?
    private let encode: (Value) -> Any

    init(wrappedValue: Value, _ key: String) {
        (self.key, first, decode, encode) = (key, wrappedValue, { $0 as? Value }, { $0 })
    }

    init(wrappedValue: Value, _ key: String) where Value: RawRepresentable {
        (self.key, first, decode, encode) = (key, wrappedValue, { ($0 as? Value.RawValue).flatMap(Value.init) }, { $0.rawValue })
    }

    var wrappedValue: Value {
        get { UserDefaults.standard.object(forKey: key).flatMap(decode) ?? first }
        nonmutating set { UserDefaults.standard.set(encode(newValue), forKey: key) }
    }
}
