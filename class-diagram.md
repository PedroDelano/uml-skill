# Class Diagrams

How to detect classes and the relationships between them, and render them as
PlantUML class diagrams.

## Contents
1. What to detect per language
2. Relationship taxonomy (the hard part)
3. PlantUML class syntax
4. Visibility and modifiers
5. Relationship glyph cheat sheet
6. Packaging a large codebase
7. Worked example

---

## 1. What to detect per language

For each type capture: kind (class / abstract / interface / enum), name,
attributes (name, type, visibility), methods (name, params, return,
visibility), and edges to other types.

**Python**
- `class X:` / `class X(Base):`. Abstract: subclasses `abc.ABC` or uses
  `@abstractmethod`. Interface-like: `typing.Protocol` subclasses (structural).
- Attributes: class-level annotations, `self.x = ...` in `__init__`,
  `@dataclass` fields, `@property`.
- Visibility by convention: leading `__` = private, single `_` = protected,
  otherwise public.
- Relationships: base classes → inheritance/realization; constructor that
  instantiates another type (`self.repo = Repo()`) → composition; a type taken
  as a parameter but not stored → dependency; type hints reveal associations.

**TypeScript / JavaScript**
- `class`, `abstract class`, `interface`, `enum`. `implements A` →
  realization; `extends B` → inheritance. `readonly`, `private`, `protected`,
  `public`, `static`. Constructor-injected params (NestJS-style `private
  readonly svc: Svc`) → composition/association.

**Java / Kotlin**
- `class`, `abstract class`, `interface`, `enum`, `record`. `extends` →
  inheritance, `implements` → realization. Field of another domain type →
  association/composition; method parameter only → dependency. Visibility
  keywords map directly.

## 2. Relationship taxonomy

Getting the edge *kind* right is what makes a class diagram worth reading:

- **Inheritance** (`<|--`): subclass extends a class.
- **Realization** (`<|..`): class implements an interface / Protocol.
- **Composition** (`*--`): owner creates and owns the part; the part's lifetime
  is bound to the owner (instantiated in the constructor, not shared).
- **Aggregation** (`o--`): owner holds a reference to a part it does not own
  (passed in and stored, shared elsewhere).
- **Association** (`-->`): a persistent reference without strong ownership
  semantics (a stored field of another domain type).
- **Dependency** (`..>`): transient use only — appears as a parameter, return
  type, or local, but is not stored.

When unsure between composition and aggregation, use association (`-->`); don't
over-claim ownership.

## 3. PlantUML class syntax

```plantuml
@startuml
!include ../_style.puml

interface Repository<T> {
  + findById(id: ID): T
  + save(entity: T): T
}

abstract class BaseService {
  # repo: Repository
  + {abstract} validate(input): void
}

class OrderService {
  - logger: Logger
  + createOrder(dto: OrderDTO): Order
}

class OrderRepository {
  + findById(id): Order
  + save(order): Order
}

BaseService <|-- OrderService
Repository <|.. OrderRepository
OrderService *-- OrderRepository : owns
OrderService ..> OrderDTO        : uses
@enduml
```

## 4. Visibility and modifiers

Prefix members with the visibility marker:

| Marker | Visibility |
|--------|------------|
| `+`    | public     |
| `-`    | private    |
| `#`    | protected  |
| `~`    | package    |

Use `{abstract}` and `{static}` modifiers, `{field}`/`{method}` to force
classification when PlantUML guesses wrong, and `<<interface>>` / `<<enum>>` /
`<<abstract>>` stereotypes if you declare with plain `class`.

## 5. Relationship glyph cheat sheet

| Glyph    | Relationship           |
|----------|------------------------|
| `<|--`   | inheritance (extends)  |
| `<|..`   | realization (implements)|
| `*--`    | composition            |
| `o--`    | aggregation            |
| `-->`    | association            |
| `..>`    | dependency             |

The arrowhead points to the supertype / target. Multiplicities go in quotes near
each end: `OrderService "1" *-- "0..*" OrderItem`.

## 6. Packaging a large codebase

One diagram of every class is noise. Instead:

- **Per-module diagrams**: one `.puml` per top-level package/module, showing
  only the classes in that module plus the immediate types they touch.
- **An `overview.puml`**: shows packages as `package "name" { }` boxes with only
  *inter-package* dependency arrows — the architectural shape, no member detail.
  Use `hide members` to suppress attributes/methods in the overview.
- Cap each detailed diagram at ~25 classes; split further by sub-package if
  needed and cross-link from the README.
- `set namespaceSeparator ::` keeps fully-qualified names tidy if you include
  namespaces.

## 7. Worked example (overview style)

```plantuml
@startuml
!include ../_style.puml
hide members

package "api" {
  class OrderController
}
package "domain" {
  class OrderService
  interface Repository
}
package "infra" {
  class OrderRepository
  class PostgresClient
}

OrderController ..> OrderService
OrderService ..> Repository
OrderRepository ..|> Repository
OrderRepository ..> PostgresClient
@enduml
```
