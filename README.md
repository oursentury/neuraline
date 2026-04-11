# Neuraline – The Living Mind Space

> A smart note‑taking app where your thoughts become a living, breathing 3D universe.  
> Notes are nodes. Connections are edges. The core is an agentic LLM.  
> Gravity, pulsing, isolation, and real‑time search – all inside a sphere you can touch, spin, and flatten.

## ✨ Vision

Neuraline is not another note‑taking app. It is a **knowledge organism**:

- A **glowing core** (the LLM interface) that pulses when idle, races when generating, and glows when traversing your thoughts.
- **Nodes** that orbit, stretch, detach, and reattach – each one a note, scaled by how often it’s referenced.
- **Edges** that behave like living threads – elastic, coloured by tension.
- A **3D spherical web** that can be flattened to 2D, zoomed, spun, and dimmed.
- **Workspaces** where multiple people collaborate and their LLMs talk to each other.
- An **agentic LLM** that can manipulate the entire app via natural language.

## 🧭 Current Architecture Decision

We start with **Option 1** (proven, fast to iterate) and later migrate to **Option 2** (maximum performance).

| Phase | Renderer | UI / Editor | Query Engine |
|-------|----------|-------------|---------------|
| **Now (prototype → alpha)** | Three.js inside Flutter WebView | Flutter + AppFlowy (Notion‑like) | Pure Dart + sqlite_vec (later Rust HTTP) |
| **Future (beta → production)** | Rust + wgpu (custom engine) | Flutter + AppFlowy | Rust FFI or local HTTP server |

**Why?**  
- You are strong in **Flutter** – the editor and app shell must ship fast.  
- You are learning **Rust** – the perfect language for the high‑performance query engine and, later, the 3D renderer.  
- **Three.js** lets you prototype the “alive” feeling (gravity, pulsing, stretching) in days, not months.

## 🚀 Current Prototype

A single‑file HTML/Three.js demo that already implements:

- Glowing **core** with idle pulse (emissive intensity + scale)
- One **node** that orbits due to gravity + initial velocity
- **Stretchy edge** that updates in real time
- **Drag the node** → edge stretches, release → gravity pulls back (fling to separate)
- **Random node pulsing** (each node has its own heartbeat)
- **Zoom, pan, rotate** (OrbitControls)

👉 **Try it:** Save [`neuraline_prototype.html`](./neuraline_prototype.html) and open in any modern browser.

## 🗺️ Roadmap (Solo Developer)

### Sprint 1 – Core 3D prototype (✅ done)
- [x] Three.js scene with core, one node, gravity, drag, edge.
- [ ] Add 10+ nodes, each with random initial orbit.
- [ ] Implement node scaling based on reference count (mock data).

### Sprint 2 – Flutter shell + editor (2 weeks)
- [ ] Flutter project with `webview_flutter` embedding the prototype.
- [ ] Integrate **AppFlowy** editor (fork or use as library).
- [ ] Basic two‑way communication: click node → open note; edit note → update node title in 3D.
- [ ] Local SQLite database with `sqlite_vec` extension for vector search.

### Sprint 3 – Physics & living behaviors (3 weeks)
- [ ] Multi‑node gravity & orbital mechanics.
- [ ] Core state machine: idle / active (token generation) / traversing (highlight path).
- [ ] Node isolation (hide all but selected node + its cluster).
- [ ] Flatten to 2D (graph layout toggle).
- [ ] Separation: fling node → core stops querying it; re‑attach via context menu.

### Sprint 4 – Agentic LLM & search (3 weeks)
- [ ] Integrate Ollama with tool calling (create node, link nodes, isolate, flatten).
- [ ] Live query search: text field → vector search → sphere rotates to best match.
- [ ] “Whisper to core” – conversational interface to the app.

### Sprint 5 – Workspaces & real‑time collaboration (optional, 4+ weeks)
- [ ] Multi‑user workspaces (CRDTs or PartyKit).
- [ ] LLM context sharing between collaborators.

### Sprint 6 – Rust migration (performance / scale)
- [ ] Rewrite 3D renderer in Rust + `wgpu` (embed via Flutter Texture widget).
- [ ] Replace Dart vector search with Rust HTTP or FFI.
- [ ] Target 1000+ nodes at 60 FPS.

## 🧱 Tech Stack (Detailed)

| Component | Choice | Notes |
|-----------|--------|-------|
| **Editor & app shell** | Flutter + AppFlowy | Notion‑like editing, slash commands, sidebar. |
| **3D visualizer (v1)** | Three.js in WebView | Proven, rapid iteration. |
| **3D visualizer (v2)** | Rust + wgpu | Native performance, full control. |
| **Local database** | SQLite + sqlite_vec | Embedded, fast vector search. |
| **Vector embeddings** | Ollama (nomic-embed-text) | Local, free, good quality. |
| **LLM agent** | Ollama + function calling | Or OpenAI API as fallback. |
| **Rust integration** | Local HTTP server (Axum) → later FFI | Simple to start, easy to replace. |
| **Real‑time sync** | PartyKit / Liveblocks | For workspaces (future). |

## 📁 Project Structure (Suggested)

```
neuraline/
├── flutter_app/ # Flutter project
│ ├── lib/
│ │ ├── editor/ # AppFlowy wrapper
│ │ ├── data/ # SQLite repositories
│ │ ├── sphere/ # WebView + JS bridge
│ │ └── rust_integration/ # HTTP/FFI clients
│ └── assets/
│ └── sphere_web/ # Three.js static files
├── rust_engine/ # Future wgpu renderer + query server
│ ├── src/
│ └── Cargo.toml
└── prototype/ # Current HTML prototype
└── neuraline_prototype.html
```


## 🎯 Immediate Next Steps (For You)

1. **Open the prototype** – feel the gravity, drag the node, watch it pulse.
2. **Decide on editor** – clone AppFlowy and run their Flutter demo to see if it fits.
3. **Build the Flutter WebView wrapper** – load the HTML file, add a basic search bar.
4. **Add 10 nodes** – modify the Three.js script to create an array of nodes, each with its own position, velocity, and pulse speed.
5. **Connect Flutter ↔ WebView** – send “node clicked” and “search query” messages.

## 🙌 Contributing (When you’re ready)

This is a solo project for now, but if you later open source it, guidelines will live here.

## 📜 License

[MIT](LICENSE) – because knowledge should be free, and awe should be shared.

---

*“I want them to never get over the feeling.”* – That’s the only KPI that matters.
