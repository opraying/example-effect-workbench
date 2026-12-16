///|
/// @schema
pub(all) struct EffectTask {
  id : Int32
  title : String
  done : Bool
  priority : String
}

///|
/// @schema
pub(all) enum AuditEvent {
  TaskCreated(id~ : Int32, title~ : String)
  TaskToggled(id~ : Int32, done~ : Bool)
  SyncCompleted(attempts~ : Int32)
}

///|
pub fn effect_task_schema() -> @Schema.Schema[EffectTask, @Schema.Wire] {
  @Schema.struct4(
    fn(id, title, done, priority) { { id, title, done, priority, } },
    @Schema.field("id", @Schema.int(), fn(t) { t.id }),
    @Schema.field("title", @Schema.string(), fn(t) { t.title }),
    @Schema.field("done", @Schema.bool(), fn(t) { t.done }),
    @Schema.field("priority", @Schema.string(), fn(t) { t.priority }),
  )
}

///|
pub fn effect_tasks_json_schema() -> @Schema.Schema[Array[EffectTask], String] {
  @Schema.array_of(effect_task_schema()) |> @Schema.from_json_string
}

///|
pub fn audit_event_schema() -> @Schema.Schema[AuditEvent, @Schema.Wire] {
  @Schema.tagged_union([
    @Schema.variant2(
      "TaskCreated",
      fn(id, title) { TaskCreated(id~, title~) },
      fn(ev) {
        match ev {
          TaskCreated(id~, title~) => Some((id, title))
          _ => None
        }
      },
      @Schema.slot("id", @Schema.int()),
      @Schema.slot("title", @Schema.string()),
    ),
    @Schema.variant2(
      "TaskToggled",
      fn(id, done) { TaskToggled(id~, done~) },
      fn(ev) {
        match ev {
          TaskToggled(id~, done~) => Some((id, done))
          _ => None
        }
      },
      @Schema.slot("id", @Schema.int()),
      @Schema.slot("done", @Schema.bool()),
    ),
    @Schema.variant1(
      "SyncCompleted",
      fn(attempts) { SyncCompleted(attempts~) },
      fn(ev) {
        match ev {
          SyncCompleted(attempts~) => Some(attempts)
          _ => None
        }
      },
      @Schema.slot("attempts", @Schema.int()),
    ),
  ])
}

///|
pub fn audit_event_json_schema() -> @Schema.Schema[AuditEvent, String] {
  audit_event_schema() |> @Schema.from_json_string
}
