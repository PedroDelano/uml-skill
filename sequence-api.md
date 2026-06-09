# Dynamic Sequence Diagrams for REST APIs

How to find HTTP routes, trace the request through the application's layers, and
render a PlantUML sequence diagram with an activation timeline for each.

## Contents
1. Finding routes (detection by framework)
2. Tracing the call path
3. PlantUML sequence syntax (participants, activation, autonumber)
4. Control flow: alt / opt / loop / break
5. Auth, validation, and error paths
6. How many diagrams to make
7. Worked example

---

## 1. Finding routes

Locate the route table for the framework, then the handler each route maps to.

**Python**
- FastAPI: `@app.get`, `@app.post`, `@router.<verb>(path)`; `APIRouter`
  instances; `Depends(...)` reveals injected services/auth/db sessions.
- Flask: `@app.route("/x", methods=[...])`, `@blueprint.route`,
  `add_url_rule`; class-based `MethodView`.
- Django REST: `urls.py` `path()`/`re_path()`; `ViewSet`/`APIView` methods
  (`list`, `create`, `retrieve`); serializers = the validation step.

**Node / TypeScript**
- Express: `app.<verb>(path, ...handlers)`, `router.<verb>`; middleware chain in
  the handler list is part of the timeline.
- NestJS: `@Controller('base')` + `@Get`/`@Post`/`@Param`/`@Body`; constructor-
  injected providers are the downstream participants; `@UseGuards` = auth.

**Java / Kotlin**
- Spring: `@RestController` + `@GetMapping`/`@PostMapping`/`@RequestMapping`;
  `@Service`/`@Repository` beans are the layers; filters/`@PreAuthorize` = auth.

**Ruby**
- Rails: `config/routes.rb` (`resources`, `get`, `post`) → controller actions.

## 2. Tracing the call path

For each route, follow the call from the entry point down through the layers and
back. A typical layered flow and its participants:

`Client → Router/Controller → (Auth middleware) → (Validation) → Service/Use-case
→ Repository/DAO → Database (or external API) → … → response`

Identify each hop by reading the handler body and following the methods it calls.
Stop at the persistence boundary (the DB) or an external service. If a call path
is dynamic/reflective and can't be resolved, draw what's known and add a note.

## 3. PlantUML sequence syntax

Activation bars are the "timeline": they show how long each participant is busy.
Use `++` to activate the callee on a message and `--` to deactivate on return,
or `autoactivate on` to do it automatically.

```plantuml
@startuml
!include ../_style.puml
autonumber
autoactivate on

actor Client
participant "OrderController" as Ctrl
participant "AuthGuard" as Auth
participant "OrderService" as Svc
participant "OrderRepository" as Repo
database "PostgreSQL" as DB

Client -> Ctrl : POST /orders {items}
Ctrl -> Auth : verify(token)
return ok (userId)
Ctrl -> Svc : createOrder(userId, items)
Svc -> Repo : save(order)
Repo -> DB : INSERT INTO orders ...
return row
return Order
return Order
Ctrl --> Client : 201 Created {order}
@enduml
```

- `actor` for the external caller, `participant` for app components, `database`
  for the store, `entity`/`control`/`boundary` if you want BCE stereotypes.
- `autonumber` numbers the messages so the timeline reads as steps.
- With `autoactivate on`, each `->` activates the target and each `return`
  pops it — keeps activation bars balanced without manual `activate/deactivate`.
- `return X` is shorthand for a dashed reply from the currently-active call.

## 4. Control flow

Wrap branches and repetition so the diagram reflects real behavior:

```plantuml
alt valid request
  Svc -> Repo : save(order)
  return saved
else validation failed
  Svc --> Ctrl : ValidationError
end

opt cache enabled
  Svc -> Cache : get(key)
end

loop for each item
  Svc -> Repo : reserveStock(item)
end
```

- `alt`/`else` — mutually exclusive branches (success vs. error).
- `opt` — a step that only sometimes happens.
- `loop` — repetition (batch, pagination).
- `break` — early exit (short-circuit on auth failure).

## 5. Auth, validation, and error paths

A useful API sequence shows the unhappy paths, not just the golden path:

- Put auth as the first hop; on failure use `break` to return `401/403` and stop.
- Show validation (serializer/DTO/schema) before the service call; on failure
  `alt` to a `422/400` response.
- Show at least one downstream failure (DB error, external timeout) returning
  `5xx`, so the diagram documents error handling.

## 6. How many diagrams to make

One sequence per **route group** (controller / resource), with the significant
endpoints of that resource shown either as separate diagrams or as `alt`
branches keyed on the verb — whichever stays readable. Don't generate a diagram
for trivial routes (health checks, static redirects). Name files after the
resource: `sequences/orders.puml`, `sequences/auth.puml`.

## 7. Worked example (with auth failure and validation)

```plantuml
@startuml
!include ../_style.puml
autonumber
autoactivate on

actor Client
participant "OrderController" as Ctrl
participant "AuthGuard" as Auth
participant "CreateOrderSchema" as Val
participant "OrderService" as Svc
participant "OrderRepository" as Repo
database "PostgreSQL" as DB

Client -> Ctrl : POST /orders {items}

Ctrl -> Auth : verify(token)
alt invalid token
  return rejected
  Ctrl --> Client : 401 Unauthorized
else authorized
  return userId
  Ctrl -> Val : validate(body)
  alt invalid body
    return errors
    Ctrl --> Client : 422 Unprocessable
  else valid
    return dto
    Ctrl -> Svc : createOrder(userId, dto)
    loop each line item
      Svc -> Repo : reserveStock(item)
      Repo -> DB : UPDATE inventory ...
      return ok
      return reserved
    end
    Svc -> Repo : save(order)
    Repo -> DB : INSERT INTO orders ...
    return row
    return Order
    return Order
    Ctrl --> Client : 201 Created {order}
  end
end
@enduml
```
