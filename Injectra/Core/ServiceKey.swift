struct ServiceKey: Hashable {
    let typeIdentifier: ObjectIdentifier
    let name: String?
    let debugName: String

    init(_ type: Any.Type, name: String?) {
        self.typeIdentifier = ObjectIdentifier(type)
        self.name = name
        self.debugName = name.map { "\(String(describing: type)) [\($0)]" } ?? String(describing: type)
    }

    static func == (lhs: ServiceKey, rhs: ServiceKey) -> Bool {
        lhs.typeIdentifier == rhs.typeIdentifier && lhs.name == rhs.name
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(typeIdentifier)
        hasher.combine(name)
    }
}
