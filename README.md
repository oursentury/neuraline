# Neuraline Core: Local Intelligence & Reactive 3D Visualization

Neuraline Core is the agentic heart of the application. It combines a local-first LLM direction for the "Core" with a reactive Three.js particle universe, a Flutter shell, and ObjectBox-backed notes.

The current codebase already uses:

- Flutter for the app shell and editor panel orchestration
- AppFlowy Editor for note editing
- Three.js in a desktop WebView for the living sphere
- ObjectBox for note storage, links, and graph metadata

The current direction adds:

- A pop-out `Whisper to Core` chat panel beside the sphere
- Workflow overrides that let the user shape how the core responds or acts
- A richer core-state bridge so the Three.js core can react to chat, traversal, tool sync, and failure states

## System Architecture

1. Inference Engine: MediaPipe LLM Inference API
   - Model target: Gemma 2 2B, quantized for local use
   - Backend target: GPU-accelerated where available, CPU fallback otherwise
2. Reactive UI: Three.js WebGL scene hosted in a Flutter desktop WebView
3. Data Persistence: ObjectBox for notes, note references, trash state, and graph metadata
4. State Management: Flutter Cubit/BLoC to synchronize notes, chat state, and Three.js core behavior

## The Living Core

The Neuraline Core is not treated as a static chatbot. The 3D visualization reacts to the internal state of the core, and those behaviors are merged with the existing traversal states already present in the app.

### Core Behavioral States

| State | Logic Trigger | Visual Behavior |
| --- | --- | --- |
| `NEURAL_DRIFT` | Idle / waiting / chat opened | Slow pulse, calm core glow |
| `NEURAL_FIRE` | Token streaming / active response generation | Faster pulse, hotter glow |
| `NEURAL_SYNC` | Agent action or tool execution | Convergent pulse and brighter sync color |
| `NEURAL_STORM` | Error / block / failed action | Aggressive red-shifted instability |
| `TRAVERSING` | Search traversal through memory graph | Existing traversal emphasis remains active |

The Three.js bridge is exposed through `window.neuraline`, with:

- `setCoreState(state, intensity)`
- `setLLMState(state)` for backwards compatibility
- `setTraversed(ids)` to highlight traversal paths

## Agentic Capabilities

Neuraline is designed to behave like a local agent by emitting structured action intents that the Flutter host interprets against local app data.

### Tool Definition Protocol

The planned command-response structure is:

- `ACTION: [TOOL_NAME] {json_params}`
- `MESSAGE: [Text for the user]`

### Supported Agent Actions

- `trash_note(id)`
- `notes(title, content)`
- `search_memory(query)`
- `maps_to(id)`

The current chat panel in the app is scaffolded for this flow and already supports workflow overrides plus a core-state bridge. MediaPipe execution and tool fulfillment are the next layer to wire in.

## Workflow Override

Workflow Override is a user-defined instruction layer that customizes how the core should perform tasks or respond.

Examples:

- Prefer concise answers
- Suggest next actions after every reply
- Bias toward searching memory before proposing a new note
- Return structured summaries with note ids

In the UI, Workflow Override lives beside `Whisper to Core` and opens inside the chat panel as an editable instruction block.

## Chat Panel

`Whisper to Core` opens a side panel in the same way note editing opens the editor panel.

The panel currently supports:

- A running local chat history
- Workflow Override editing
- Core behavior badges reflecting the current Three.js state
- A clean place to attach MediaPipe token streaming next

Selecting a note opens the editor panel. Opening `Whisper to Core` swaps that side panel into chat mode.

## MediaPipe Integration Direction

The intended local inference path is MediaPipe LLM Inference with a local Gemma model.

```dart
final options = LlmInferenceOptions(
  modelPath: _localModelPath,
  maxTokens: 1024,
  temperature: 0.7,
);
```

The inference layer should run off the UI thread so the sphere and Flutter shell stay smooth while the core is thinking.

## ObjectBox and Semantic Memory

ObjectBox stores the primary note graph today. The next step is to add vector embeddings and semantic lookup so the core can search memory before responding.

This aligns well with:

- MediaPipe text embeddings for local vector generation
- semantic search before generation
- graph-aware actions like traversal, focusing, trashing, and note creation

## Deployment Notes

Because a Gemma-class local model is large, the intended distribution path is:

1. First launch downloads or provisions the model
2. The app verifies model integrity
3. MediaPipe warms the model for low-latency local inference

## Current Status

Implemented in this repo now:

- Three.js WebView sphere
- merged core-state bridge with legacy traversal compatibility
- note editor side panel
- chat side panel for `Whisper to Core`
- workflow override editor in chat
- ObjectBox-backed notes, links, trash, and delete flows

Planned next:

- MediaPipe model lifecycle
- real token streaming into chat
- real tool execution from structured model output
- semantic memory search and vector embeddings

Neuraline is a private, local universe that thinks with you.
