///|
priv suberror SyncRetryError {
  Transient(attempt~ : Int32)
}

///|
impl Show for SyncRetryError with fn output(self, logger) {
  match self {
    Transient(attempt~) => logger.write_string("Transient(\{attempt})")
  }
}

///|
fn[R : @Persistence.HasKeyValueStore] kvs_boot_probe() -> @Effect.Effect[
  String?,
  Error,
  R,
] {
  @Effect.gen(async fn(g3) {
    let svc = g3.bind(@Persistence.key_value_store())
    g3.bind_other(svc.set("effect.boot.tag", "kvs-layer-ok"))
    g3.bind_other(svc.get("effect.boot.tag"))
  })
}

///|
fn initial_effect_tasks() -> Array[EffectTask] {
  [
    {
      id: 1,
      title: "Onboard opraying/effect@0.4.3 from local-registry",
      done: true,
      priority: "P0",
    },
    {
      id: 2,
      title: "Mount Effect UI over __host.ui with the holt vocabulary",
      done: true,
      priority: "P0",
    },
    {
      id: 3,
      title: "Verify Mode 1 6-OS Effect Workbench + live HMR",
      done: false,
      priority: "P1",
    },
    {
      id: 4,
      title: "Verify Mode 2 --js-aot SHUnit compilation",
      done: false,
      priority: "P1",
    },
  ]
}

///|
/// Workbench state. The view is a pure function of this model.
priv struct WbModel {
  tasks : Array[EffectTask]
  filter : Int32 // 0=All, 1=Active, 2=Done
  retry : String
  stream : String
  audit : String
  caps : String
  http : String
  os : String
}

///|
priv enum WbMsg {
  SetFilter(Int32)
  CompleteNext
  AddTask
  Toggle(Int32)
  RunRetry
  RunCaps
  SetRetry(String)
  SetStream(String)
  SetAudit(String)
  SetCaps(String)
  SetHttp(String)
  SetOs(String)
}

///|
fn visible_tasks(m : WbModel) -> Array[EffectTask] {
  m.tasks.filter(fn(t) {
    m.filter == 0 || (m.filter == 1 && !t.done) || (m.filter == 2 && t.done)
  })
}

///|
fn task_stats(tasks : Array[EffectTask]) -> (Int32, Int32) {
  let mut done_n = 0
  for t in tasks {
    if t.done {
      done_n = done_n + 1
    }
  }
  (tasks.length(), done_n)
}

///|
/// Messages produced by forked effects are delivered through the mounted root.
let send_ref : Ref[((WbMsg) -> Unit)?] = { val: None, }

///|
/// Fine-grained reactive graph driving zero-VDOM `bind_holt_text` live telemetry.
let wb_reactive_graph : @app_effect.Graph = @app_effect.Graph::new()

///|
let wb_live_signal : @app_effect.Signal[String] = wb_reactive_graph.signal(
  "Signal: booting",
)

///|
fn send(msg : WbMsg) -> Unit {
  match send_ref.val {
    Some(f) => f(msg)
    None => ()
  }
}

///|
fn sync_env(name : String) -> String? {
  let eff : @Effect.Effect[String?, Error, @Effect.NoEnv] = @app_effect.env_var(
    name,
  )
  match eff.run_sync_exit() {
    Success(v) => v
    Failure(_) => None
  }
}

///|
fn run_retry() -> Unit {
  send(SetRetry("Retry: running..."))
  let tries : Ref[Int32] = { val: 0, }
  let eff : @Effect.Effect[String, SyncRetryError, @Effect.NoEnv] = @Effect.attempt(fn() raise SyncRetryError {
      tries.val = tries.val + 1
      if tries.val < 3 {
        raise Transient(attempt=tries.val)
      }
      "RetrySync OK (attempts=\{tries.val})"
    },
  )
  ignore(
    @app_effect.fork_effect(
      @app_effect.retry_transient(eff, times=3, spacing_ms=16),
      on_exit=fn(ex) {
        match ex {
          Success(msg) => send(SetRetry(msg))
          Failure(c) =>
            send(SetRetry("Retry ERR: \{@app_effect.format_cause(c)}"))
        }
      },
    ),
  )
}

///|
fn run_caps(tasks : Array[EffectTask]) -> Unit {
  let tasks_schema = effect_tasks_json_schema()
  let prog : @Effect.Effect[Unit, @app_effect.HostCapError, @Effect.NoEnv] = @Effect.gen(async fn(
      g,
    ) raise @app_effect.HostCapError {
      g.bind(@app_effect.kv_set_json("effect.ui.tasks", tasks_schema, tasks))
      let back = g.bind(
        @app_effect.kv_get_json("effect.ui.tasks", tasks_schema),
      )
      ignore(g.bind(@app_effect.kv_set("effect.ui.ok", "1")))
      let n_back = back.map(fn(a) { a.length() }).unwrap_or(0)
      g.bind(@app_effect.clipboard_write_text("effect-ui-\{n_back}"))
      let clip_back = g.bind(@app_effect.clipboard_read_text())
      send(SetCaps("SchemaKV=\{n_back} Clip=\{clip_back}"))
    },
  )
  ignore(@app_effect.fork_effect(prog))
}

///|
fn update(m : WbModel, msg : WbMsg) -> WbModel {
  match msg {
    SetFilter(f) => { ..m, filter: f, }
    CompleteNext => {
      let next = m.tasks.copy()
      for i = 0; i < next.length(); i = i + 1 {
        if !next[i].done {
          next[i] = { ..next[i], done: true, }
          break
        }
      }
      { ..m, tasks: next, }
    }
    AddTask => {
      let next = m.tasks.copy()
      let nid = next.length() + 1
      next.push({
        id: nid,
        title: "Effect Fiber Task #\{nid}",
        done: false,
        priority: "P2",
      })
      { ..m, tasks: next, }
    }
    Toggle(id) => {
      let next = m.tasks.map(fn(t) {
        if t.id == id {
          { ..t, done: !t.done, }
        } else {
          t
        }
      })
      { ..m, tasks: next, }
    }
    RunRetry => {
      run_retry()
      m
    }
    RunCaps => {
      run_caps(m.tasks)
      m
    }
    SetRetry(s) => { ..m, retry: s, }
    SetStream(s) => { ..m, stream: s, }
    SetAudit(s) => { ..m, audit: s, }
    SetCaps(s) => { ..m, caps: s, }
    SetHttp(s) => { ..m, http: s, }
    SetOs(s) => { ..m, os: s, }
  }
}

///|
fn label(text : String, class_ : String) -> @Ui.ViewNode[WbMsg, @Effect.NoEnv] {
  @app_effect.holt_text_el(class_~).text_child(text)
}

///|
fn action(
  text : String,
  msg : WbMsg,
  class_ : String,
) -> @Ui.ViewNode[WbMsg, @Effect.NoEnv] {
  @app_effect.holt_button(class_~, on_press=msg).children([
    label(text, "text-xs text-white font-semibold"),
  ])
}

///|
fn view(m : WbModel) -> @Ui.ViewNode[WbMsg, @Effect.NoEnv] {
  let (total, done_n) = task_stats(m.tasks)
  let filter_btn = fn(fm : Int32, text : String) {
    let bg = if m.filter == fm { "bg-sky-500" } else { "bg-slate-700" }
    action(
      text,
      SetFilter(fm),
      "px-3 py-1 rounded-md items-center justify-center \{bg}",
    )
  }
  let rows = visible_tasks(m).map(fn(item) {
    let mark = if item.done { "[x]" } else { "[ ]" }
    let bg = if item.done { "bg-slate-800" } else { "bg-slate-900" }
    @app_effect.holt_button(
      key="task-\{item.id}",
      class_="w-full px-4 py-2 rounded-lg flex-row items-center justify-between \{bg}",
      on_press=Toggle(item.id),
    ).children([
      label("\{mark} [\{item.priority}] \{item.title}", "text-sm text-white"),
    ])
  })
  @app_effect.holt_view(class_="w-full h-full bg-slate-950 p-6 gap-4").children([
      @app_effect.holt_view(
        class_="w-full flex-row items-center justify-between",
      ).children([
        label("Holt Effect Workbench (MBT)", "text-xl text-white font-bold"),
        label(
          "Progress: \{done_n}/\{total} (\{total - done_n} active)",
          "text-sm text-emerald-400 font-semibold",
        ),
      ]),
      @app_effect.holt_view(
        class_="w-full flex-row items-center justify-between bg-slate-900 rounded-xl p-3",
      ).children([
        @app_effect.holt_view(class_="flex-row gap-2").children([
          filter_btn(0, "All"),
          filter_btn(1, "Active"),
          filter_btn(2, "Done"),
        ]),
        @app_effect.holt_view(class_="flex-row gap-2").children([
          action(
            "Complete Next",
            CompleteNext,
            "px-3 py-2 bg-emerald-600 rounded-lg",
          ),
          action("Add Task", AddTask, "px-3 py-2 bg-indigo-600 rounded-lg"),
          action("Retry Sync", RunRetry, "px-3 py-2 bg-amber-600 rounded-lg"),
          action("Effect Caps", RunCaps, "px-3 py-2 bg-violet-600 rounded-lg"),
        ]),
      ]),
      @app_effect.holt_scroll(
        class_="w-full flex-1 bg-slate-900 rounded-xl p-3 gap-2",
      ).children(rows),
      @app_effect.holt_view(
        class_="w-full flex-row flex-wrap items-center justify-between gap-x-3 gap-y-1",
      ).children([
        label(m.retry, "text-xs text-amber-300"),
        label(m.stream, "text-xs text-sky-300"),
        label(m.audit, "text-xs text-slate-300"),
      ]),
      @app_effect.holt_view(class_="w-full flex-row justify-between").children([
        label("OS: \{m.os} | \{m.caps}", "text-xs text-slate-300"),
        @app_effect.bind_holt_text(
          @app_effect.holt_text_el(class_="text-xs text-emerald-300"),
          "wb-live-signal",
          wb_live_signal.read_only(),
          graph=wb_reactive_graph,
        ).to_node(),
        label(m.http, "text-xs text-slate-400"),
      ]),
    ],
  )
}

///|
fn workbench() -> @Ui.UiComp[Unit, WbModel, WbMsg, @Effect.NoEnv] {
  @Ui.UiComp::make(
    "EffectWorkbench",
    init=fn(ctx) {
      ctx.set({
        tasks: initial_effect_tasks(),
        filter: 0,
        retry: "Retry: pending",
        stream: "Stream: pending",
        audit: "Audit: init",
        caps: "Caps: idle",
        http: "HTTP: ready",
        os: "unknown",
      })
    },
    update=fn(ctx, msg) { ctx.set(update(ctx.model(), msg)) },
    view=fn(_h, m) { view(m) },
  )
}

///|
/// Startup pipeline verifying Schema, Schedule.retry, Queue+Stream, KeyValueStore
/// layer, FileSandbox and host capabilities.
fn boot_effects(tasks : Array[EffectTask]) -> Unit {
  let tasks_schema = effect_tasks_json_schema()
  let event_schema = audit_event_json_schema()
  let boot_effect : @Effect.Effect[Unit, Error, @Effect.NoEnv] = @Effect.gen(async fn(
    g,
  ) {
    let sys = g.bind_other(@app_effect.sys_info())
    send(SetOs("\{sys.platform}/\{sys.arch}"))
    let encoded = g.bind_other(tasks_schema.encode(tasks))
    let decoded = g.bind_other(tasks_schema.decode(encoded))
    let ev_enc = g.bind_other(event_schema.encode(SyncCompleted(attempts=3)))
    let ev_dec = g.bind_other(event_schema.decode(ev_enc))
    let ev_tag = match ev_dec {
      SyncCompleted(attempts~) => "SyncCompleted(\{attempts})"
      _ => "Other"
    }
    let attempts_ref = g.bind(@State.Ref::make(0))
    let flaky : @Effect.Effect[Int32, SyncRetryError, @Effect.NoEnv] = @Effect.gen(async fn(
        g2,
      ) raise SyncRetryError {
        let n = g2.bind(attempts_ref.update_and_get(fn(x) { x + 1 }))
        if n < 3 {
          raise Transient(attempt=n)
        }
        n
      },
    )
    let final_attempt = g.bind_other(
      flaky
      |> @Schedule.retry(
        @Schedule.Schedule::recurs(3).while_input(fn(e) { e is Transient(..) }),
      ),
    )
    let q : @State.Queue[AuditEvent] = g.bind(@State.Queue::unbounded())
    ignore(g.bind(q.offer(TaskCreated(id=1, title=decoded[0].title))))
    ignore(g.bind(q.offer(TaskToggled(id=2, done=true))))
    ignore(g.bind(q.offer(SyncCompleted(attempts=final_attempt))))
    let drained = g.bind(@Stream.Stream::from_queue(q).take(3).run_collect())
    let raw_kvs = @app_effect.holt_key_value_store()
    let store = raw_kvs.to_schema_store(effect_tasks_json_schema())
    g.bind(store.set("effect.boot.snapshot", decoded))
    let snap_back = g.bind(store.get("effect.boot.snapshot"))
    let snap_ok = snap_back is Some(_)
    let kvs_val = g.bind(
      kvs_boot_probe().provide_layer(@app_effect.holt_kvs_layer()),
    )
    let sb = @sandbox.FileSandbox::new(root_name="effect-wb")
    g.bind_other(@app_effect.sandbox_write_text(sb, "boot/ok.txt", "sb-ok"))
    let sb_txt = g.bind_other(@app_effect.sandbox_read_text(sb, "boot/ok.txt"))
    let done_n = task_stats(tasks).1
    send(SetRetry("Retry: PASS (attempts=\{final_attempt}, \{ev_tag})"))
    send(
      SetStream(
        "Stream: \{drained.length()} events (snap=\{snap_ok}, \{sb_txt})",
      ),
    )
    let kvs_label = kvs_val.unwrap_or("none")
    send(SetAudit("Audit: Schema=\{decoded.length()} · KVS=\{kvs_label}"))
    ignore(
      wb_live_signal.set("Signal: ready (\{done_n}/\{decoded.length()} done)"),
    )
    if snap_ok && kvs_val == Some("kvs-layer-ok") {
      println(
        "HOLT_EFFECT_BOOT PASS schema=ok done=\{done_n}/\{decoded.length()} retry_attempts=\{final_attempt} stream_events=\{drained.length()} kvs=ok",
      )
    }
  })
  ignore(
    @app_effect.fork_effect(boot_effect, on_exit=fn(ex) {
      match ex {
        Success(_) => ()
        Failure(c) => {
          let msg = @app_effect.format_cause(c)
          println("HOLT_EFFECT_BOOT FAIL \{msg}")
          send(SetRetry("Retry FAIL: \{msg}"))
        }
      }
    }),
  )
  boot_caps_probe(tasks)
}

///|
/// Env-driven OS capability probes (`HOLT_CAPS_PROBE=write|read`, `HOLT_CAPS_PROBE_URL`).
fn boot_caps_probe(tasks : Array[EffectTask]) -> Unit {
  let tasks_schema = effect_tasks_json_schema()
  match sync_env("HOLT_CAPS_PROBE") {
    Some("write") | Some("1") => {
      let write_prog : @Effect.Effect[
        Unit,
        @app_effect.HostCapError,
        @Effect.NoEnv,
      ] = @Effect.gen(async fn(g) raise @app_effect.HostCapError {
        let sys = g.bind(@app_effect.sys_info())
        g.bind(
          @app_effect.kv_set_json("holt.effect.tasks", tasks_schema, tasks),
        )
        g.bind(@app_effect.secret_set("holt.effect.sec", "effect-sec-v1"))
        g.bind(@app_effect.clipboard_write_text("effect-clip-v1"))
        let got_tasks = g.bind(
          @app_effect.kv_get_json("holt.effect.tasks", tasks_schema),
        )
        let sec_txt = g
          .bind(@app_effect.secret_get("holt.effect.sec"))
          .unwrap_or("")
        let got_clip = g.bind(@app_effect.clipboard_read_text())
        let n = got_tasks.map(fn(a) { a.length() }).unwrap_or(0)
        println(
          "HOLT_EFFECT_CAPS_WRITE PASS platform=\{sys.platform} tasks=\{n} sec=\{sec_txt} clip=\{got_clip}",
        )
        send(SetCaps("CapsWrite: tasks=\{n} sec=\{sec_txt} clip=\{got_clip}"))
      })
      ignore(@app_effect.fork_effect(write_prog))
    }
    Some("read") => {
      let read_prog : @Effect.Effect[
        Unit,
        @app_effect.HostCapError,
        @Effect.NoEnv,
      ] = @Effect.gen(async fn(g) raise @app_effect.HostCapError {
        let got_tasks = g.bind(
          @app_effect.kv_get_json("holt.effect.tasks", tasks_schema),
        )
        let sec_txt = g
          .bind(@app_effect.secret_get("holt.effect.sec"))
          .unwrap_or("")
        let n = got_tasks.map(fn(a) { a.length() }).unwrap_or(0)
        println("HOLT_EFFECT_CAPS_READ PASS tasks=\{n} sec=\{sec_txt}")
        send(SetCaps("CapsRead: tasks=\{n} sec=\{sec_txt}"))
      })
      ignore(@app_effect.fork_effect(read_prog))
    }
    _ => ()
  }
  match sync_env("HOLT_CAPS_PROBE_URL") {
    Some(url) if url != "" => {
      send(SetHttp("HTTP: requesting..."))
      let http_prog : @Effect.Effect[
        String,
        @app_effect.HostCapError,
        @Effect.NoEnv,
      ] = @app_effect.retry_transient(@app_effect.http_get_text(url), times=2)
      ignore(
        @app_effect.fork_effect(http_prog, on_exit=fn(ex) {
          match ex {
            Success(body) => {
              println("HOLT_EFFECT_HTTP PASS status=200 bytes=\{body.length()}")
              send(SetHttp("HTTP 200 (\{body.length()} chars)"))
            }
            Failure(c) => {
              let msg = @app_effect.format_cause(c)
              println("HOLT_EFFECT_HTTP FAIL \{msg}")
              send(SetHttp("HTTP ERR: \{msg}"))
            }
          }
        }),
      )
    }
    _ => ()
  }
}

///|
/// Mount the workbench onto `__host.ui` and start the boot effects.
pub fn run() -> Unit {
  let mounted = @app_effect.mount_ui_comp(workbench(), ())
  send_ref.val = Some(fn(msg) { mounted.send(msg) })
  boot_effects(initial_effect_tasks())
}
