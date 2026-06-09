# Database / ER Diagrams

How to find the schema in a repo and turn it into a PlantUML entity-relationship
diagram.

## Contents
1. Where the schema lives (detection by ecosystem)
2. What to extract per table
3. PlantUML ER syntax (entity + crow's foot)
4. Cardinality cheat sheet
5. Common patterns (join tables, self-refs, inheritance, NoSQL)
6. Worked example

---

## 1. Where the schema lives

Prefer an explicit schema/migration source over inferring from code. Detection
order, by ecosystem:

**Python**
- SQLAlchemy: classes with `__tablename__`, `Column(...)`, `relationship(...)`,
  `ForeignKey("table.col")`, association tables via `Table(...)`. Declarative
  base (`Base = declarative_base()` or `DeclarativeBase`).
- Django: `class X(models.Model)`; field types (`CharField`, `IntegerField`,
  `ForeignKey`, `OneToOneField`, `ManyToManyField`), `Meta.db_table`. Inspect
  `makemigrations` output or the model directly.
- Alembic: `migrations/versions/*.py` (`op.create_table`, `op.add_column`).

**Node / TypeScript**
- Prisma: `schema.prisma` — `model` blocks, `@id`, `@relation`, `@unique`,
  `@@map`. This is the richest single source; prefer it if present.
- TypeORM: `@Entity()`, `@Column()`, `@PrimaryGeneratedColumn()`, `@ManyToOne`,
  `@OneToMany`, `@JoinColumn`, `@ManyToMany`.
- Sequelize: `sequelize.define(...)` or `Model.init({...})`, `belongsTo`,
  `hasMany`, `belongsToMany`.
- Drizzle: `pgTable`/`mysqlTable`/`sqliteTable`, `references(() => ...)`.
- Mongoose (NoSQL): `new Schema({...})`, `ref:` for population — see §5.

**Java / Kotlin**
- JPA/Hibernate: `@Entity`, `@Table(name=)`, `@Id`, `@Column`, `@ManyToOne`,
  `@OneToMany(mappedBy=)`, `@JoinColumn`, `@ManyToMany`, `@JoinTable`.

**Ruby**
- ActiveRecord: `db/schema.rb` (authoritative) plus model `belongs_to`,
  `has_many`, `has_and_belongs_to_many` for relationship direction/naming.

**Raw SQL / anything**
- `schema.sql`, `*.sql` DDL dumps, `CREATE TABLE` / `ALTER TABLE ... ADD
  FOREIGN KEY` statements. Parse PK from `PRIMARY KEY`, FK from `REFERENCES`,
  uniqueness from `UNIQUE`, nullability from `NOT NULL`.

If both an ORM model and a migration/DDL exist and disagree, trust the
migration/DDL (it reflects the actual database) and note the divergence.

## 2. What to extract per table

For each table/entity capture: table name; each column with its type and the
flags PK, FK, unique, not-null; and every relationship with its direction and
cardinality. Mandatory columns get a leading `*`. Keep types short (`varchar`,
`int`, `uuid`, `timestamptz`, `jsonb`) — they're for orientation, not a DDL
replacement.

## 3. PlantUML ER syntax

Use the native `entity` keyword with a divider between keys and other columns,
and crow's-foot connectors for relationships.

```plantuml
@startuml
!include ../_style.puml
hide circle
skinparam linetype ortho

entity "users" as users {
  * id : uuid <<PK>>
  --
  * email : varchar <<unique>>
  name : varchar
  created_at : timestamptz
}

entity "orders" as orders {
  * id : uuid <<PK>>
  --
  * user_id : uuid <<FK>>
  status : varchar
  total_cents : int
}

users ||--o{ orders : places
@enduml
```

- `*` = NOT NULL / mandatory. `--` separates the key block from the rest.
- `<<PK>>`, `<<FK>>`, `<<unique>>` are stereotype tags rendered inline.
- `skinparam linetype ortho` gives clean right-angled connectors for big schemas.

## 4. Cardinality cheat sheet

Crow's-foot endpoints (read left-to-right):

| Connector        | Meaning                          |
|------------------|----------------------------------|
| `||--||`         | exactly one to exactly one       |
| `||--o{`         | one to zero-or-many              |
| `||--|{`         | one to one-or-many               |
| `}o--o{`         | many to many                     |
| `|o--o{`         | zero-or-one to zero-or-many      |

`|` = one, `o` = zero, `{`/`}` = many (the crow's foot). Label the line with the
verb (`: places`, `: contains`).

## 5. Common patterns

- **Many-to-many** with an explicit join table (e.g. `order_items`,
  `user_roles`): model the join table as its own entity with FKs to both sides
  and connect `parent ||--o{ join }o--|| other`. Only collapse to a direct
  `}o--o{` when there is no payload on the join.
- **Self-reference** (e.g. `employees.manager_id → employees.id`): draw a
  reflexive connector `employees ||--o{ employees : manages`.
- **Inheritance / single-table or joined-table**: note the strategy in a
  PlantUML `note`; ORMs map it differently and the table layout is what matters.
- **NoSQL (Mongoose / Firestore)**: there are no FKs. Diagram collections as
  entities, embedded subdocuments as nested fields or a composition edge, and
  `ref` fields as dashed associations labeled "ref". Add a note that
  relationships are application-enforced, not DB constraints.

## 6. Worked example

A blog with users, posts, tags (M:N), and self-referential comments:

```plantuml
@startuml
!include ../_style.puml
hide circle
skinparam linetype ortho

entity "users" as users {
  * id : uuid <<PK>>
  --
  * email : varchar <<unique>>
  display_name : varchar
}

entity "posts" as posts {
  * id : uuid <<PK>>
  --
  * author_id : uuid <<FK>>
  title : varchar
  body : text
  published_at : timestamptz
}

entity "comments" as comments {
  * id : uuid <<PK>>
  --
  * post_id : uuid <<FK>>
  * author_id : uuid <<FK>>
  parent_id : uuid <<FK>>
  body : text
}

entity "tags" as tags {
  * id : uuid <<PK>>
  --
  * slug : varchar <<unique>>
}

entity "post_tags" as post_tags {
  * post_id : uuid <<PK,FK>>
  * tag_id : uuid <<PK,FK>>
}

users   ||--o{ posts    : authors
users   ||--o{ comments : writes
posts   ||--o{ comments : has
comments ||--o{ comments : replies_to
posts   ||--o{ post_tags
tags    ||--o{ post_tags
@enduml
```
